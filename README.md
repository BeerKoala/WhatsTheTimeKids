<p align="center">
  <img src="WhatsTheTimeKids/Resources/Assets.xcassets/AppIcon.appiconset/icon-1024.png" width="128" alt="What's the Time, Kids? clock superhero icon">
</p>

# What's the Time, Kids?

German: *Wie spät ist es, Kinder?* · Russian: *Который час, дети?*


A playful iPhone and iPad app for learning to read an analog clock, in German,
English and Russian. It works entirely offline: no account, no network, no ads.

[![MIT license](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

## What children can do

- **Learn:** read the clock and pick the matching time from four answers. Five
  correct answers in a row unlock the next stage: full hours, half hours,
  quarters, five-minute steps and every minute. Hints go from the short hand
  to the long hand to the spoken time.
- **Read aloud:** a speaker button under each answer reads the time with the
  iOS voices on the device («half past four», «halb fünf», «половина пятого»).
- **Spin it:** turn the clock hands by hand. Like a real clock, moving the
  minute hand carries the hour hand along, and the minutes are labelled around
  the face.
- **Journey:** a separate saved journey per child, with stars, recent answers
  and any stage to revisit.

Parents can choose the language and a 12- or 24-hour format; both follow the
device by default. Read [PRIVACY.md](PRIVACY.md) for what is stored.

## Run

Use Xcode 26.2 or newer, Swift 6, and iOS/iPadOS 17 or newer. Generate the
project before opening it:

```bash
./Scripts/install-xcodegen.sh
.tools/xcodegen/bin/xcodegen generate
open WhatsTheTimeKids.xcodeproj
```

Choose the `WhatsTheTimeKids` scheme and an iPhone Simulator. To install on a phone,
set your own bundle identifier (`PRODUCT_BUNDLE_IDENTIFIER` in `project.yml`)
and put your signing team in an ignored root `Secrets.xcconfig`:

```xcconfig
DEVELOPMENT_TEAM = ABCDE12345
```

## Tests

See [TESTING.md](TESTING.md). In short:

```bash
xcodebuild test -project WhatsTheTimeKids.xcodeproj -scheme WhatsTheTimeKids \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.2' \
  -parallel-testing-enabled NO
```

## Feedback and contributions

Found a bug or have a learning idea? Open an issue in this repository. Do not
include children's names or other private information. Report security issues
privately as described in [SECURITY.md](SECURITY.md). See
[CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE) for the application source and original bundled project assets;
see [ASSET_PROVENANCE.md](ASSET_PROVENANCE.md). Maintained by Andrii Kryvchykov
([Beer_Koala](https://github.com/Beer-Koala)); based on ZeitHeld by Alex Dess, also under the MIT License.
