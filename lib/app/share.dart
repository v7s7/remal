import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Where friends find the game. For now the page for testers; the store link
/// takes its place when the game is out.
const gameLink = 'https://v7s7.github.io/remal/';

/// What the game knows about a player, and where to write to. The address is
/// the one on that page.
const privacyLink = '${gameLink}privacy.html', mailLink = 'mailto:rimal2-game@googlegroups.com?subject=Rimal%202';

/// Opens the browser or the mail program of the phone.
Future<void> openLink(String link) async {
  try {
    await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
  } catch (e) {
    debugPrint('Could not open $link: $e');
  }
}

/// A link that opens a duel. The code stands behind the # so that it never
/// reaches the server.
String duelLink(String code) => '$gameLink#d=$code';

/// A link that opens the invitation to a group of friends.
String groupLink(String code) => '$gameLink#g=$code';

/// A link that opens the room of a friend, to walk with him.
String roomLink(String code) => '$gameLink#t=$code';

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
