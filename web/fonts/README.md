Fallback fonts for the Flutter web engine, which would otherwise fetch them
from fonts.gstatic.com. `web/flutter_bootstrap.js` points the engine here.

Folder and file names are the ones the engine asks for. They are listed in
Flutter's `font_fallback_data.dart` and can change with a Flutter upgrade; the
browser console then warns about a missing font.

* `roboto`: the Latin file of the npm package `@fontsource/roboto` 6.0.1.
* `notocoloremoji`: `noto-color-emoji-emoji-400-normal.woff2` of
  `@fontsource/noto-color-emoji` 6.0.1, cut with `pyftsubset` into the ten
  slices the engine expects (their ranges are in `unicode.json` of the 5.x
  package). A slice is only downloaded when a page shows an emoji from it.

Other scripts, such as Chinese or Korean, and rarer symbols are not covered:
they show as empty boxes.
