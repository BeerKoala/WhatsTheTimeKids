# Security policy

## Supported versions

Security fixes are applied to the latest `main` branch.

## Report a vulnerability privately

Use GitHub's private vulnerability reporting in this repository (Security tab →
Report a vulnerability). Do not open a public issue for a suspected
vulnerability. Include a short impact description, the affected commit or
version and how to reproduce it. Never send real children's data.

## Security model

- The app works offline. It has no account, no server, no network requests of
  its own, and no secrets in the app or repository.
- Child profiles, progress and settings stay in the app's local storage on the
  device; see [PRIVACY.md](PRIVACY.md).
- Links in Settings open in the system browser.
- Debug-only UI-test switches are excluded from Release builds;
  `Scripts/verify-release-binary.sh` checks a Release binary for them.
- `Scripts/security-check.sh` scans tracked files for accidentally committed
  credentials.

Keep signing material, App Store Connect keys and local configuration
(`Secrets.xcconfig`) out of the repository; they are ignored by `.gitignore`.
