import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// OAuth client IDs for "Masuk dengan Google". Public identifiers, not secrets.
/// From GoogleService-Info.plist (CLIENT_ID) and google-services.json (the web client, type 3).
/// Re-check both after running `flutterfire configure` again.
class GoogleConfig {
  static const _ios = '1791707895-v01194jpvmiasvpdlga0k2djqehfjs6e.apps.googleusercontent.com';
  static const webClientId = '1791707895-bhhs2tvfbvrs2mcm8tu7vcfc30hfvp84.apps.googleusercontent.com';

  /// Only iOS takes a client ID; Android reads its own from google-services.json.
  static String? get iosClientId => !kIsWeb && Platform.isIOS ? _ios : null;
}
