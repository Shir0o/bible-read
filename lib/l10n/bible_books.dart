import 'package:flutter/widgets.dart';

/// Spanish names for the canonical English book names used throughout the
/// app (see `ReferenceParser`). Numbered books share their base name, so
/// "1 Kings" becomes "1 Reyes".
const Map<String, String> _spanishBookNames = {
  'Genesis': 'Génesis',
  'Exodus': 'Éxodo',
  'Leviticus': 'Levítico',
  'Numbers': 'Números',
  'Deuteronomy': 'Deuteronomio',
  'Joshua': 'Josué',
  'Judges': 'Jueces',
  'Ruth': 'Rut',
  'Samuel': 'Samuel',
  'Kings': 'Reyes',
  'Chronicles': 'Crónicas',
  'Ezra': 'Esdras',
  'Nehemiah': 'Nehemías',
  'Esther': 'Ester',
  'Job': 'Job',
  'Psalm': 'Salmos',
  'Psalms': 'Salmos',
  'Proverbs': 'Proverbios',
  'Ecclesiastes': 'Eclesiastés',
  'Song of Songs': 'Cantares',
  'Isaiah': 'Isaías',
  'Jeremiah': 'Jeremías',
  'Lamentations': 'Lamentaciones',
  'Ezekiel': 'Ezequiel',
  'Daniel': 'Daniel',
  'Hosea': 'Oseas',
  'Joel': 'Joel',
  'Amos': 'Amós',
  'Obadiah': 'Abdías',
  'Jonah': 'Jonás',
  'Micah': 'Miqueas',
  'Nahum': 'Nahúm',
  'Habakkuk': 'Habacuc',
  'Zephaniah': 'Sofonías',
  'Haggai': 'Hageo',
  'Zechariah': 'Zacarías',
  'Malachi': 'Malaquías',
  'Matthew': 'Mateo',
  'Mark': 'Marcos',
  'Luke': 'Lucas',
  'John': 'Juan',
  'Acts': 'Hechos',
  'Romans': 'Romanos',
  'Corinthians': 'Corintios',
  'Galatians': 'Gálatas',
  'Ephesians': 'Efesios',
  'Philippians': 'Filipenses',
  'Colossians': 'Colosenses',
  'Thessalonians': 'Tesalonicenses',
  'Timothy': 'Timoteo',
  'Titus': 'Tito',
  'Philemon': 'Filemón',
  'Hebrews': 'Hebreos',
  'James': 'Santiago',
  'Peter': 'Pedro',
  'Jude': 'Judas',
  'Revelation': 'Apocalipsis',
};

final RegExp _referencePattern = RegExp(r'^([1-3]\s)?(.+?)(\s+\d.*)?$');

/// Translates a canonical English book name or reference ("1 Kings",
/// "John 3", "Psalm 23-24") into [languageCode]. Returns [text] unchanged
/// for English, unknown book names, and unsupported languages.
String localizeBibleReference(String text, String? languageCode) {
  if (languageCode != 'es') return text;
  final match = _referencePattern.firstMatch(text.trim());
  if (match == null) return text;
  final translated = _spanishBookNames[match.group(2)];
  if (translated == null) return text;
  return '${match.group(1) ?? ''}$translated${match.group(3) ?? ''}';
}

extension BibleBookNamesX on BuildContext {
  /// Book name or reference in the app's current language. Stored data keeps
  /// English names; only the displayed text changes.
  String bibleRef(String text) => localizeBibleReference(
        text,
        Localizations.maybeLocaleOf(this)?.languageCode,
      );
}

/// Short book names for small tiles, in Bible order.
const List<String> _englishShortNames = [
  'Gen', 'Exod', 'Lev', 'Num', 'Deut', 'Josh', 'Judg', 'Ruth', '1 Sam', //
  '2 Sam', '1 Kgs', '2 Kgs', '1 Chr', '2 Chr', 'Ezra', 'Neh', 'Esth', 'Job',
  'Ps', 'Prov', 'Eccl', 'Song', 'Isa', 'Jer', 'Lam', 'Ezek', 'Dan', 'Hos',
  'Joel', 'Amos', 'Obad', 'Jonah', 'Mic', 'Nah', 'Hab', 'Zeph', 'Hag',
  'Zech', 'Mal', 'Matt', 'Mark', 'Luke', 'John', 'Acts', 'Rom', '1 Cor',
  '2 Cor', 'Gal', 'Eph', 'Phil', 'Col', '1 Th', '2 Th', '1 Tim', '2 Tim',
  'Titus', 'Phlm', 'Heb', 'Jas', '1 Pet', '2 Pet', '1 Jn', '2 Jn', '3 Jn',
  'Jude', 'Rev',
];
const List<String> _spanishShortNames = [
  'Gén', 'Éx', 'Lev', 'Núm', 'Deut', 'Jos', 'Jue', 'Rut', '1 Sam', //
  '2 Sam', '1 Rey', '2 Rey', '1 Cr', '2 Cr', 'Esd', 'Neh', 'Est', 'Job',
  'Sal', 'Prov', 'Ecl', 'Cant', 'Is', 'Jer', 'Lam', 'Ez', 'Dan', 'Os',
  'Joel', 'Am', 'Abd', 'Jon', 'Miq', 'Nah', 'Hab', 'Sof', 'Hag',
  'Zac', 'Mal', 'Mat', 'Mar', 'Luc', 'Juan', 'Hech', 'Rom', '1 Cor',
  '2 Cor', 'Gál', 'Ef', 'Fil', 'Col', '1 Tes', '2 Tes', '1 Tim', '2 Tim',
  'Tito', 'Flm', 'Heb', 'Sant', '1 Ped', '2 Ped', '1 Jn', '2 Jn', '3 Jn',
  'Jud', 'Apoc',
];

/// The short names of the 39 books of the Old Testament or the 27 of the New.
List<String> shortBookNames(
  String? languageCode, {
  required bool oldTestament,
}) {
  final names = languageCode == 'es' ? _spanishShortNames : _englishShortNames;
  return oldTestament ? names.sublist(0, 39) : names.sublist(39);
}
