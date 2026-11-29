# Daya AI Pro v0.9.0 update

This package updates the BEI technical method to an adaptive shared engine for Screener and Backtest. The US technical method remains separate and unchanged in its signal rules.

## Apply

1. Back up the current repository.
2. Replace `lib/main.dart` and `pubspec.yaml` with the versions in this package.
3. Keep your existing `.github/workflows/`, repository secrets, and license/device list unless you intentionally need to change them.
4. Commit to `main` and run GitHub Actions.
5. Verify the build succeeds, then download the APK artifact and install it.

The package is source code, not a prebuilt APK. Do not install until the Actions build succeeds.

See `UPDATE_v0.9.0_ADAPTIVE_BEI.md` for strategy logic and limitations.
