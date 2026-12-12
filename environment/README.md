# environment：仓库内隔离环境

`environment/` 是这套笔记的“虚拟环境”：Eigen、Pangolin、Sophus、Ceres、g2o 都安装在这里，系统里只保留 apt 提供的 OpenCV、Boost、glog、gflags、SuiteSparse、OpenBLAS 和编译工具链。

所有文件都在本地仓库内，不存在云端环境或单独的虚拟机。它和 Windows Python venv 的对应关系：

| Windows Python venv | 本仓库 |
| --- | --- |
| `python -m venv venv` | `bash environment/bootstrap.sh` |
| `venv\Scripts\activate` | `source environment/setup.bash` |
| 关闭终端 / `deactivate` | 关闭终端；只影响当前 shell |
| 包装在 `venv\Lib\site-packages` | 库装在 `environment/{include,lib,share}` |

## 目录内容

| 路径 | 说明 |
| --- | --- |
| `include/` | 头文件（Eigen、Pangolin、Sophus、Ceres、g2o） |
| `lib/` | 静态库、共享库和 CMake 配置 |
| `share/` | Eigen / Sophus 的 CMake 配置 |
| `build/` | 中间构建目录，可随时删除 |
| `bin/` | 可执行文件（如 `g2o_viewer`） |
| `bootstrap.sh` | 构建并安装全部组件 |
| `setup.bash` | 激活环境 |
| `requirements.txt` | 基础 apt 依赖（含 Qt5/Qt6、QGLViewer） |
| `install-apt-deps.sh` | 安装 apt 依赖（锁定版本优先，失败回退） |
| `requirements.lock.txt` | 本机实测 apt 版本快照 |
| `versions.lock` | 源码库与工具链版本快照 |

`include/`、`lib/`、`share/`、`build/` 都已随仓库提交，clone 后可以直接使用；如果移动了仓库路径导致 CMake 缓存失效，删除 `build/` 后重新运行 `bootstrap.sh`。

## 组件与版本

| 组件 | 版本 | 来源 | 安装位置 |
| --- | --- | --- | --- |
| Eigen | 3.4.0 | 系统 `libeigen3-dev` 复制 | `include/eigen3`、`share/eigen3/cmake` |
| Pangolin | 0.9.6 | `third_party/Pangolin` | `include/pangolin`、`lib/libpango*`、`lib/cmake/Pangolin` |
| Sophus | 1.24.6 | `third_party/Sophus` | `include/sophus`、`share/sophus/cmake` |
| Ceres | 2.2.0 | `third_party/Ceres` | `include/ceres`、`lib/libceres.a`、`lib/cmake/Ceres` |
| g2o | 20230806 | `third_party/g2o` | `include/g2o`、`lib/libg2o_*.so`、`lib/cmake/g2o` |
| g2o_viewer | 20230806 | g2o 源码，`G2O_BUILD_APPS=ON` | `bin/g2o_viewer` |
| OpenCV | 4.6.0 | 系统 apt | `/usr` |
| Boost | 1.83 | 系统 apt | `/usr` |
| glog / gflags | 0.6.0 / 2.2.2 | 系统 apt | `/usr` |
| SuiteSparse / OpenBLAS | 7.6.1 / 0.3.26 | 系统 apt | `/usr` |
| Qt5 / QGLViewer | 5.15.13 / 2.8.0 | 系统 apt | `/usr` |
| Qt6 / Qt Creator | 6.4.2 / 13.0.0 | 系统 apt | `/usr` |

## 为什么这样分配

| 库 | 位置 | 原因 |
| --- | --- | --- |
| Eigen | `environment/` | header-only，但版本影响 Sophus / Ceres 的 API，固定 3.4.0 |
| Pangolin | `environment/` | 需要按固定 CMake 参数源码构建 |
| Sophus | `environment/` | header-only，版本与 API 变化频繁 |
| Ceres | `environment/` | 需要固定版本和编译选项，避免和系统 `libceres-dev` 混用 |
| g2o | `environment/` | 需要固定版本；viewer 需要单独的 Qt5/QGLViewer 参数 |
| OpenCV | `/usr` | 体积大、系统 ABI 集成多，apt 版本足够 |
| Boost | `/usr` | header-only 为主，apt 版本稳定 |
| glog / gflags | `/usr` | Ceres 依赖，apt 统一维护 |
| SuiteSparse / OpenBLAS | `/usr` | 数值后端，apt 统一维护 ABI |
| Qt5 / Qt6 | `/usr` | GUI 框架带平台插件，装系统级最稳 |

