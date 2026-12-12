#!/usr/bin/env bash
# 第 5 讲一键运行脚本：不管你当前在哪个目录，脚本都会自动切到正确的工作目录，
# 并在章级 `build/` 或子目录 `build/` 里找可执行文件。
#
# 用法：
#   ./run.sh imageBasics [图片路径]    默认用 image_basics/ubuntu.png
#   ./run.sh undistort                 去畸变（读取 image_basics/distorted.png）
#   ./run.sh stereo                    双目点云
#   ./run.sh rgbd                      RGB-D 点云拼接
#
# 例：cd ~ && ~/桌面/.../code/lecture_05/run.sh rgbd   也能跑
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 如果当前终端还没激活本地环境，自动加载仓库内的 environment
if [ -z "${SLAM_ENV_ROOT:-}" ] && [ -f "$here/../../environment/setup.bash" ]; then
  # shellcheck disable=SC1091
  source "$here/../../environment/setup.bash" >/dev/null
fi

run_in() {   # $1=子目录  $2=可执行文件名  $3..=传给程序的参数
  local sub="$1" dir="$here/$1" name="$2"
  shift 2
  local bin="" d
  # 章级构建：lecture_05/build/<子目录>/<可执行文件>
  if [ -x "$here/build/$sub/$name" ]; then
    bin="$here/build/$sub/$name"
  fi
  # 子目录构建：lecture_05/<子目录>/build/<可执行文件>
  if [ -z "$bin" ]; then
    for d in build builds out build-debug cmake-build-release; do
      if [ -x "$dir/$d/$name" ]; then bin="$dir/$d/$name"; break; fi
    done
  fi
  if [ -z "$bin" ]; then
    echo "找不到可执行文件，请先构建：" >&2
    echo "  cd \"$dir\" && cmake -B build && cmake --build build -j8" >&2
    exit 1
  fi
  # 在子目录里运行，保证程序里写死的相对路径（./left.png、./pose.txt 等）能读到
  cd "$dir" && exec "$bin" "$@"
}

case "${1:-}" in
  imageBasics)
    shift
    run_in image_basics imageBasics "${1:-$here/image_basics/ubuntu.png}"
    ;;
  undistort)
    shift
    run_in image_basics undistortImage "$@"
    ;;
  stereo)
    shift
    run_in stereo stereoVision "$@"
    ;;
  rgbd)
    shift
    run_in rgbd joinMap "$@"
    ;;
  *)
    echo "用法: $0 {imageBasics|undistort|stereo|rgbd} [参数...]" >&2
    exit 1
    ;;
esac
