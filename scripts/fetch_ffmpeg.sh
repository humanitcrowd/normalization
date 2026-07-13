#!/usr/bin/env bash
# Fetch a universal2 (arm64 + x86_64) static ffmpeg into resources/ffmpeg.
#
# Why this exists: the app must not ship any Intel-only binary. macOS
# Tahoe 26.4+ shows a "Support Ending for Intel-based Apps" warning when
# an app relies on Rosetta 2, and macOS 28 removes Rosetta entirely. The
# old download source (evermeet.cx) publishes x86_64-only builds — do not
# use it. martin-riedl.de publishes static per-arch macOS builds; this
# script downloads both and stitches them into one universal binary.
#
# Usage (from the repo root, on macOS with Xcode CLT for lipo):
#   ./scripts/fetch_ffmpeg.sh
set -euo pipefail

SITE="https://ffmpeg.martin-riedl.de"
DEST="resources/ffmpeg"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

command -v lipo >/dev/null || {
  echo "Error: lipo not found — run on macOS with Xcode Command Line Tools." >&2
  exit 1
}

# The /redirect/latest/ permalink is the documented stable URL but 404s
# intermittently per arch; fall back to scraping the homepage for the
# newest release build (build ids start with a unix timestamp, so a plain
# sort finds the latest).
resolve_url() {
  local arch="$1" effective
  local permalink="$SITE/redirect/latest/macos/$arch/release/ffmpeg.zip"
  # Resolve to the concrete /download/ URL so the .sha256 sidecar can be
  # fetched from the same path.
  effective="$(curl -fsIL -o /dev/null -w '%{url_effective}' --retry 2 "$permalink" 2>/dev/null)" || effective=""
  if [ -n "$effective" ]; then
    echo "$effective"
    return
  fi
  curl -fsL --retry 3 "$SITE/" \
    | grep -oE "/download/macos/$arch/[0-9]+_[0-9][0-9.]*/ffmpeg\.zip" \
    | sort | tail -n 1 \
    | sed "s|^|$SITE|"
}

verify_sha256() {
  local file="$1" url="$2" expected actual
  expected="$(curl -fsL "$url.sha256" 2>/dev/null | awk '{print $1}')" || true
  if [ -z "${expected:-}" ]; then
    echo "Warning: no sha256 published for $url — skipping checksum" >&2
    return 0
  fi
  actual="$(shasum -a 256 "$file" | awk '{print $1}')"
  if [ "$expected" != "$actual" ]; then
    echo "Error: sha256 mismatch for $url" >&2
    return 1
  fi
}

for arch in arm64 amd64; do
  url="$(resolve_url "$arch")"
  [ -n "$url" ] || { echo "Error: could not find a macOS/$arch ffmpeg release on $SITE" >&2; exit 1; }
  echo "Downloading $url…"
  curl -fL --retry 3 -o "$WORK/$arch.zip" "$url"
  verify_sha256 "$WORK/$arch.zip" "$url"
  unzip -oq "$WORK/$arch.zip" -d "$WORK/$arch"
  bin="$(find "$WORK/$arch" -type f -name ffmpeg | head -n 1)"
  [ -n "$bin" ] || { echo "Error: no ffmpeg binary inside the $arch zip" >&2; exit 1; }
  mv "$bin" "$WORK/ffmpeg-$arch"
done

echo "Creating universal binary…"
lipo -create "$WORK/ffmpeg-arm64" "$WORK/ffmpeg-amd64" -output "$WORK/ffmpeg"
chmod +x "$WORK/ffmpeg"

ARCHS="$(lipo -archs "$WORK/ffmpeg")"
case "$ARCHS" in
  *arm64*) : ;;
  *) echo "Error: expected arm64 in the universal binary, got: $ARCHS" >&2; exit 1 ;;
esac

mkdir -p resources
mv "$WORK/ffmpeg" "$DEST"
echo "OK: $DEST ($ARCHS)"
"$DEST" -version | head -n 1
