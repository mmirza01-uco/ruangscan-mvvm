import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';

import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/local_db.dart';
import 'package:ruangscan/services/photo_service.dart';
import 'package:ruangscan/repositories/repositories.dart';
import 'package:ruangscan/services/uploader.dart';
import 'package:ruangscan/repositories/auth_repository.dart';

class QuotaException implements Exception {}

/// A09: the user owns an organization that still has other members.
class OwnerBlockedException implements Exception {
  const OwnerBlockedException(this.orgName, this.others);

  final String orgName;
  final int others;
}

/// The app's single source of truth (Observer pattern: screens listen and rebuild on change).
/// Holds the session, the open workspace, the rooms, and runs the upload queue.
class AppState extends ChangeNotifier {
  AppState({
    required this.auth,
    required this.db,
    required this.workspaceRepo,
    required this.roomRepo,
    required this.uploader,
    required this.network,
    required this.photos,
  });

  /// Everything wired to the local stand-ins. Firebase versions replace the repos, auth and uploader later.
  /// [auth] defaults to the fake; main.dart passes the Firebase one.
  factory AppState.local({AuthRepository? auth, JsonStore? store, PhotoService? photos, Uploader? uploader, NetworkStatus? network}) {
    final db = LocalDb(store ?? (kIsWeb ? PrefsJsonStore() : FileJsonStore()));
    final net = network ?? NetworkStatus();
    return AppState(
      auth: auth ?? FakeAuthRepository(),
      db: db,
      workspaceRepo: LocalWorkspaceRepository(db),
      roomRepo: LocalRoomRepository(db),
      uploader: uploader ?? FakeUploader(net),
      network: net,
      photos: photos ?? DevicePhotoService(),
    );
  }

  final AuthRepository auth;
  final LocalDb db;
  final WorkspaceRepository workspaceRepo;
  final RoomRepository roomRepo;
  final Uploader uploader;
  final NetworkStatus network;
  final PhotoService photos;

  bool ready = false;
  String? loadErrorCode;

  AppUser? user;
  List<Workspace> workspaces = [];
  Workspace? current;
  List<Property> _properties = [];
  final _rooms = <String, Room>{};

  /// Bottom tab on the home shell (0 Properti, 1 Unggah, 2 Profil). The upload toast jumps to tab 1.
  final homeTab = ValueNotifier<int>(0);

  /// roomId → (sent, total) bytes while uploading.
  final progress = <String, (int, int)>{};
  bool _pumping = false;

  /// When the phone went offline, for the banner ("Offline sejak 10.42").
  DateTime? offlineSince;

  // ---------------------------------------------------------------- startup

  Future<void> init() async {
    try {
      await db.load();
    } catch (_) {
      loadErrorCode = 'STORE_LOAD_FAILED';
      ready = true;
      notifyListeners();
      return;
    }
    loadErrorCode = null;
    final s = db.settings['session'] as Map<String, dynamic>?;
    final saved = s == null ? null : AppUser(name: s['name'] as String, email: s['email'] as String);
    try {
      user = await auth.restore(saved);
    } catch (_) {
      user = null; // can't confirm the session: show sign-in instead of guessing
    }
    for (final r in await roomRepo.all()) {
      // An upload cut off by closing the app goes back in the queue.
      _rooms[r.id] = r.status == RoomStatus.mengunggah ? r.copyWith(status: RoomStatus.menunggu) : r;
    }
    if (user != null) await _loadWorkspaces();
    network.addListener(_onNetwork);
    ready = true;
    notifyListeners();
    _pump();
  }

  bool get onboarded => db.settings['onboarded'] == true;

  Future<void> finishOnboarding() async {
    db.settings['onboarded'] = true;
    await db.flush();
    notifyListeners();
  }

  Future<void> replayOnboarding() async {
    db.settings['onboarded'] = false;
    await db.flush();
    notifyListeners();
  }

  // ---------------------------------------------------------------- session

