#!/usr/bin/env bash
# 激活仓库内的隔离环境。只修改当前 shell 的环境变量，不写入 /usr/local。
#
# 用法（从仓库任意位置）：
#   source environment/setup.bash
#
# 每个新终端执行一次；退出 shell 或重新登录即可恢复系统环境。

if [ -n "${BASH_SOURCE[0]:-}" ]; then
  _slam_env_source="${BASH_SOURCE[0]}"
else
  _slam_env_source="$0"
fi
SLAM_ENV_ROOT="$(cd "$(dirname "$_slam_env_source")" && pwd)"
export SLAM_ENV_ROOT

if [ ! -d "$SLAM_ENV_ROOT/include" ]; then
  echo "警告：$SLAM_ENV_ROOT 尚未构建，先执行 bash environment/bootstrap.sh" >&2
fi

# CMake 优先在 environment/ 中查找 Eigen3 / Pangolin / Sophus / Ceres / g2o
export CMAKE_PREFIX_PATH="$SLAM_ENV_ROOT${CMAKE_PREFIX_PATH:+:$CMAKE_PREFIX_PATH}"

# 本地共享库（Pangolin / g2o）的运行时搜索路径
export LD_LIBRARY_PATH="$SLAM_ENV_ROOT/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

# pkg-config：本地库优先；Eigen 的 .pc 仍由系统提供
export PKG_CONFIG_PATH="$SLAM_ENV_ROOT/lib/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"

# 本地可执行文件（如果有）
export PATH="$SLAM_ENV_ROOT/bin${PATH:+:$PATH}"

echo "SLAM 本地环境已激活：$SLAM_ENV_ROOT"
echo "  CMAKE_PREFIX_PATH=$SLAM_ENV_ROOT"
echo "  LD_LIBRARY_PATH=$SLAM_ENV_ROOT/lib"
echo "  系统 apt 依赖（OpenCV / Boost / glog / gflags / SuiteSparse / OpenBLAS）保持不变"
