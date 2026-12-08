# Contributing to WhatsTheTimeKids

Thank you for helping. WhatsTheTimeKids began as a fun project for a child learning to
read an analog clock, and welcoming, practical contributions are encouraged.

## Good contributions

- Clock-learning correctness and pedagogy
- Accessibility and age-five usability
- German, English or Russian copy improvements
- Deterministic tests and failure handling
- Privacy and security improvements
- Original fictional themes with clear asset provenance

Please open an issue before a large architectural change. Small fixes can go
straight to a pull request.

## Local setup

1. Install Xcode 26.2+.
2. Run `./Scripts/install-xcodegen.sh` to install the checksum-verified XcodeGen
   2.44.1 binary under `.tools/xcodegen/bin`.
3. Run `.tools/xcodegen/bin/xcodegen generate`.
4. Open `WhatsTheTimeKids.xcodeproj` or build from the command line.

Before opening a pull request, run:

```bash
./Scripts/security-check.sh
./Scripts/test-release-guards.sh
.tools/xcodegen/bin/xcodegen generate
git diff --exit-code -- WhatsTheTimeKids.xcodeproj
test -z "$(git status --porcelain --untracked-files=all -- WhatsTheTimeKids.xcodeproj)"
xcodebuild test \
  -project WhatsTheTimeKids.xcodeproj \
  -scheme WhatsTheTimeKids \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.2' \
  -parallel-testing-enabled NO
```

If that exact Simulator is unavailable, select one listed by
`xcodebuild -project WhatsTheTimeKids.xcodeproj -scheme WhatsTheTimeKids -showdestinations`.

The release-guard command is a separate shell regression suite; its result is
not part of the XCTest count.

## Pull requests

- Keep changes focused and explain the user-visible result.
- Add or update tests for behavior changes.
- Keep the app fully offline.
- Keep German, English and Russian behavior aligned.
- Keep clock grading deterministic and covered by tests.
- Do not add analytics, ads, tracking, or a new network destination without an
  explicit design and privacy review.
- Update `PRIVACY.md`, `SECURITY.md`, or `ASSET_PROVENANCE.md` when relevant.
- Do not commit generated test results, build output, signing files, or secrets.

## Sensitive data

Never put real children's names or other personal data, credentials or signing
material in source, tests, issues, pull requests, screenshots, logs or
`.xcresult` bundles.

Report vulnerabilities privately as described in [SECURITY.md](SECURITY.md),
not in a public issue.

## Artwork

Do not submit franchise characters, logos, celebrity likenesses, copied styles,
or assets with unclear redistribution rights. Include source, model/tool, date,
prompt summary, edits, and license information in `ASSET_PROVENANCE.md`.

By contributing, you agree that your contribution is licensed under the
project's [MIT License](LICENSE) and that you have the right to submit it.