  Future<void> signIn(String email, String password) async {
    user = await auth.signIn(email: email, password: password);
    await _saveSession();
    await _loadWorkspaces();
    notifyListeners();
  }

  /// Sign-up creates the account; the first workspace comes from M03 Jenis akun.
  Future<AppUser> signUp({required String name, required String email, required String password}) => auth.signUp(name: name, email: email, password: password);

  Future<void> startWith(AppUser u, {required WorkspaceType type, String? orgName}) async {
    user = u;
    final ws = await workspaceRepo.create(name: type == WorkspaceType.org ? orgName! : 'Rumah saya', type: type, ownerEmail: u.email);
    await _saveSession(lastWorkspace: ws.id);
    await _loadWorkspaces();
    notifyListeners();
  }

  /// Google sign-in. A brand-new Google user has no workspace yet; the root screen sends them to M03.
  Future<void> signInWithGoogle() async {
    user = await auth.signInWithGoogle();
    await _saveSession();
    await _loadWorkspaces();
    notifyListeners();
  }

  // ---------------------------------------------------------------- account (A01-A10)

  /// The "verifikasi email" banner was closed for this app session.
  bool verifyBannerHidden = false;

  bool get showVerifyBanner => user != null && !user!.verified && !verifyBannerHidden;

  void hideVerifyBanner() {
    verifyBannerHidden = true;
    notifyListeners();
  }

  Future<void> sendPasswordReset(String email) => auth.sendPasswordReset(email);

  Future<void> resendVerification() => auth.sendEmailVerification();

  /// Returns true when the email is now verified.
  Future<bool> checkVerified() async {
    user = await auth.reload();
    notifyListeners();
    return user!.verified;
  }

  Future<void> updateName(String name) async {
    user = await auth.updateName(name);
    await _saveSession();
    notifyListeners();
  }

  Future<void> changePassword({required String current, required String next}) => auth.changePassword(current: current, next: next);

  /// The org (with other members) that blocks deleting this account, if any.
  OwnerBlockedException? get deleteBlocker {
    final me = user!.email.toLowerCase();
    for (final w in workspaces) {
      if (w.members[me]?.role == Role.owner && w.members.length > 1) {
        return OwnerBlockedException(w.name, w.members.length - 1);
      }
    }
    return null;
  }

  /// A07/A08: confirm, delete the account, then remove what it owned on this phone.
  Future<void> deleteAccount({String? password}) async {
    final blocker = deleteBlocker;
    if (blocker != null) throw blocker;
    await auth.deleteAccount(password: password);
    final me = user!.email.toLowerCase();
    for (final w in db.workspaces.values.where((w) => w.members.containsKey(me)).toList()) {
      if (w.members[me]?.role == Role.owner && w.members.length == 1) {
        final props = db.properties.values.where((p) => p.workspaceId == w.id).map((p) => p.id).toSet();
        db.rooms.removeWhere((_, r) => props.contains(r.propertyId));
        _rooms.removeWhere((_, r) => props.contains(r.propertyId));
        db.properties.removeWhere((id, _) => props.contains(id));
        db.workspaces.remove(w.id);
      } else {
        db.workspaces[w.id] = w.copyWith(members: Map.of(w.members)..remove(me));
      }
    }
    user = null;
    current = null;
    workspaces = [];
    _properties = [];
    homeTab.value = 0;
    db.settings.remove('session');
    await db.flush();
    notifyListeners();
  }

  Future<void> signOut() async {
    await auth.signOut();
    verifyBannerHidden = false;
    user = null;
    current = null;
    workspaces = [];
    _properties = [];
    homeTab.value = 0;
    db.settings.remove('session');
    await db.flush();
    notifyListeners();
  }

  Future<void> _saveSession({String? lastWorkspace}) async {
    db.settings['session'] = {
      'name': user!.name,
      'email': user!.email,
      'workspace': lastWorkspace ?? current?.id ?? (db.settings['session'] as Map?)?['workspace'],
    };
    await db.flush();
  }

