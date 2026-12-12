#!/usr/bin/env bash
# 一键安装 apt 依赖并构建 environment/ 中的全部组件。
# 用法（在仓库根目录）：
#   bash setup.sh
set -euo pipefail

cd "$(dirname "$0")"

echo "[1/2] 安装 apt 依赖（含 Qt / g2o_viewer / Qt Creator）"
bash environment/install-apt-deps.sh base

echo "[2/2] 构建 environment/"
bash environment/bootstrap.sh

cat <<'MSG'

完成。每个新终端执行：
  source environment/setup.bash

g2o_viewer 已安装到 environment/bin/，可直接运行：
  g2o_viewer
MSG
