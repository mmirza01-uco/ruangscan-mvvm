import 'package:flutter_test/flutter_test.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';
import 'package:ruangscan/models/models.dart';
import 'package:ruangscan/repositories/auth_repository.dart';

import '../helpers.dart';

const demo = 'demo@ruangscan.id';
const demoPass = 'ruangscan123';

void main() {
  test('new account sees the verify reminder until the link is opened', () async {
    final (s, _, _) = await makeState();
    final fake = s.session.auth as FakeAuthRepository;
    final u = await s.session.signUp(name: 'Siti', email: 'siti@email.com', password: 'rahasia123');
    await s.session.startWith(u, type: WorkspaceType.personal);
    expect(s.session.showVerifyBanner, isTrue);
    expect(fake.verificationsSent, 1);

    expect(await s.session.checkVerified(), isFalse);
    fake.markVerified('siti@email.com');
    expect(await s.session.checkVerified(), isTrue);
    expect(s.session.showVerifyBanner, isFalse);
  });

  test('change password checks the current one first', () async {
    final (s, _, _) = await makeState();
    await s.session.signIn(demo, demoPass);
    await expectLater(
      s.session.changePassword(current: 'salah', next: 'baru12345'),
      throwsA(isA<AuthException>().having((e) => e.message, 'message', 'Password sekarang salah.')),
    );
    await s.session.changePassword(current: demoPass, next: 'baru12345');
    await s.session.signOut();
    await s.session.signIn(demo, 'baru12345');
    expect(s.session.user!.email, demo);
  });

  test('rename updates the signed-in user', () async {
    final (s, _, _) = await makeState();
    await s.session.signIn(demo, demoPass);
    await s.session.updateName('Pak Demo');
    expect(s.session.user!.name, 'Pak Demo');
  });

  test('delete removes own workspaces and leaves shared ones', () async {
    final (s, _, _) = await makeState();
    await s.session.signIn(demo, demoPass);
    final ownRooms = s.db.rooms.values.where((r) => s.db.properties[r.propertyId]?.workspaceId == 'ws-rumah-demo').map((r) => r.id).toList();

    await expectLater(s.session.deleteAccount(password: 'salah'), throwsA(isA<AuthException>()));
    expect(s.session.user, isNotNull);

    await s.session.deleteAccount(password: demoPass);
    expect(s.session.user, isNull);
    expect(s.db.workspaces.containsKey('ws-rumah-demo'), isFalse);
    for (final id in ownRooms) {
      expect(s.db.rooms.containsKey(id), isFalse);
    }
    expect(s.db.workspaces['ws-averos']!.members.containsKey(demo), isFalse);
    await expectLater(s.session.signIn(demo, demoPass), throwsA(isA<AuthException>()));
  });

  test('owner of an org with other members cannot delete yet', () async {
    final (s, _, _) = await makeState();
    await s.session.signIn(demo, demoPass);
    await s.workspaces.createOrg('Kontraktor Maju');
    final ws = s.workspaces.current!;
    s.db.workspaces[ws.id] = ws.copyWith(
      members: {
        ...ws.members,
        'budi@email.com': const Membership(role: Role.admin),
      },
    );
    await s.workspaces.loadFor(demo);

    expect(s.workspaces.deleteBlocker?.orgName, 'Kontraktor Maju');
    expect(s.workspaces.deleteBlocker?.others, 1);
    await expectLater(s.session.deleteAccount(password: demoPass), throwsA(isA<OwnerBlockedException>()));
    expect(s.session.user, isNotNull);
  });

  test('Google: cancelling does nothing, a new Google user has no workspace yet', () async {
    final (s, _, _) = await makeState();
    final fake = s.session.auth as FakeAuthRepository;
    await expectLater(s.session.signInWithGoogle(), throwsA(isA<AuthCancelled>()));
    expect(s.session.user, isNull);

    fake.googleAccount = const AppUser(name: 'Rina', email: 'rina@gmail.com', method: SignInMethod.google);
    await s.session.signInWithGoogle();
    expect(s.session.user!.method, SignInMethod.google);
    expect(s.workspaces.current, isNull); // root shows Jenis akun
  });
}
