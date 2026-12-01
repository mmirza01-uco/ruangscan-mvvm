import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:ruangscan/firebase_options.dart';
import 'package:ruangscan/viewmodels/app_view_model.dart';
import 'package:ruangscan/viewmodels/session_view_model.dart';
import 'package:ruangscan/viewmodels/view_models.dart';
import 'package:ruangscan/viewmodels/workspace_view_model.dart';
import 'package:ruangscan/repositories/firebase_auth_repository.dart';
import 'package:ruangscan/views/auth/account_type_screen.dart';
import 'package:ruangscan/views/auth/login_screen.dart';
import 'package:ruangscan/views/home/home_shell.dart';
import 'package:ruangscan/views/onboarding/onboarding_screen.dart';
import 'package:ruangscan/views/theme/app_theme.dart';
import 'package:ruangscan/views/theme/tokens.dart';
import 'package:ruangscan/views/widgets/rs_buttons.dart';
import 'package:ruangscan/views/widgets/rs_logo.dart';
import 'package:ruangscan/views/widgets/rs_parts.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Accounts live on Firebase (project ruangscan-app). Workspaces, properties and
  // rooms are still stored on the phone; they move to Firestore in a later step.
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  final vms = ViewModels.local(auth: FirebaseAuthRepository());
  vms.app.init();
  runApp(RuangScanApp(vms: vms));
}

class RuangScanApp extends StatelessWidget {
  const RuangScanApp({super.key, required this.vms});

  final ViewModels vms;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: vms.providers,
      child: MaterialApp(title: 'RuangScan', debugShowCheckedModeBanner: false, theme: buildTheme(), home: const RootGate()),
    );
  }
}

/// Picks the first screen from the ViewModels: loading, load error, onboarding, sign-in, or home.
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer3<AppViewModel, SessionViewModel, WorkspaceViewModel>(
      builder: (context, app, session, workspaces, _) {
        if (!app.ready) return const _Loading();
        if (app.loadErrorCode != null) return _LoadError(code: app.loadErrorCode!);
        if (!app.onboarded) return const OnboardingScreen();
        if (session.user == null) return const LoginScreen();
        // Signed in but no workspace on this phone yet (sign-up stopped before M03,
        // or a new phone while workspaces are still local): finish with Jenis akun.
        if (workspaces.current == null) return AccountTypeScreen(user: session.user!);
        return const HomeShell();
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RsLogo(size: 56),
            SizedBox(height: 20),
            SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5, color: RsColors.primary)),
          ],
        ),
      ),
    );
  }
}

/// S11 pattern for the app's own data: plain message, error code, retry.
class _LoadError extends StatelessWidget {
  const _LoadError({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: EmptyState(
            icon: Icons.error_outline,
            title: 'Data di HP tidak bisa dibuka',
            body: 'Coba lagi. Kalau tetap gagal, kirim kode di bawah ke admin.',
            action: RsButton(label: 'Coba lagi', icon: Icons.refresh, onPressed: () => context.read<AppViewModel>().init()),
            footer: Text(
              'Kode: $code',
              style: const TextStyle(fontFamily: kMono, fontSize: 14, color: RsColors.ink2),
            ),
          ),
        ),
      ),
    );
  }
}
