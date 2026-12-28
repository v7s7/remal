import 'dart:convert';

import 'away_none.dart' if (dart.library.js_interop) 'away_web.dart' as page;
import 'hook.dart';
import 'sign_in.dart';

/// Signing in on the web page. The page itself goes to Apple or Google and comes back with the signed letter behind the #
/// of its address, which no server on the way ever sees. So no script of theirs is loaded for everybody who only plays, no
/// window can be blocked, and they are asked only who he is: no name and no email.
///
/// Each is there only with its id in the build command, once this page is registered there (`docs/online.md`).
const _ids = {Way.google: String.fromEnvironment('GOOGLE_WEB'), Way.apple: String.fromEnvironment('APPLE_WEB')};

/// Google lets nobody in through the browser inside Instagram, Snapchat and the like.
final _inside = RegExp(r'Instagram|FBAN|FBAV|FB_IAB|Snapchat|musical_ly|BytedanceWebview|; wv\)');

List<Way> waysOnPage({required bool appleFirst, String? agent, Map<Way, String> ids = _ids}) => [
      for (final w in appleFirst ? const [Way.apple, Way.google] : const [Way.google, Way.apple])
        if (ids[w]!.isNotEmpty && !(w == Way.google && _inside.hasMatch(agent ?? page.agent))) w,
    ];

/// What he answered there. Without a letter he has changed his mind.
typedef Answer = (Way way, Pass? pass);

/// The address of Apple or Google with the question. [hash] is the SHA-256 of the number of this one try.
String question(Way way, {required String id, required String home, required String hash, required String state}) {
  final apple = way == Way.apple;
  return (apple ? Uri.https('appleid.apple.com', '/auth/authorize') : Uri.https('accounts.google.com', '/o/oauth2/v2/auth')).replace(queryParameters: {
    'client_id': id,
    'redirect_uri': home,
    // Apple gives no letter without the code beside it
    'response_type': apple ? 'code id_token' : 'id_token',
    if (apple) 'response_mode': 'fragment' else ...{'scope': 'openid', 'prompt': 'select_account'},
    'state': state,
    'nonce': hash,
  }).toString().replaceAll('+', '%20');
}

/// Leaves the page. Null when he comes back without having gone through with it.
Future<Pass?> goAndAsk(Way way, {required String nonce, required String hash, required String state}) async {
  page.kept = jsonEncode({'way': way.name, 'nonce': nonce, 'state': state, 'at': DateTime.now().millisecondsSinceEpoch});
  // a test page keeps its options, and may have somebody of its own to ask
  final asked = question(way, id: _ids[way]!, home: (hook.isEmpty ? Uri.base.resolve('.') : Uri.base.removeFragment()).toString(), hash: hash, state: state), other = hook['login'];
  // the question stays kept: a game on the Home Screen of an iPhone can be seen again a moment before its answer arrives
  await page.leave(other == null ? asked : '$other/${way.name}?${Uri.parse(asked).query}');
  return null;
}

/// When the page opens: has he just come back? Whatever was kept for it is used up.
Answer? takeAnswer() {
  final text = page.cameBack, kept = page.kept;
  if (text == null) return null;
  page.kept = null;
  return readAnswer(text, kept, DateTime.now());
}

/// Only the answer to the question that this browser asked, and only for a quarter of an hour: a link that somebody else
/// has made signs nobody in.
Answer? readAnswer(String text, String? kept, DateTime now) {
  if (kept == null) return null;
  try {
    final say = Uri.splitQueryString(text.startsWith('#') ? text.substring(1) : text), asked = jsonDecode(kept) as Map<String, dynamic>;
    final age = now.millisecondsSinceEpoch - (asked['at'] as int);
    if (say['state'] != asked['state'] || age < 0 || age > 15 * 60000) return null;
    final way = Way.values.byName(asked['way'] as String), token = say['id_token'] ?? '';
    return (way, token.isEmpty ? null : Pass(token, nonce: asked['nonce'] as String, code: say['code']));
  } catch (_) {
    return null;
  }
}
