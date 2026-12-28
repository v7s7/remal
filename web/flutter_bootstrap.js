{{flutter_js}}
{{flutter_build_config}}

// The game is built twice: as WebAssembly, which needs about half the work for a picture, and as JavaScript for every
// browser that cannot run it. Flutter leaves WebAssembly off in Safari and in everything else on an iPhone. It runs well
// from Safari 26.2 on, so only those get it; an app that does not say its version (Chrome on an iPhone) keeps the JavaScript.
(function () {
  var m = /Version\/(\d+)\.(\d+)/.exec(navigator.userAgent);
  var safari = navigator.vendor === 'Apple Computer, Inc.' && !!m && (+m[1] > 26 || (+m[1] === 26 && +m[2] >= 2));
  // GitHub cannot send the headers for several threads: one is enough, and the console stays quiet
  _flutter.loader.load({ config: { wasmAllowList: { webkit: safari }, forceSingleThreadedSkwasm: true } });
})();
