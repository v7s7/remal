import 'dart:convert';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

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

/// Null when he closed the window.
typedef Signer = Future<Pass?> Function(Way way);

/// Switched on in the build command, once the app is registered at both:
/// `--dart-define=APPLE_LOGIN=true --dart-define=GOOGLE_WEB=… --dart-define=GOOGLE_IOS=…`.
const _apple = bool.fromEnvironment('APPLE_LOGIN'), _web = String.fromEnvironment('GOOGLE_WEB'), _ios = String.fromEnvironment('GOOGLE_IOS');

/// What this phone can do. On an iPhone Apple stands first (rule 4.8), and
/// Google is never there alone.
List<Way> get waysHere => kIsWeb
    ? const []
    : switch (defaultTargetPlatform) {
        TargetPlatform.iOS => [if (_apple) Way.apple, if (_apple && _web.isNotEmpty && _ios.isNotEmpty) Way.google],
        TargetPlatform.android => [if (_web.isNotEmpty) Way.google],
        _ => const [],
      };

Future<void>? _ready;

Future<Pass?> signInWith(Way way) async {
  if (way == Way.apple) {
    final r = math.Random.secure(), nonce = base64Url.encode([for (var i = 0; i < 24; i++) r.nextInt(256)]);
    try {
      final a = await SignInWithApple.getAppleIDCredential(scopes: const [], nonce: '${sha256.convert(utf8.encode(nonce))}');
      return a.identityToken == null ? null : Pass(a.identityToken!, nonce: nonce, code: a.authorizationCode);
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }
  final google = GoogleSignInPlatform.instance;
  await (_ready ??= google.init(InitParameters(clientId: defaultTargetPlatform == TargetPlatform.iOS ? _ios : null, serverClientId: _web)));
  try {
    // always the window to choose: two brothers may share a phone
    await google.signOut(const SignOutParams());
    final token = (await google.authenticate(const AuthenticateParameters())).authenticationTokens.idToken;
    return token == null ? null : Pass(token);
  } on GoogleSignInException catch (e) {
    if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) return null;
    rethrow;
  }
}