  // ---------------------------------------------------------------- workspaces and properties

  Future<void> _loadWorkspaces() async {
    workspaces = await workspaceRepo.forUser(user!.email);
    final last = (db.settings['session'] as Map?)?['workspace'] as String?;
    current = workspaces.where((w) => w.id == last).firstOrNull ?? workspaces.firstOrNull;
    await _loadProperties();
  }

  Future<void> _loadProperties() async {
    _properties = current == null ? [] : await workspaceRepo.properties(current!.id);
  }

  Membership? get membership => current?.members[user?.email.toLowerCase()];

  Role? get role => membership?.role;

  /// Surveyors only see the properties assigned to them.
  List<Property> get properties {
    final assigned = membership?.assignedPropertyIds;
    return assigned == null ? _properties : _properties.where((p) => assigned.contains(p.id)).toList();
  }

  Future<void> switchWorkspace(String id) async {
    current = workspaces.firstWhere((w) => w.id == id);
    await _loadProperties();
    await _saveSession(lastWorkspace: id);
    notifyListeners();
  }

  Future<void> createOrg(String name) async {
    final ws = await workspaceRepo.create(name: name, type: WorkspaceType.org, ownerEmail: user!.email);
    workspaces = await workspaceRepo.forUser(user!.email);
    await switchWorkspace(ws.id);
  }

  /// Free personal plan: one property (state S13).
  Future<Property> addProperty(String name, {String description = ''}) async {
    if (current!.isPersonal && properties.isNotEmpty) throw QuotaException();
    final p = await workspaceRepo.addProperty(workspaceId: current!.id, name: name, description: description);
    await _loadProperties();
    notifyListeners();
    return p;
  }

  // ---------------------------------------------------------------- rooms

  List<Room> rooms(String propertyId) => _rooms.values.where((r) => r.propertyId == propertyId).toList()..sort((a, b) => _byName(a.name, b.name));

  Room room(String id) => _rooms[id]!;

  Property property(String id) => db.properties[id]!;

  Future<Room> addRoom(String propertyId, String name) async {
    final r = await roomRepo.add(propertyId: propertyId, name: name);
    _rooms[r.id] = r;
    notifyListeners();
    return r;
  }

  // ---------------------------------------------------------------- deleting (board "Hapus ruangan")

  /// The workspace a room belongs to, through its property.
  Workspace? _workspaceOf(Room r) {
    final wid = db.properties[r.propertyId]?.workspaceId;
    return wid == null ? null : db.workspaces[wid];
  }

  Role? _roleIn(Room r) => _workspaceOf(r)?.members[user?.email.toLowerCase()]?.role;

  /// Pemilik and admin (and Pribadi): any room not being sent right now.
  bool canDeleteRoom(Room r) {
    final role = _roleIn(r);
    return (role == Role.owner || role == Role.admin) && r.status != RoomStatus.mengunggah;
  }

  /// Back to "Belum diukur". Petugas only before upload (draf, waiting, failed).
  bool canClearRoom(Room r) {
    if (r.status == RoomStatus.belum || r.status == RoomStatus.mengunggah) return false;
    final role = _roleIn(r);
    if (role == Role.owner || role == Role.admin) return true;
    return role == Role.surveyor && r.status != RoomStatus.terunggah;
  }

  /// Removes the room with its plan and photos.
  Future<void> deleteRoom(String id) async {
    final r = _rooms.remove(id);
    notifyListeners();
    await roomRepo.delete(id);
    if (r != null) await photos.discard(r.photos.values);
  }

  /// Keeps the room in the list; measurement, plan and photos go.
  Future<void> clearRoom(String id) async {
    final r = _rooms[id]!;
    await photos.discard(r.photos.values);
    final empty = Room(id: r.id, propertyId: r.propertyId, name: r.name, updatedAt: DateTime.now());
    _rooms[id] = empty;
    notifyListeners();
    await roomRepo.save(empty);
  }

