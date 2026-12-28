import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

import 'away.dart';

/// Who says that it is him. The first letter is what the server calls it.
enum Way { apple, google }

/// The signed letter of Apple or Google. No name and no email: the game does
/// not ask for them.
class Pass {
  const Pass(this.token, {this.nonce = '', this.code});
  final String token, nonce;

  /// Only from Apple: needed when he deletes his account.
  final String? code;
}

/// This iPhone is not signed in to Apple, so there is nothing to sign in with.
class NoAppleAccount implements Exception {
  const NoAppleAccount();
}

/// Null when he closed the window.
typedef Signer = Future<Pass?> Function(Way way);

/// Switched on in the build command, once the app is registered at both:
/// `--dart-define=APPLE_LOGIN=true --dart-define=GOOGLE_WEB=… --dart-define=GOOGLE_IOS=…`.
const _apple = bool.fromEnvironment('APPLE_LOGIN'), _web = String.fromEnvironment('GOOGLE_WEB'), _ios = String.fromEnvironment('GOOGLE_IOS');

/// What this phone can do. On an iPhone Apple stands first (rule 4.8), and
/// Google is never there alone. A browser has ways of its own (`away.dart`).
List<Way> get waysHere => kIsWeb
    ? waysOnPage(appleFirst: defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS)
    : switch (defaultTargetPlatform) {
        TargetPlatform.iOS => [if (_apple) Way.apple, if (_apple && _web.isNotEmpty && _ios.isNotEmpty) Way.google],
        TargetPlatform.android => [if (_web.isNotEmpty) Way.google],
        _ => const [],
      };

String _number(math.Random r) => base64Url.encode([for (var i = 0; i < 24; i++) r.nextInt(256)]);

Future<Pass?> signInWith(Way way) async {
  // made for this one try. Its SHA-256 is signed into the letter, and only the server hears the number itself: a letter
  // that somebody steals on the way is worth nothing
  final r = math.Random.secure(), nonce = _number(r), hash = '${sha256.convert(utf8.encode(nonce))}';
  if (kIsWeb) return goAndAsk(way, nonce: nonce, hash: hash, state: _number(r));
  if (way == Way.apple) {
    try {
      final a = await SignInWithApple.getAppleIDCredential(scopes: const [], nonce: hash);
      return a.identityToken == null ? null : Pass(a.identityToken!, nonce: nonce, code: a.authorizationCode);
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      // what Apple says when the phone has no account, or no password for it
      if (e.code == AuthorizationErrorCode.unknown || e.code == AuthorizationErrorCode.notInteractive) throw const NoAppleAccount();
      rethrow;
    }
  }
  final google = GoogleSignInPlatform.instance;
  await google.init(InitParameters(clientId: defaultTargetPlatform == TargetPlatform.iOS ? _ios : null, serverClientId: _web, nonce: hash));
  try {
    // always the window to choose: two brothers may share a phone
    await google.signOut(const SignOutParams());
    final token = (await google.authenticate(const AuthenticateParameters())).authenticationTokens.idToken;
    return token == null ? null : Pass(token, nonce: nonce);
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) return null;
    rethrow;
  }
}
