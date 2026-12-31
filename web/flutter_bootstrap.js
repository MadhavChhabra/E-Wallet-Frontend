{{flutter_js}}
{{flutter_build_config}}

// CanvasKit is the biggest file and normally waits for the service worker, so start
// loading it now. The url has to match the one Flutter uses.
(function () {
  var chromium = navigator.vendor === 'Google Inc.' && 'ImageDecoder' in window &&
      'v8BreakIterator' in Intl && 'Segmenter' in Intl;
  var folder = 'https://www.gstatic.com/flutter-canvaskit/' +
      _flutter.buildConfig.engineRevision + (chromium ? '/chromium/' : '/');
  function fetchEarly(rel, file) {
    var link = document.createElement('link');
    link.rel = rel;
    if (rel === 'preload') link.as = 'fetch';
    link.crossOrigin = 'anonymous';
    link.href = folder + file;
    document.head.append(link);
  }
  fetchEarly('preload', 'canvaskit.wasm');
  fetchEarly('modulepreload', 'canvaskit.js');
})();

_flutter.loader.load({
  serviceWorkerSettings: {
    serviceWorkerVersion: {{flutter_service_worker_version}},
  },
});
