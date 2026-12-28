import 'package:bible_read/services/app_check_service.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('App Check stays off on the web without a reCAPTCHA key', () {
    expect(webAppCheckProvider(siteKey: ''), isNull);
    expect(webAppCheckProvider(), isNull, reason: 'the default build has none');
  });

  test('App Check uses reCAPTCHA Enterprise when the build has a key', () {
    final provider = webAppCheckProvider(siteKey: 'site-key');
    expect(provider, isA<ReCaptchaEnterpriseProvider>());
    expect(provider!.siteKey, 'site-key');
  });
}
