# Test report

Version 1.3.0, 23 December 2026. The [Actions tab](https://github.com/musanikazim/halal-ingredient-tracker/actions)
holds the current results.

| Check | Where | Result |
| --- | --- | --- |
| Static analysis | Linux | No issues |
| 106 unit, database, lookup and screen tests | Linux | Pass |
| Database rebuilt from `data` is identical to the shipped file | Linux | Pass |
| Online lookup against the real Wikidata, PubChem and LPPOM | Linux | Pass |
| Release APK build | Linux | Pass, 31 MB for arm64 |
| OCR to result, wifi and mobile data off, debug build | Android 14 emulator | Pass |
| OCR to result, wifi and mobile data off, release build | Android 14 emulator | Pass |
| iOS release build, unsigned | macOS 15 | Pass, 18 MB |
| OCR to result, debug build | iPhone simulator | Pass |
| Voice to result, with a stand-in speech service that returns fixed text | Android 9 emulator | Pass |
| Real speech in English or Urdu | A phone | **Not tested** |
| Real camera, real packaging | A phone | **Not tested** |

## What the tests cover

- **Labels:** nested brackets, additive classes, percentages, wrapped lines,
  allergen text, broken input.
- **Finding the list:** one ingredient on each line, columns, several
  languages, photos at an angle, misread headings, nutrition tables, addresses.
- **Corrections:** every doubtful and haram name with each letter left out in
  turn never becomes a halal one.
- **Matching:** E-number formats, aliases, spelling errors, alert words.
- **Safety:** one doubtful, unknown or misspelt ingredient at any position stops
  a product from being Halal. A close spelling never gives Halal.
- **Database:** every ruling has evidence, no Halal entry rests on a doubtful
  source, and all names lead to their own record.
- **Risk:** gelatin is high and sugar is low, no low-risk entry has a source
  that says haram, and an Unknown ingredient removes a low rating.
- **Browse:** search, filters, and each ingredient listed once.
- **Update:** lookups saved by earlier versions are kept.
- **Lookup:** agreement, disagreement, two meanings, unknown names, no network,
  busy servers. Nothing is sent before consent.
- **Screens:** the full flow, corrections, dark mode, large text on a small
  phone, a database that will not open.
- **Voice:** Urdu and English sentences, E-numbers in digits and words, every
  Urdu name reaches its entry, a near spelling never clears an ingredient, no
  sound leaves the phone before consent, phones without Urdu.
- **Photos:** deleted after success and after failure.

## Scanning real photos

The five photos that failed for the first user, all of a computer screen, were
read again with ML Kit in an emulator:

| Photo | Version 1.1 | Version 1.2 |
| --- | --- | --- |
| Recipe, one ingredient on each line | Lines merged, steps included | All 9 ingredients |
| Three salads without a heading | One entry for a dozen lines | Every line, three titles left over |
| Nutrition table | Three false ingredients | "Not an ingredient list" |
| Chocolate bar | Address and claims included | All ingredients, nothing else |
| Potato snack | 6 Unknown | All ingredients, none Unknown |

60 photos of real packs from Open Food Facts, chosen at random from 15 country
prefixes, many small or blurred:

| | Version 1.1 | Version 1.2 |
| --- | --- | --- |
| Entries the app produced | 982 | 851 |
| Of those, found in the database | 436 (44%) | 543 (64%) |

This counts recognised names. It does not prove that every ingredient on each
pack was read. The entries still not recognised are mostly unreadable print and
other languages.

## Found and fixed by these tests

- Scanning failed in the Android release build, though it worked in debug,
  because code shrinking removed classes ML Kit needs. Fixed in
  `android/app/proguard-rules.pro`. Automatic tests now cover the release build.
- "Try again" after a database error did nothing.
- "Cheese (contains: milk), lard" dropped everything after the bracket.

## Test on a phone before release

The camera screen itself has not been tried on a phone by the developer. Try at least 20 real products,
including curved, shiny and very small print. Also refuse the camera permission,
switch apps while the camera is open, and use the light.

Say at least 20 ingredients in each language, with the internet on and off, and
refuse the microphone permission once.
