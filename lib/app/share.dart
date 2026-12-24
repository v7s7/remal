import 'dart:typed_data';
import 'dart:ui';

import 'package:share_plus/share_plus.dart';

/// Where friends find the game. For now the page for testers; the store link
/// takes its place when the game is out.
const gameLink = 'https://v7s7.github.io/remal/';

/// Sends a picture with a few words. [from] is the button on the screen: an
/// iPad opens its share sheet there.
typedef Sharer = Future<void> Function(Uint8List picture, String text, Rect from);

/// The phone's own share sheet. A browser without one saves the picture.
Future<void> sharePicture(Uint8List picture, String text, Rect from) async {
  await SharePlus.instance.share(ShareParams(
    text: text,
    files: [XFile.fromData(picture, mimeType: 'image/png', name: 'rimal2.png')],
    fileNameOverrides: const ['rimal2.png'],
    sharePositionOrigin: from,
  ));
}
