# Halal Ingredient Checker

An Android and iOS app that reads the ingredient list on a food label and says
whether each ingredient is Halal, Haram, Mashbooh (doubtful) or Unknown, with
the reason and the source. Scanning and checking work offline.

> This app checks ingredient names. It does not certify products and it is not
> a fatwa. Have a qualified scholar or certifier review the database before you
> publish the app.

## How it works

1. **Scan** a label, type or paste the list, or say it.
2. **Choose the area.** The app draws a box around the ingredient list it found
   in the photo. Confirm it or drag it.
3. **Review** the ingredients and correct them. A corrected misreading shows
   what was read.
4. **Results** show an overall status and one card per ingredient. Open a card
   for the reason, the sources and the date they were checked. Doubtful
   ingredients also show what to check and a question to copy and send to the
   manufacturer.
5. **Look up online** is offered for names the database does not have. It asks
   first, every time.
6. **Say an ingredient** in English or Urdu. The app shows what it heard, for
   example "چینی = Sugar", and checks it only after you confirm.
7. **Browse ingredients** searches the whole database by name or E-number and
   filters it by status.

A product is Halal only if every ingredient is Halal. Otherwise the order is
Haram, then Mashbooh, then Unknown.

The app follows a **strict** rule: any doubt or condition from any source makes
an ingredient Mashbooh, even if other authorities clear it. Most packaged food
will therefore show as Mashbooh, so each Mashbooh result is split:

- **High risk:** the ingredient itself may be haram, such as gelatin or E471.
- **Low risk:** only the way it was made is in doubt, such as sugar.

[docs/DATABASE.md](docs/DATABASE.md) explains both rules and how to change them.

## Set up

You need [Flutter 3.50.4](https://docs.flutter.dev/get-started/install) or
newer. Android also needs JDK 17 or newer and Android SDK 36. iOS also needs a
Mac with Xcode.

```sh
flutter pub get
flutter run
```

## Test

```sh
flutter analyze
flutter test                    # logic, database, lookup and screens
flutter test integration_test   # real OCR, on a connected phone or emulator
flutter test test_live          # calls the real online services
```

GitHub Actions runs all of these on every push, on an Android emulator and an
iPhone simulator. See [docs/TESTING.md](docs/TESTING.md) for results.

## Build for release

**Android.** Create a key once and keep it safe. You cannot update a published
app without it.

```sh
keytool -genkey -v -keystore ~/halal-release.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias release
```

Create `android/key.properties` (git ignores it):

```properties
storeFile=/full/path/to/halal-release.jks
storePassword=...
keyAlias=release
keyPassword=...
```

```sh
flutter build appbundle                  # for Google Play
flutter build apk --split-per-abi        # for direct installation
```

Without `key.properties` the APK is signed with a debug key. It installs for
testing, but Google Play rejects it.

**iOS.** Open `ios/Runner.xcworkspace` in Xcode, choose your team under Signing
& Capabilities, then run `flutter build ipa`.

## Code

| Folder | Contents |
| --- | --- |
| `lib/core` | Finding the list in a photo, splitting it, matching names, assessing. Plain Dart. |
| `lib/data` | The SQLite databases |
| `lib/ocr` | One method channel to the phone's text recognition |
| `lib/speech` | One method channel to the phone's speech recognition |
| `lib/lookup` | The optional online lookup |
| `lib/l10n` | All screen text |
| `lib/ui` | Screens and themes |
| `data` | The database in editable text form, with sources |
| `tool` | Builds `assets/ingredients.db` from `data` |

Text recognition is native: ML Kit's bundled model in `MainActivity.kt` and
Apple Vision in `AppDelegate.swift`. Speech recognition is the phone's own:
`SpeechInput.kt` and `SpeechInput` in `AppDelegate.swift`.

## Limits and costs

[docs/LIMITATIONS.md](docs/LIMITATIONS.md) lists the known gaps, the external
services and the costs. Read it before release.
