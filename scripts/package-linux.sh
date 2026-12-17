#!/usr/bin/env bash
# Package a built Linux bundle into a distributable tarball (and optional RPM).
#
#   scripts/package-linux.sh [bundle_dir] [version] [out_dir]
#
# Environment:
#   MAKE_RPM=1   also build the RPM when rpmbuild is available
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

BUNDLE="${1:-build/linux/x64/release/bundle}"
VERSION="${2:-${VERSION:-0.1.0}}"
OUT_DIR="${3:-dist}"
BIN="$BUNDLE/pomodoro_app"

[[ -x "$BIN" ]] || { echo "missing build output: $BIN" >&2; exit 1; }

mkdir -p "$OUT_DIR" rpmbuild/SOURCES
TARBALL="$OUT_DIR/pomodoro_app-${VERSION}-linux-x64.tar.gz"
tar czf "$TARBALL" \
  --transform "s,^\.,pomodoro_app-${VERSION}," \
  -C "$BUNDLE" .
# The RPM spec's Source0 expects this exact name next to the .spec.
cp "$TARBALL" "rpmbuild/SOURCES/pomodoro_app-${VERSION}.tar.gz"
echo "tarball: $TARBALL"

if [[ "${MAKE_RPM:-0}" == "1" ]]; then
  command -v rpmbuild >/dev/null || { echo "rpmbuild not found" >&2; exit 1; }
  rm -rf "rpmbuild/BUILD/pomodoro_app-${VERSION}-build"
  rpmbuild --define "_topdir $(pwd)/rpmbuild" -bb rpmbuild/SPECS/pomodoro_app.spec
  # The release suffix varies by distro (`-1.x86_64` on Fedora, `-1.fc45.x86_64`
  # locally), so match any release starting with 1 instead of assuming a dot.
  RPM=""
  for candidate in rpmbuild/RPMS/x86_64/pomodoro_app-"${VERSION}"-1*.x86_64.rpm; do
    [[ -f "$candidate" ]] || continue
    if [[ -z "$RPM" || "$candidate" -nt "$RPM" ]]; then
      RPM="$candidate"
    fi
  done
  [[ -n "$RPM" ]] || { echo "no RPM produced for $VERSION" >&2; exit 1; }
  cp "$RPM" "$OUT_DIR/"
  echo "rpm: $OUT_DIR/$(basename "$RPM")"
fi
