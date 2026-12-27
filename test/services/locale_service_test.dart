import 'package:bible_read/main.dart';
import 'package:bible_read/services/locale_service.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocaleService.locale.value = null;
  });

  test('follows the browser until a language is chosen', () async {
    await LocaleService.load();
    expect(LocaleService.locale.value, isNull);
  });

  test('a choice is applied, saved and restored', () async {
    await LocaleService.set(const Locale('es'));
    expect(LocaleService.locale.value, const Locale('es'));

    LocaleService.locale.value = null;
    await LocaleService.load();
    expect(LocaleService.locale.value, const Locale('es'));
  });

  test('null goes back to following the browser', () async {
    await LocaleService.set(const Locale('es'));
    await LocaleService.set(null);
    expect(LocaleService.locale.value, isNull);

    await LocaleService.load();
    expect(LocaleService.locale.value, isNull);
  });

  test('a saved language the app no longer has is ignored', () async {
    SharedPreferences.setMockInitialValues({'app.languageCode': 'xx'});
    await LocaleService.load();
    expect(LocaleService.locale.value, isNull);
  });

  testWidgets('the app is wired to the choice', (tester) async {
    // MyApp needs Firebase to build its pages; its MaterialApp is enough here.
    final app = const MyApp(appCheckFailed: false);
    late BuildContext context;
    await tester.pumpWidget(
      Builder(builder: (c) {
        context = c;
        return const SizedBox();
      }),
    );
    final listenable = app.build(context) as ValueListenableBuilder<Locale?>;
    expect(listenable.valueListenable, same(LocaleService.locale));
  });
}
