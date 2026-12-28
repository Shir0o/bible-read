{{flutter_js}}
{{flutter_build_config}}

window.addEventListener('flutter-first-frame', () => {
  document.getElementById('loading')?.remove();
});

_flutter.loader.load({
  config: {
    // Serve the engine and its fallback fonts ourselves instead of from
    // Google's CDNs, which would hand them every reader's IP address.
    canvasKitBaseUrl: 'canvaskit/',
    fontFallbackBaseUrl: 'fonts/',
  },
});