原则：**版本敏感、需要自定义编译参数的库放 `environment/`；系统集成度高、体积大的库用 apt。** 后者由 `requirements.lock.txt` 记录实测版本，前者由 `versions.lock` + `bootstrap.sh` 锁定。

## 构建参数

所有源码组件统一使用：

```text
CMAKE_BUILD_TYPE=Release
CMAKE_INSTALL_PREFIX=$SLAM_ENV_ROOT
CMAKE_PREFIX_PATH=$SLAM_ENV_ROOT
```

| 组件 | 关键 CMake 参数 |
| --- | --- |
| Pangolin | `-DBUILD_EXAMPLES=OFF -DBUILD_TOOLS=OFF` |
| Sophus | `-DBUILD_SOPHUS_TESTS=OFF` |
| Ceres | `-DBUILD_TESTING=OFF -DBUILD_EXAMPLES=OFF -DBUILD_BENCHMARKS=OFF` |
| g2o | `-DBUILD_SHARED_LIBS=ON -DG2O_BUILD_EXAMPLES=OFF -DG2O_BUILD_APPS=OFF -DG2O_USE_OPENGL=OFF` |
| g2o_viewer | `-DBUILD_SHARED_LIBS=ON -DG2O_BUILD_APPS=ON -DG2O_USE_OPENGL=ON` |

源码版本见 `versions.lock`，apt 版本见 `requirements*.lock.txt`。三者一起构成可复现记录。

## 首次安装

从仓库根目录执行：

```bash
cd ~/桌面/SLAM_Learning_for_myself

# 1. apt 依赖
bash environment/install-apt-deps.sh base

# 2. 构建全部组件到 environment/
bash environment/bootstrap.sh
```

`bootstrap.sh` 默认按顺序构建 Eigen、Pangolin、Sophus、Ceres、g2o（含 `g2o_viewer`）。已安装的组件会跳过；如果 `third_party/` 中缺少源码，脚本会先调用 `third_party/fetch.sh` 下载（需要网络）。需要重建时：

```bash
FORCE=1 bash environment/bootstrap.sh
```

只构建其中一部分：

```bash
bash environment/bootstrap.sh base        # Eigen / Pangolin / Sophus
bash environment/bootstrap.sh lecture06   # Ceres / g2o（含 g2o_viewer）
```

`base` 与 `lecture06` 可以分开执行，`lecture06` 依赖 `base` 中的 Eigen。

## 激活

每个新终端执行一次：

```bash
cd ~/桌面/SLAM_Learning_for_myself
source environment/setup.bash
```

确认激活成功：

```bash
echo "$SLAM_ENV_ROOT"
# .../SLAM_Learning_for_myself/environment
```

激活只修改当前 shell 的 `CMAKE_PREFIX_PATH`、`LD_LIBRARY_PATH`、`PKG_CONFIG_PATH` 和 `PATH`，不会写入 `/usr`，也不影响其他终端。

## CMake 配置与构建流程

激活环境后，任意示例都按同一套 CMake 流程构建：

```bash
cd <源码目录>
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
./build/<可执行文件>
```

这三步分别做：

1. **configure**：CMake 读取 `CMakeLists.txt`，执行 `find_package`，把实际命中的 `*_DIR` 打印出来，并在 `build/` 下生成 `CMakeCache.txt`、`CMakeFiles/` 和 Makefile。
2. **build**：按生成的构建规则编译源文件、链接库，产物落在 `build/`。
3. **run**：可执行文件通过 RUNPATH 找到 `environment/lib`；GUI 程序还需要 `DISPLAY`。

所有示例的 `CMakeLists.txt` 都通过 `code/cmake/SlamLocal.cmake` 强制从 `environment/` 查找 Eigen / Pangolin / Sophus / Ceres / g2o，不会静默命中 `/usr`。配置阶段可以检查：

```bash
cmake -S code/lecture_06/ceres_curve_fitting -B /tmp/ceres-check 2>&1 | grep _DIR
# Ceres_DIR=.../environment/lib/cmake/Ceres
# OpenCV_DIR=/usr/lib/x86_64-linux-gnu/cmake/opencv4
```

也可以在每个工程的 `build/` 里运行诊断目标：

```bash
cmake --build build --target envcheck
```

### 各讲构建入口

| 讲次 | 源码目录 | configure / build | 运行 |
| --- | --- | --- | --- |
| 1~2 | `code/lecture_01_02` | `cmake -S . -B build` + `cmake --build build` | `./build/helloslam`、`./build/useHello` |
| 3 | `code/lecture_03/use_eigen` 等 | 每个子目录分别 configure / build | `./build/eigenMatrix`、`eigenGeometry`、`visualizeGeometry` |
| 4 | `code/lecture_04/use_sophus` | `cmake -S . -B build` + `cmake --build build` | `./build/useSophus` |
| 5 | `code/lecture_05` | 章级 configure / build | `./run.sh imageBasics` 等 |
| 6 | `code/lecture_06/ceres_curve_fitting`、`g2o_curve_fitting` | 各自 configure / build | `./build/ceresCurveFitting`、`g2oCurveFitting` |

