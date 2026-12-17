#!/usr/bin/env bash
# 番茄钟重打包重装：改完 Dart 源码后跑这一条
#
#   ./repack.sh            编译 + 打包 + 安装
#   ./repack.sh --pack     只编译 + 打包，不安装
#
# 版本号改动时同步改 pubspec.yaml 与 rpmbuild/SPECS/pomodoro_app.spec 的 Version。
set -euo pipefail
VERSION="${VERSION:-0.1.0}"
FLUTTER="${FLUTTER:-$HOME/flutter/bin/flutter}"
cd "$(dirname "${BASH_SOURCE[0]}")"

say() { printf '\033[1;36m[番茄钟]\033[0m %s\n' "$*"; }

if [[ "${SKIP_BUILD:-0}" != "1" ]]; then
  say "编译 release…"
  # 依赖是 path 引入的本地包 + 改过 pubspec 时必须跑 pub get，所以不能加 --no-pub
  "$FLUTTER" build linux --release
fi

say "打 tarball + RPM…"
VERSION="$VERSION" MAKE_RPM=1 ./scripts/package-linux.sh build/linux/x64/release/bundle "$VERSION" rpmbuild/out

RPM="$(ls -t rpmbuild/out/pomodoro_app-${VERSION}-1.*.x86_64.rpm 2>/dev/null | head -1)"
[[ -n "$RPM" && -f "$RPM" ]] || { echo "没打出 rpm"; exit 1; }
say "产出 $RPM"

if [[ "${1:-}" == "--pack" ]]; then
  say "只打包，不安装。"
  exit 0
fi

say "安装（需要 sudo）…"
sudo rpm -Uvh --oldpackage --replacepkgs "$RPM"
say "完成。重新打开番茄钟即可使用。"
