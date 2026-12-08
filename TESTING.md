# Testing WhatsTheTimeKids

Use synthetic child profiles. Do not put real children's names or other personal
information in test artifacts or GitHub issues.

## Local checks

Generate the project after adding or removing source files:

```bash
.tools/xcodegen/bin/xcodegen generate
xcodebuild test -project WhatsTheTimeKids.xcodeproj -scheme WhatsTheTimeKids \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.2' \
  -parallel-testing-enabled NO
```

Use an installed compatible Simulator if 26.2 is unavailable.

The unit tests cover the curriculum and grading (five correct answers in a row,
four answers within six hours, level minutes), the 12- and 24-hour formats,
German/English/Russian readings and hints, read-aloud text, child profile
persistence and reset, and progress restoration from damaged storage. The UI
tests cover tap answers, the next-question control, journeys and their reset,
settings, language persistence and stage selection. UI tests start with
`--ui-testing`, which uses a fixed lesson seed and in-memory profiles.

## Release checks

```bash
./Scripts/security-check.sh
./Scripts/test-release-guards.sh
xcodebuild analyze -project WhatsTheTimeKids.xcodeproj -scheme WhatsTheTimeKids \
  -configuration Release -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator'
```

Build a Release app and run `Scripts/verify-release-binary.sh` on its binary to
confirm that no UI-test switches are included. Do not distribute an
XCTest-enabled build.

Before a release, also check on a real iPhone and iPad: every language, both
clock formats, read aloud with the ring switch on and off, Spin it, VoiceOver
and the largest Dynamic Type sizes.