`build/` 已随仓库提交，用于保留依赖构建缓存；移动路径后建议删除重建，避免 CMakeCache 中的绝对路径失效。

## 验证

```bash
ls "$SLAM_ENV_ROOT/lib/cmake/Pangolin/PangolinConfig.cmake"
ls "$SLAM_ENV_ROOT/share/sophus/cmake/SophusConfig.cmake"
ls "$SLAM_ENV_ROOT/lib/cmake/Ceres/CeresConfig.cmake"
ls "$SLAM_ENV_ROOT/lib/cmake/g2o/g2oConfig.cmake"
```

> 不要用 `cmake --find-package -DNAME=Ceres ...` 验证 Ceres。该模式不会启用 C/C++ 语言，Ceres 的 `FindSuiteSparse.cmake` 会调用 `check_library_exists()`，从而报 `CHECK_FUNCTION_EXISTS needs either C or CXX language enabled`。用真实的 `project(... LANGUAGES CXX)` 工程验证即可。

## Qt 与 g2o_viewer

Qt5、QGLViewer、Qt6、Qt Creator 都在基础 apt 清单中，不再作为可选组件。`bootstrap.sh` 默认构建 g2o 时就带上 g2o_viewer：

```bash
cd ~/桌面/SLAM_Learning_for_myself

bash setup.sh
source environment/setup.bash

g2o_viewer --help
```

`setup.sh` 会安装 Qt5/QGLViewer 并构建 `environment/bin/g2o_viewer`；`bootstrap.sh lecture06` 也会以 `G2O_BUILD_APPS=ON`、`G2O_USE_OPENGL=ON` 构建它。

g2o_viewer 主要用于查看 `.g2o` 图文件；曲线拟合示例本身不依赖它，但环境默认保证它可用。

Qt 6 与 Qt Creator 也已安装，可直接运行：

```bash
qtcreator
```

## 路径与运行时检查

各示例的 `CMakeLists.txt` 通过 `code/cmake/SlamLocal.cmake` 强制从 `environment/` 查找 Eigen、Pangolin、Sophus、Ceres、g2o，并在配置阶段打印实际命中的目录：

```bash
cmake -S code/lecture_06/ceres_curve_fitting -B /tmp/ceres-check 2>&1 | grep _DIR
# Ceres_DIR=.../environment/lib/cmake/Ceres
# OpenCV_DIR=/usr/lib/x86_64-linux-gnu/cmake/opencv4
```

OpenCV 仍来自系统，这是预期行为。

构建树中的可执行文件带有指向 `environment/lib` 的 RUNPATH：

```bash
readelf -d code/lecture_06/g2o_curve_fitting/build/g2oCurveFitting | grep -E 'RPATH|RUNPATH'
env -u LD_LIBRARY_PATH ldd code/lecture_06/g2o_curve_fitting/build/g2oCurveFitting | grep environment
```

安装到 `environment/bin` 的 `g2o_viewer` 使用 `$ORIGIN/../lib`，不依赖手动导出 `LD_LIBRARY_PATH`。

### 环境诊断

在任一示例目录配置后，可以运行：

```bash
cmake --build build --target envcheck
```

它会打印 `SLAM_ENV_ROOT`、`CMAKE_PREFIX_PATH` 以及各库实际命中的 `*_DIR`。

## 清理与重建

```bash
# 只清中间构建文件，保留已安装的库
rm -rf environment/build

# 删除整个环境，重新安装
rm -rf environment/{include,lib,share,build}
bash environment/bootstrap.sh
```

Ceres 的构建过程中可能提示 `Could NOT find METIS`。这是可选依赖，只影响 SuiteSparse 的排序性能，不影响编译和求解；需要时安装 `libmetis-dev`。

## 说明

- 仓库路径包含中文时，Eigen 的 `eigen3.pc` 仍使用系统文件，因为 `pkg-config` 会把中文路径转义成编译器不认的形式。CMake 通过 `environment/share/eigen3/cmake/Eigen3Config.cmake` 使用本地头文件，不依赖 `pkg-config`。
- OpenCV 体积较大，保持系统 apt 版本，不装进 `environment/`。
- 重新执行 `bootstrap.sh` 会覆盖对应组件的安装，但不会自动清理旧的 `environment/build/<组件>`；需要彻底重来时可先删除该目录。
