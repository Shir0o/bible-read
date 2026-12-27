'use strict';

/**
 * Push notification text in the languages the app supports.
 *
 * The language comes from the reader's private profile (`language`), which the
 * app saves on sign-in. Anything missing or unsupported falls back to English.
 */

// Keep in step with `lib/l10n/bible_books.dart`. Books spelled the same in both
// languages are left out; numbered books share their base name.
const SPANISH_BOOKS = {
  Genesis: 'Génesis',
  Exodus: 'Éxodo',
  Leviticus: 'Levítico',
  Numbers: 'Números',
  Deuteronomy: 'Deuteronomio',
  Joshua: 'Josué',
  Judges: 'Jueces',
  Ruth: 'Rut',
  Kings: 'Reyes',
  Chronicles: 'Crónicas',
  Ezra: 'Esdras',
  Nehemiah: 'Nehemías',
  Esther: 'Ester',
  Psalm: 'Salmos',
  Psalms: 'Salmos',
  Proverbs: 'Proverbios',
  Ecclesiastes: 'Eclesiastés',
  'Song of Songs': 'Cantares',
  Isaiah: 'Isaías',
  Jeremiah: 'Jeremías',
  Lamentations: 'Lamentaciones',
  Ezekiel: 'Ezequiel',
  Hosea: 'Oseas',
  Amos: 'Amós',
  Obadiah: 'Abdías',
  Jonah: 'Jonás',
  Micah: 'Miqueas',
  Nahum: 'Nahúm',
  Habakkuk: 'Habacuc',
  Zephaniah: 'Sofonías',
  Haggai: 'Hageo',
  Zechariah: 'Zacarías',
  Malachi: 'Malaquías',
  Matthew: 'Mateo',
  Mark: 'Marcos',
  Luke: 'Lucas',
  John: 'Juan',
  Acts: 'Hechos',
  Romans: 'Romanos',
  Corinthians: 'Corintios',
  Galatians: 'Gálatas',
  Ephesians: 'Efesios',
  Philippians: 'Filipenses',
  Colossians: 'Colosenses',
  Thessalonians: 'Tesalonicenses',
  Timothy: 'Timoteo',
  Titus: 'Tito',
  Philemon: 'Filemón',
  Hebrews: 'Hebreos',
  James: 'Santiago',
  Peter: 'Pedro',
  Jude: 'Judas',
  Revelation: 'Apocalipsis',
};

const ENGLISH_BOOK = new RegExp(
  `(?<!\\p{L})(${Object.keys(SPANISH_BOOKS)
    .sort((a, b) => b.length - a.length)
    .join('|')})(?!\\p{L})`,
  'gu',
);

const MESSAGES = {
  en: {
    someone: 'Someone',
    amenTitle: '📖 Amen on Your Reading!',
    amenBody: (name) => `${name} said Amen to your reading.`,
    nudgeTitle: 'Encouragement',
    nudgeBody: (name) => `${name} sent you some encouragement.`,
    callerTitle: "You're the caller today",
    callerBody: (reading) =>
      `Today's reading: ${reading}. Tap for the text to share.`,
    callerBodyNoReading: 'Tap for the text to share for today’s call.',
    catchUpTitle: 'A gentle invitation',
    catchUpBody:
      "Yesterday's reading is still waiting whenever you're ready to catch up.",
    reference: (text) => text,
  },
  es: {
    someone: 'Alguien',
    amenTitle: '📖 ¡Amén a tu lectura!',
    amenBody: (name) => `${name} dijo Amén a tu lectura.`,
    nudgeTitle: 'Ánimo',
    nudgeBody: (name) => `${name} te envió ánimo.`,
    callerTitle: 'Hoy te toca a ti',
    callerBody: (reading) =>
      `Lectura de hoy: ${reading}. Toca para ver el texto que puedes compartir.`,
    callerBodyNoReading:
      'Toca para ver el texto que puedes compartir para la llamada de hoy.',
    catchUpTitle: 'Una invitación amable',
    catchUpBody:
      'La lectura de ayer sigue aquí para cuando quieras ponerte al día.',
    reference: (text) => text.replace(ENGLISH_BOOK, (book) => SPANISH_BOOKS[book]),
  },
};

/**
 * @param {unknown} language Saved language code, such as `es`.
 * @returns {typeof MESSAGES.en} Text for that language.
 */
function messagesFor(language) {
  return language === 'es' ? MESSAGES.es : MESSAGES.en;
}

module.exports = { messagesFor };
