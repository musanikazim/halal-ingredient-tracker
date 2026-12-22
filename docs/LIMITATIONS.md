# Limits, dependencies and costs

## What the app cannot know

- **It is not certification.** Labels do not show processing aids, the source
  of an additive, slaughter method or cross-contamination.
- **No scholar has reviewed the database.** It records published positions.
  Get a qualified review before release.
- **Schools of law differ**, for example on shellfish, wine vinegar and
  carmine. Where the sources conflict, the app says Mashbooh and shows both.
- **Halal does not mean safe.** Some listed additives are banned in some
  countries for health reasons.

## Gaps

- **An Urdu speaker has not checked the Urdu text.** Have one read
  `lib/l10n/strings.dart` before release.
- **Urdu covers the screens, not the database.** Ingredient names and detailed
  explanations stay in English, with a short reason in Urdu above them.
- **Low risk does not mean halal.** The split is this app's own summary of what
  the sources say. No authority used here publishes these two levels.
- **The ingredient list is not complete**, and no such list can be. An
  ingredient that is missing shows as Unknown.
- **English names only.** Labels in Latin letters scan, but names in other
  languages mostly come back Unknown. Arabic, Urdu, Hindi, Chinese and similar
  scripts are not read.
- **OCR makes mistakes** on curved, shiny, tiny or low-contrast print. That is
  why the review step cannot be skipped.
- **Most packaged food shows Mashbooh** under the strict rule, because sugar,
  flour, vegetable oil, citric acid and baking soda are Mashbooh. These are
  marked low risk.
- **The online lookup rarely resolves a name.** It works for chemicals with a
  registered number. It cannot help with foods, brands or blends.
- **The Indonesian decree** was signed on 31 August 2026 and takes effect six
  months later.
- **MS 1500 is the 2009 edition.** The 2019 edition has to be bought.
- **Database updates need an app update.** Rulings change, so recheck the
  sources at least once a year.
- **Dark mode follows the phone.** There is no switch in the app.

## External services

| Service | Used for | Cost | Sent |
| --- | --- | --- | --- |
| ML Kit text recognition (in the Android app) | OCR | Free | Nothing |
| Apple Vision (part of iOS) | OCR | Free | Nothing |
| Wikidata | Optional lookup | Free, no key | The ingredient name |
| PubChem | Optional lookup | Free, no key | The ingredient name |
| halalmui.org search | Optional reading links | Free, no key | The ingredient name |

ML Kit normally sends usage statistics to Google. The components that send them
are removed in `AndroidManifest.xml`. Wikidata and PubChem limit fast use and
are sometimes busy; the ingredient then stays Unknown.

## Privacy

The app asks for the camera only. Internet access on Android is used for the
lookup, after consent. A photo is deleted as soon as its text is read. No
history, account or analytics. The phone stores only the chosen language and
names confirmed by a lookup.

## Costs to publish

- Google Play developer account: 25 US dollars, once.
- Apple Developer Program: 99 US dollars a year. Also needed to install on a
  real iPhone for longer than 7 days.
- Both stores ask for a privacy policy page. It is not part of this repository.
