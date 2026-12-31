import 'dart:js_interop';

@JS('navigator')
external _Navigator get _navigator;

extension type _Navigator._(JSObject _) implements JSObject {
  external bool? get globalPrivacyControl;
  external String? get doNotTrack;
}

/// Whether the browser sends Global Privacy Control or Do Not Track.
bool browserAsksNotToBeTracked() =>
    _navigator.globalPrivacyControl == true || _navigator.doNotTrack == '1';
