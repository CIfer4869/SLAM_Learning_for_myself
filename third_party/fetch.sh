#!/usr/bin/env bash
# 下载 third_party/ 中缺失的源码包。已存在的目录会跳过。
#
# 用法（从仓库根目录执行）：
#   bash third_party/fetch.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

command -v wget >/dev/null 2>&1 || { echo "需要 wget 下载源码。" >&2; exit 1; }

fetch() {
  local name="$1" url="$2" dir="$3"
  if [ -d "$ROOT/$dir" ] && [ -n "$(ls -A "$ROOT/$dir" 2>/dev/null)" ]; then
    echo "[skip]  $name 已存在：third_party/$dir"
    return
  fi
  echo "[fetch] $name"
  mkdir -p "$ROOT/$dir"
  wget -qO- "$url" | tar -xz -C "$ROOT/$dir" --strip-components=1
}

fetch "Pangolin 0.9.6"  "https://codeload.github.com/stevenlovegrove/Pangolin/tar.gz/refs/tags/v0.9.6" Pangolin
fetch "Sophus 1.24.6"   "https://codeload.github.com/strasdat/Sophus/tar.gz/refs/tags/1.24.6" Sophus
fetch "Ceres 2.2.0"     "https://codeload.github.com/ceres-solver/ceres-solver/tar.gz/refs/tags/2.2.0" Ceres
fetch "g2o 20230806"    "https://codeload.github.com/RainerKuemmerle/g2o/tar.gz/refs/tags/20230806_git" g2o

echo "third_party 源码准备完成。"
