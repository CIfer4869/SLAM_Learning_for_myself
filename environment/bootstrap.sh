#!/usr/bin/env bash
# 构建仓库内的隔离环境，所有产物都装在 environment/ 下，不写入 /usr/local。
#
# 用法（从仓库根目录执行）：
#   bash environment/bootstrap.sh              # 构建全部组件
#   bash environment/bootstrap.sh base         # 只构建 Eigen / Pangolin / Sophus
#   bash environment/bootstrap.sh lecture06    # 只构建 Ceres / g2o（含 g2o_viewer）
#   FORCE=1 bash environment/bootstrap.sh      # 忽略已安装标记，强制重建
#
# 依赖：先安装 environment/requirements.txt 中的 apt 包。
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
JOBS="${JOBS:-$(nproc)}"
FORCE="${FORCE:-0}"

PANGOLIN_SRC="$REPO/third_party/Pangolin"
SOPHUS_SRC="$REPO/third_party/Sophus"
CERES_SRC="$REPO/third_party/Ceres"
G2O_SRC="$REPO/third_party/g2o"

log() { printf '\n[%s] %s\n' "$(date +%H:%M:%S)" "$*"; }
fail() { echo "错误：$*" >&2; exit 1; }

usage() {
  sed -n '2,10p' "$0"
}

MODE="${1:-all}"
case "$MODE" in
  all|base|lecture06) ;;
  -h|--help) usage; exit 0 ;;
  *) usage; exit 1 ;;
esac

for cmd in cmake g++ pkg-config; do
  command -v "$cmd" >/dev/null 2>&1 || \
    fail "缺少命令 $cmd，请先安装 environment/requirements.txt 中的 apt 包。"
done

mkdir -p "$ROOT"/{include,lib,share,bin,build} "$ROOT/lib/pkgconfig"

# 缺失的第三方源码由 third_party/fetch.sh 下载
ensure_sources() {
  local -a srcs
  case "$MODE" in
    base)      srcs=("$PANGOLIN_SRC" "$SOPHUS_SRC") ;;
    lecture06) srcs=("$CERES_SRC" "$G2O_SRC") ;;
    all)       srcs=("$PANGOLIN_SRC" "$SOPHUS_SRC" "$CERES_SRC" "$G2O_SRC") ;;
  esac
  local d
  for d in "${srcs[@]}"; do
    if [ ! -d "$d" ]; then
      log "third_party 源码不完整，调用 third_party/fetch.sh"
      bash "$REPO/third_party/fetch.sh"
      return
    fi
  done
}

ensure_sources

check_source() {
  [ -d "$1" ] || fail "找不到源码目录：$1（源码清单和下载方式见 third_party/README.md）"
}

install_eigen() {
  local marker="$ROOT/include/eigen3/Eigen/Core"
  if [ "$FORCE" != "1" ] && [ -f "$marker" ]; then
    log "Eigen 已安装，跳过"
    return
  fi
  log "复制 Eigen 3.4.0 到 $ROOT"
  [ -d /usr/include/eigen3 ] || fail "找不到 /usr/include/eigen3，请安装 libeigen3-dev。"
  rm -rf "$ROOT/include/eigen3" "$ROOT/share/eigen3"
  cp -a /usr/include/eigen3 "$ROOT/include/"
  mkdir -p "$ROOT/share/eigen3/cmake"
  cp -a /usr/share/eigen3/cmake/. "$ROOT/share/eigen3/cmake/"
}

build_component() {
  local name="$1" src="$2" bdir="$3" marker="$4"
  shift 4
  check_source "$src"
  if [ "$FORCE" != "1" ] && [ -f "$marker" ]; then
    log "$name 已安装，跳过（FORCE=1 可重建）"
    return
  fi
  log "构建 $name → $ROOT"
  cmake -S "$src" -B "$ROOT/build/$bdir" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$ROOT" \
    -DCMAKE_PREFIX_PATH="$ROOT" \
    -DEigen3_DIR="$ROOT/share/eigen3/cmake" \
    "$@"
  cmake --build "$ROOT/build/$bdir" --parallel "$JOBS"
  cmake --install "$ROOT/build/$bdir"
}

build_base() {
  install_eigen
  build_component "Pangolin 0.9.6" "$PANGOLIN_SRC" pangolin \
    "$ROOT/lib/cmake/Pangolin/PangolinConfig.cmake" \
    -DBUILD_EXAMPLES=OFF -DBUILD_TOOLS=OFF
  build_component "Sophus 1.24.6" "$SOPHUS_SRC" sophus \
    "$ROOT/share/sophus/cmake/SophusConfig.cmake" \
    -DBUILD_SOPHUS_TESTS=OFF
}

build_lecture06() {
  [ -f "$ROOT/include/eigen3/Eigen/Core" ] || \
    fail "Ceres / g2o 依赖 Eigen，请先执行：bash environment/bootstrap.sh base"
  build_component "Ceres 2.2.0" "$CERES_SRC" ceres \
    "$ROOT/lib/cmake/Ceres/CeresConfig.cmake" \
    -DBUILD_TESTING=OFF -DBUILD_EXAMPLES=OFF -DBUILD_BENCHMARKS=OFF
  build_component "g2o 20230806（含 g2o_viewer）" "$G2O_SRC" g2o \
    "$ROOT/bin/g2o_viewer" \
    -DBUILD_SHARED_LIBS=ON \
    -DG2O_BUILD_EXAMPLES=OFF \
    -DG2O_BUILD_APPS=ON \
    -DG2O_USE_OPENGL=ON \
    -DCMAKE_INSTALL_RPATH='$ORIGIN/../lib'

  [ -x "$ROOT/bin/g2o_viewer" ] || \
    fail "g2o_viewer 未生成，请确认 Qt5 与 QGLViewer 已安装（environment/requirements.txt）"
}

case "$MODE" in
  base) build_base ;;
  lecture06) build_lecture06 ;;
  all) build_base; build_lecture06 ;;
esac

log "环境准备完成"
cat <<MSG

激活环境（每个新终端执行一次）：
  source environment/setup.bash

检查组件：
  ls "\$SLAM_ENV_ROOT/lib/cmake/Pangolin/PangolinConfig.cmake"
  ls "\$SLAM_ENV_ROOT/share/sophus/cmake/SophusConfig.cmake"
  ls "\$SLAM_ENV_ROOT/lib/cmake/Ceres/CeresConfig.cmake"
  ls "\$SLAM_ENV_ROOT/lib/cmake/g2o/g2oConfig.cmake"
  ls "\$SLAM_ENV_ROOT/bin/g2o_viewer"
MSG
