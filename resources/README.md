# Build resources

## `ffmpeg` (not committed)

Static **universal2** (arm64 + x86_64) macOS build, assembled before the build by:

```bash
./scripts/fetch_ffmpeg.sh
```

The script downloads the latest static release builds for both architectures from <https://ffmpeg.martin-riedl.de/>, stitches them into one binary with `lipo`, and verifies the result contains arm64.

> **Do not use evermeet.cx builds** — despite what older docs here said, they
> are x86_64-only (the maintainer explicitly does not provide Apple Silicon
> builds). Bundling one makes the app depend on Rosetta 2: macOS Tahoe 26.4+
> shows a "Support Ending for Intel-based Apps" warning at launch, and the
> app breaks entirely when macOS 28 removes Rosetta. `build_and_sign.sh`
> refuses to build if `resources/ffmpeg` lacks an arm64 slice.

## `icon.icns` / `icon.png` (committed)

The shipped app icon, plus a PNG copy for the README. Both are generated from `icon-src/charlie.svg` by running this from the repo root:

```bash
python scripts/build_icon.py
```

That script renders the SVG over a rounded-square `#1C1D20` panel and writes both the `.icns` (every macOS size, from 16 up to 1024@2x) and the `.png`. Edit `icon-src/charlie.svg` and re-run to refresh.

## `entitlements.plist` (committed)

Hardened-runtime entitlements applied during signing. The build script (`scripts/build_and_sign.sh`) passes this to `codesign` when sealing the main bundle.
