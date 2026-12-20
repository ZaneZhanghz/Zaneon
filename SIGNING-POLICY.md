# Code Signing Policy

Zaneon is a fork of [Bettbox](https://github.com/appshubcc/Bettbox)
(GPL-3.0), itself a fork of FlClash, using the Mihomo core.

## Current status

- **Windows builds are currently unsigned.** The upstream SignPath
  integration is disabled in CI (`SIGNPATH_API_TOKEN` is empty in
  `.github/workflows/build.yaml`); the upstream SignPath project and
  organization do not cover Zaneon. Windows installers and executables
  (`Zaneon-*-windows-*-setup.exe`) are therefore distributed without a
  code-signing certificate, and Windows SmartScreen may warn on first run.
  Only download Zaneon from the official releases page:
  https://github.com/ZaneZhanghz/Zaneon/releases
- **Android builds are signed** with the project's own release keystore
  (alias `zaneon`). CI fails closed: a release build without the keystore
  configured aborts instead of falling back to debug signing.
- **macOS builds are not notarized** at this time; Gatekeeper may require
  a manual override on first launch.

## Future

If Windows code signing is set up for Zaneon (its own SignPath project or
another certificate), this policy will be updated before signed builds are
distributed, describing the signing process and roles.
