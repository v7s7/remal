import 'dart:typed_data';
import 'dart:ui';

import 'package:share_plus/share_plus.dart';

/// Where friends find the game. For now the page for testers; the store link
/// takes its place when the game is out.
const gameLink = 'https://v7s7.github.io/remal/';

/// A link that opens a duel. The code stands behind the # so that it never
/// reaches the server.
String duelLink(String code) => '$gameLink#d=$code';

/// A link that opens the invitation to a group of friends.
String groupLink(String code) => '$gameLink#g=$code';

/// The group in a link or a message, or null.
String? groupIn(String text) => RegExp(r'#g=([2-9A-HJKMNP-Z]{6})(?![A-Za-z0-9])').firstMatch(text)?.group(1);

/// Sends a few words, with a picture or without. [from] is the button on the
/// screen: an iPad opens its share sheet there.
typedef Sharer = Future<void> Function(Uint8List? picture, String text, Rect from);

/// The phone's own share sheet. A browser without one saves the picture.
///
/// A link goes without a picture: chat apps draw their own card for it, and some
/// throw the words away when a picture comes with them.
Future<void> sharePicture(Uint8List? picture, String text, Rect from) async {
  await SharePlus.instance.share(ShareParams(
    text: text,
    files: picture == null ? null : [XFile.fromData(picture, mimeType: 'image/png', name: 'rimal2.png')],
    fileNameOverrides: picture == null ? null : const ['rimal2.png'],
    sharePositionOrigin: from,
    mailToFallbackEnabled: false,
  ));
}