  Future<void> saveRoom(Room r) async {
    final saved = r.copyWith(updatedAt: DateTime.now());
    _rooms[r.id] = saved;
    notifyListeners();
    await roomRepo.save(saved);
  }

  // ---------------------------------------------------------------- upload queue

  /// Everything in the queue or recently sent, across all workspaces on this phone.
  List<Room> get uploadList {
    final order = {RoomStatus.mengunggah: 0, RoomStatus.gagal: 1, RoomStatus.menunggu: 2, RoomStatus.terunggah: 3};
    final today = DateTime.now().subtract(const Duration(hours: 24));
    return _rooms.values
        .where(
          (r) =>
              r.status == RoomStatus.menunggu ||
              r.status == RoomStatus.mengunggah ||
              r.status == RoomStatus.gagal ||
              (r.status == RoomStatus.terunggah && (r.uploadedAt?.isAfter(today) ?? false)),
        )
        .toList()
      ..sort((a, b) {
        final c = order[a.status]!.compareTo(order[b.status]!);
        return c != 0 ? c : (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0));
      });
  }

  int get pendingCount => _rooms.values.where((r) => r.status == RoomStatus.menunggu || r.status == RoomStatus.mengunggah).length;

  Future<void> queueUpload(Room r) async {
    await saveRoom(r.copyWith(status: RoomStatus.menunggu, clearError: true));
    _pump();
  }

  /// "Unggah semua sekarang": failed rooms go back in line too.
  Future<void> retryAll() async {
    for (final r in _rooms.values.where((r) => r.status == RoomStatus.gagal).toList()) {
      await saveRoom(r.copyWith(status: RoomStatus.menunggu, clearError: true));
    }
    _pump();
  }

  void _onNetwork() {
    offlineSince = network.online ? null : DateTime.now();
    notifyListeners();
    if (network.online) _pump();
  }

  Future<void> _pump() async {
    if (_pumping) return;
    _pumping = true;
    try {
      while (network.online) {
        final next = _rooms.values.where((r) => r.status == RoomStatus.menunggu).firstOrNull;
        if (next == null) break;
        await saveRoom(next.copyWith(status: RoomStatus.mengunggah));
        try {
          await uploader.upload(
            next,
            onProgress: (sent, total) {
              progress[next.id] = (sent, total);
              notifyListeners();
            },
          );
          await saveRoom(room(next.id).copyWith(status: RoomStatus.terunggah, uploadedAt: DateTime.now(), clearError: true));
        } on OfflineException {
          await saveRoom(room(next.id).copyWith(status: RoomStatus.menunggu));
        } on UploadException catch (e) {
          await saveRoom(room(next.id).copyWith(status: RoomStatus.gagal, error: e.message));
        } finally {
          progress.remove(next.id);
        }
      }
    } finally {
      _pumping = false;
    }
  }

  @override
  void dispose() {
    network.removeListener(_onNetwork);
    homeTab.dispose();
    super.dispose();
  }
}

/// "Kelas X-2" before "Kelas X-10": compare digit runs as numbers.
int _byName(String a, String b) {
  final re = RegExp(r'(\d+)|(\D+)');
  final pa = re.allMatches(a).map((m) => m[0]!).toList(), pb = re.allMatches(b).map((m) => m[0]!).toList();
  for (var i = 0; i < pa.length && i < pb.length; i++) {
    final na = int.tryParse(pa[i]), nb = int.tryParse(pb[i]);
    final c = (na != null && nb != null) ? na.compareTo(nb) : pa[i].toLowerCase().compareTo(pb[i].toLowerCase());
    if (c != 0) return c;
  }
  return pa.length.compareTo(pb.length);
}

/// Gives every screen below it access to [AppState] and rebuilds them when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Read without subscribing (for callbacks).
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
