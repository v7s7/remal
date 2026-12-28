import 'dart:async';
import 'dart:js_interop';

extension type _Place(JSObject _) implements JSObject {
  external void assign(String address);
}

extension type _Shelf(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String text);
  external void removeItem(String key);
}

extension type _Paper(JSObject _) implements JSObject {
  external String get visibilityState;
  external void addEventListener(String what, JSFunction then);
}

extension type _Browser(JSObject _) implements JSObject {
  external String get userAgent;
}

extension type _Shown(JSObject _) implements JSObject {
  external bool get persisted;
}

@JS('location')
external _Place get _location;
@JS('localStorage')
external _Shelf get _shelf;
@JS('document')
external _Paper get _document;
@JS('navigator')
external _Browser get _navigator;
@JS('addEventListener')
external void _on(String what, JSFunction then);

/// What stood behind the # when the page opened. `index.html` takes it out of the address at once.
@JS('cameBack')
external String? get cameBack;

String get agent => _navigator.userAgent;

const _slot = 'rimal2.away';
String? get kept => _shelf.getItem(_slot);
set kept(String? text) => text == null ? _shelf.removeItem(_slot) : _shelf.setItem(_slot, text);

/// The page goes to [address]. This ends only when he comes back without a letter: he tapped Back, or closed the window
/// that an iPhone lays over a game from the Home Screen.
Future<void> leave(String address) {
  final again = Completer<void>();
  void back() => again.isCompleted ? null : again.complete();
  _on('pageshow', ((_Shown e) => e.persisted ? back() : null).toJS);
  _document.addEventListener('visibilitychange', ((JSObject _) => _document.visibilityState == 'visible' ? back() : null).toJS);
  _location.assign(address);
  return again.future;
}
