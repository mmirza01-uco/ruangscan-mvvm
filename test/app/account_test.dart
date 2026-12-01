import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/viewmodels/app_state.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/auth_repository.dart';

import '../helpers.dart';

const demo = 'demo@ruangscan.id';
const demoPass = 'ruangscan123';

void main() {
  test('new account sees the verify reminder until the link is opened', () async {
    final (s, _, _) = await makeState();
    final fake = s.auth as FakeAuthRepository;
    final u = await s.signUp(name: 'Siti', email: 'siti@email.com', password: 'rahasia123');
    await s.startWith(u, type: WorkspaceType.personal);
    expect(s.showVerifyBanner, isTrue);
    expect(fake.verificationsSent, 1);

    expect(await s.checkVerified(), isFalse);
    fake.markVerified('siti@email.com');
    expect(await s.checkVerified(), isTrue);
    expect(s.showVerifyBanner, isFalse);
  });

  test('change password checks the current one first', () async {
    final (s, _, _) = await makeState();
    await s.signIn(demo, demoPass);
    await expectLater(
      s.changePassword(current: 'salah', next: 'baru12345'),
      throwsA(isA<AuthException>().having((e) => e.message, 'message', 'Password sekarang salah.')),
    );
    await s.changePassword(current: demoPass, next: 'baru12345');
    await s.signOut();
    await s.signIn(demo, 'baru12345');
    expect(s.user!.email, demo);
  });

  test('rename updates the signed-in user', () async {
    final (s, _, _) = await makeState();
    await s.signIn(demo, demoPass);
    await s.updateName('Pak Demo');
    expect(s.user!.name, 'Pak Demo');
  });

  test('delete removes own workspaces and leaves shared ones', () async {
    final (s, _, _) = await makeState();
    await s.signIn(demo, demoPass);
    final ownRooms = s.db.rooms.values.where((r) => s.db.properties[r.propertyId]?.workspaceId == 'ws-rumah-demo').map((r) => r.id).toList();

    await expectLater(s.deleteAccount(password: 'salah'), throwsA(isA<AuthException>()));
    expect(s.user, isNotNull);

    await s.deleteAccount(password: demoPass);
    expect(s.user, isNull);
    expect(s.db.workspaces.containsKey('ws-rumah-demo'), isFalse);
    for (final id in ownRooms) {
      expect(s.db.rooms.containsKey(id), isFalse);
    }
    expect(s.db.workspaces['ws-averos']!.members.containsKey(demo), isFalse);
    await expectLater(s.signIn(demo, demoPass), throwsA(isA<AuthException>()));
  });

  test('owner of an org with other members cannot delete yet', () async {
    final (s, _, _) = await makeState();
    await s.signIn(demo, demoPass);
    await s.createOrg('Kontraktor Maju');
    final ws = s.current!;
    s.db.workspaces[ws.id] = ws.copyWith(
      members: {
        ...ws.members,
        'budi@email.com': const Membership(role: Role.admin),
      },
    );
    s.workspaces = await s.workspaceRepo.forUser(demo);

    expect(s.deleteBlocker?.orgName, 'Kontraktor Maju');
    expect(s.deleteBlocker?.others, 1);
    await expectLater(s.deleteAccount(password: demoPass), throwsA(isA<OwnerBlockedException>()));
    expect(s.user, isNotNull);
  });

  test('Google: cancelling does nothing, a new Google user has no workspace yet', () async {
    final (s, _, _) = await makeState();
    final fake = s.auth as FakeAuthRepository;
    await expectLater(s.signInWithGoogle(), throwsA(isA<AuthCancelled>()));
    expect(s.user, isNull);

    fake.googleAccount = const AppUser(name: 'Rina', email: 'rina@gmail.com', method: SignInMethod.google);
    await s.signInWithGoogle();
    expect(s.user!.method, SignInMethod.google);
    expect(s.current, isNull); // root shows Jenis akun
  });
}
