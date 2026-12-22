# Test report

Version 1.1.0, 22 December 2026. The [Actions tab](https://github.com/musanikazim/halal-ingredient-tracker/actions)
holds the current results.

| Check | Where | Result |
| --- | --- | --- |
| Static analysis | Linux | No issues |
| 71 unit, database, lookup and screen tests | Linux | Pass |
| Database rebuilt from `data` is identical to the shipped file | Linux | Pass |
| Online lookup against the real Wikidata, PubChem and LPPOM | Linux | Pass |
| Release APK build | Linux | Pass, 31 MB for arm64 |
| OCR to result, wifi and mobile data off, debug build | Android 14 emulator | Pass |
| OCR to result, wifi and mobile data off, release build | Android 14 emulator | Pass |
| iOS release build, unsigned | macOS 15 | Pass, 18 MB |
| OCR to result, debug build | iPhone simulator | Pass |
| Real camera, real packaging | A phone | **Not tested** |

## What the tests cover

- **Labels:** nested brackets, additive classes, percentages, wrapped lines,
  allergen text, broken input.
- **Matching:** E-number formats, aliases, spelling errors, alert words.
- **Safety:** one doubtful, unknown or misspelt ingredient at any position stops
  a product from being Halal. A close spelling never gives Halal.
- **Database:** every ruling has evidence, no Halal entry rests on a doubtful
  source, and all names lead to their own record.
- **Risk:** gelatin is high and sugar is low, no low-risk entry has a source
  that says haram, and an Unknown ingredient removes a low rating.
- **Browse:** search, filters, and each ingredient listed once.
- **Urdu:** right-to-left layout, phone set to Urdu, choice remembered.
- **Update:** lookups saved by version 1.0 are kept.
- **Lookup:** agreement, disagreement, two meanings, unknown names, no network,
  busy servers. Nothing is sent before consent.
- **Screens:** the full flow, corrections, dark mode, large text on a small
  phone, a database that will not open.
- **Photos:** deleted after success and after failure.

## Found and fixed by these tests

- Scanning failed in the Android release build, though it worked in debug,
  because code shrinking removed classes ML Kit needs. Fixed in
  `android/app/proguard-rules.pro`. Automatic tests now cover the release build.
- "Try again" after a database error did nothing.
- "Cheese (contains: milk), lard" dropped everything after the bracket.

## Test on a phone before release

The OCR test uses a clean label drawn by the test, so it proves that the engine
works, not how well it reads real packaging. Try at least 20 real products,
including curved, shiny and very small print. Also refuse the camera permission,
switch apps while the camera is open, and use the light.
