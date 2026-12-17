import 'package:bible_read/l10n/bible_books.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keeps English references unchanged', () {
    expect(localizeBibleReference('1 John 3', 'en'), '1 John 3');
  });

  test('translates book names for Spanish', () {
    expect(localizeBibleReference('Genesis 1-3', 'es'), 'Génesis 1-3');
    expect(localizeBibleReference('1 Kings 2', 'es'), '1 Reyes 2');
    expect(localizeBibleReference('Revelation', 'es'), 'Apocalipsis');
  });

  test('leaves unknown text alone', () {
    expect(localizeBibleReference('Day 4', 'es'), 'Day 4');
  });
}
