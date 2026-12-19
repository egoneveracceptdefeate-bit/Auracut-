import 'package:flutter/foundation.dart';

/// Decides which features are unlocked.
///
/// Owner access: debug builds (the APK you build and install yourself) have
/// every premium feature unlocked. Release builds never do; they will unlock
/// premium only after a verified Google Play subscription, once billing is
/// configured. There is no password or hidden switch in the app.
class Entitlements {
  const Entitlements._();

  /// True only in debug builds.
  static bool get ownerUnlocked => kDebugMode;

  /// Replace the `false` with a verified purchase check when billing exists.
  static bool get hasSubscription => false;

  static bool get isPremium => ownerUnlocked || hasSubscription;
}
