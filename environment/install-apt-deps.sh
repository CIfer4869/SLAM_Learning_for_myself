#!/usr/bin/env bash
# 安装 apt 依赖：优先使用锁定版本，失败时自动回退到纯包名。
#
# 用法（从仓库根目录执行）：
#   bash environment/install-apt-deps.sh
#   bash environment/install-apt-deps.sh base
#
# Qt5/QGLViewer、Qt6/Qt Creator 已包含在基础清单中。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT/.."

case "${1:-base}" in
  base|viewer|qt)
    NAMES="environment/requirements.txt"
    LOCK="environment/requirements.lock.txt"
    ;;
  *) echo "用法：$0 [base]" >&2; exit 1 ;;
esac

[ -f "$NAMES" ] || { echo "找不到 $NAMES" >&2; exit 1; }
[ -f "$LOCK" ]  || { echo "找不到 $LOCK" >&2; exit 1; }

pkgs() { grep -vE '^\s*(#|$)' "$1" | tr '\n' ' '; }

echo "更新 apt 索引..."
sudo apt update

echo "尝试按锁定版本安装：$LOCK"
if sudo apt install -y $(pkgs "$LOCK"); then
  echo "已按锁定版本安装。"
else
  echo "锁定版本不可用，回退到纯包名：$NAMES"
  sudo apt install -y $(pkgs "$NAMES")
fi
