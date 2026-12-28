// Loads a program built for the browser (scripts/web-build.sh,
// docs/adr/1066-*.md) and starts it on the user's first click or key.
//
// Two builds of the program sit beside this file: jspi/ (JavaScript Promise
// Integration) and asyncify/ (for browsers without JSPI). The page loads the
// JSPI build when the browser has the current JSPI API, which V8 documents as
// WebAssembly.Suspending being defined, and the Asyncify build otherwise; the
// build's exports are promising, so WebAssembly.promising must be defined too.
// Page parameters:
//   ?wasm=jspi|asyncify   use that build whatever the browser has
//   ?args=A+B             the program's arguments instead of the build's
//   ?console=1            keep the console text shown over the frames
//   ?scale=N              N page pixels per screen pixel in a window (1: the
//                         size a desktop window has), instead of the largest
//                         whole number that fits
//   ?touch=1|0            the touch controls on, or off; by default they come
//                         on for a phone or a tablet (a coarse pointer) and
//                         at the first touch elsewhere (docs/adr/1071-*.md); a
//                         program whose config.js has a touch layout gets
//                         on-screen keys instead of the pad (docs/adr/1668-*.md)
// window.qbrtPage reports what happens, for people and for tests;
// Module.qbrtState().storage whether the directories of config.js's persist
// are kept across visits (docs/adr/1067-*.md).
(function () {
  'use strict';
  var cfg = window.qbrtConfig || {};
  var params = new URLSearchParams(location.search);
  var jspi = typeof WebAssembly === 'object' && typeof WebAssembly.Suspending === 'function' &&
    typeof WebAssembly.promising === 'function';
  var forced = params.get('wasm');
  var mech = forced === 'jspi' || forced === 'asyncify' ? forced : jspi ? 'jspi' : 'asyncify';
  var args = params.has('args') ? params.get('args').split(' ').filter(Boolean) : cfg.args || [];
  var keepConsole = params.get('console') === '1';
  var touch = params.get('touch') === '1' ? 'on' : params.get('touch') === '0' ? 'off' : 'auto';
  var coarse = window.matchMedia && matchMedia('(pointer: coarse)').matches;

  var stage = document.getElementById('stage');
  var canvas = document.getElementById('canvas');
  var overlay = document.getElementById('overlay');
  var message = document.getElementById('message');
  var con = document.getElementById('console');
  document.getElementById('mech').textContent = mech;
  if (cfg.title)
    document.title = cfg.title;
  // credits.html beside the page: a third-party program's credit and licence (scripts/web-app.sh)
  if (cfg.credits)
    document.getElementById('credits').hidden = false;

  var page = window.qbrtPage = {
    mechanism: mech, jspiDetected: jspi, phase: 'loading', exitCode: null,
    output: '', errors: '', frames: () => 0,
  };

  function say(text) {
    message.textContent = text;
    overlay.hidden = false;
  }

  function fail(text) {
    page.phase = 'error';
    page.errors += text + '\n';
    say(text);
  }

  function write(text) {
    page.output += text + '\n';
    con.textContent += text + '\n';
    if (keepConsole || !page.frames())
      con.hidden = false;
  }

  window.Module = {
    qbrtProgram: cfg.program,
    noInitialRun: true,
    // no console input in a page: a read is at its end
    stdin: function () { return null; },
    print: write,
    printErr: function (text) {
      page.errors += text + '\n';
      write(text);
      console.warn(text);
    },
    onAbort: function (what) { fail('The program stopped: ' + what); },
    onRuntimeInitialized: function () {
      page.phase = 'ready';
      say(coarse ? 'Tap to start' : 'Click or press a key to start');
      overlay.addEventListener('click', start);
      window.addEventListener('keydown', start);
    },
  };

  // The page's directory, or with config.js's storageUp the directory that many
  // levels above it: a page moved down a level (the gallery's apps/NAME/,
  // docs/adr/1550-*.md) keeps the databases it had.
  function storageKey() {
    var dir = new URL('.', location.href).pathname;
    var up = +cfg.storageUp || 0;
    if (!up)
      return dir;
    var parts = dir.split('/');
    return parts.slice(0, Math.max(1, parts.length - 1 - up)).join('/') + '/';
  }

  function start(e) {
    if (page.phase !== 'ready')
      return;
    if (e)
      e.preventDefault();
    overlay.removeEventListener('click', start);
    window.removeEventListener('keydown', start);
    page.phase = 'running';
    overlay.hidden = true;
    var st = Module.qbrtState;
    page.frames = function () { return st().frames; };
    Module.qbrtStart({
      stage: stage, canvas: canvas, args: args, scale: +params.get('scale') || 0, touch: touch, touchKeys: cfg.touch,
      // the directories kept across visits, in databases of this page's
      // directory (docs/adr/1067-*.md)
      persist: cfg.persist || [], storageKey: storageKey(),
      // the console text stays only until the program shows its window
      onFirstFrame: function () { con.hidden = !keepConsole; },
      onEnd: function (code) {
        page.phase = 'ended';
        page.exitCode = code;
        con.hidden = false;
        say(code ? 'The program ended with status ' + code : 'The program ended');
      },
    }).catch(function (err) {
      fail('The program stopped: ' + (err && err.message ? err.message : err));
    });
  }

  // in order: the data package (when the build has one), then the program
  function load(srcs) {
    if (!srcs.length)
      return;
    var s = document.createElement('script');
    s.src = srcs[0];
    s.onload = function () { load(srcs.slice(1)); };
    s.onerror = function () { fail('Cannot load ' + srcs[0]); };
    document.body.appendChild(s);
  }

  if (mech === 'jspi' && !jspi)
    say('This browser has no JSPI; the jspi build may not start');
  load((cfg.data ? [cfg.name + '.data.js'] : []).concat([mech + '/' + cfg.name + '.js']));
})();
