import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import 'package:ruangscan/repositories/auth_repository.dart';
import 'package:ruangscan/repositories/local_db.dart';
import 'package:ruangscan/repositories/property_repository.dart';
import 'package:ruangscan/repositories/room_repository.dart';
import 'package:ruangscan/repositories/settings_repository.dart';
import 'package:ruangscan/repositories/workspace_repository.dart';
import 'package:ruangscan/services/photo_service.dart';
import 'package:ruangscan/services/uploader.dart';
import 'package:ruangscan/viewmodels/app_view_model.dart';
import 'package:ruangscan/viewmodels/room_view_model.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/viewmodels/upload_view_model.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';

/// Composition root: builds the repositories (Model) and wires them into the
/// ViewModels. Nothing else in the app creates a repository or a ViewModel.
/// [providers] hands the ViewModels to the widget tree; Views read them with
/// `Consumer<...>` (rebuild on change) or `context.read<...>()` (in callbacks).
class ViewModels {
  ViewModels({
    required this.app,
    required this.session,
    required this.workspaces,
    required this.rooms,
    required this.upload,
    required this.network,
    required this.db,
  });

  /// Everything on the phone's local storage. [auth] defaults to the fake; main.dart passes the Firebase one.
  factory ViewModels.local({AuthRepository? auth, JsonStore? store, PhotoService? photos, Uploader? uploader, NetworkStatus? network}) {
    final db = LocalDb(store ?? (kIsWeb ? PrefsJsonStore() : FileJsonStore()));
    final net = network ?? NetworkStatus();
    final settings = LocalSettingsRepository(db);

    final workspaces = WorkspaceViewModel(workspaceRepo: LocalWorkspaceRepository(db), propertyRepo: LocalPropertyRepository(db), settings: settings);
    final session = SessionViewModel(auth: auth ?? FakeAuthRepository(), settings: settings, workspaces: workspaces);
    final rooms = RoomViewModel(roomRepo: LocalRoomRepository(db), photos: photos ?? DevicePhotoService(), workspaces: workspaces);
    final upload = UploadViewModel(rooms: rooms, uploader: uploader ?? FakeUploader(net), network: net);
    final app = AppViewModel(openStorage: db.load, settings: settings, session: session, rooms: rooms, upload: upload);
    return ViewModels(app: app, session: session, workspaces: workspaces, rooms: rooms, upload: upload, network: net, db: db);
  }

  final AppViewModel app;
  final SessionViewModel session;
  final WorkspaceViewModel workspaces;
  final RoomViewModel rooms;
  final UploadViewModel upload;
  final NetworkStatus network;

  /// The phone's storage, exposed for tests that check what was written.
  final LocalDb db;

  List<SingleChildWidget> get providers => [
    ChangeNotifierProvider<AppViewModel>.value(value: app),
    ChangeNotifierProvider<SessionViewModel>.value(value: session),
    ChangeNotifierProvider<WorkspaceViewModel>.value(value: workspaces),
    ChangeNotifierProvider<RoomViewModel>.value(value: rooms),
    ChangeNotifierProvider<UploadViewModel>.value(value: upload),
  ];
}
