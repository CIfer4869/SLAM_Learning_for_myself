# 仓库需求与设计说明

> 这份文档记录仓库的目标、需求、结构决策和复现逻辑。  
> `README.md` 面向“怎么用”，本文档面向“为什么这样组织、哪些边界不能破”。

## 1. 目标

这个仓库首先是《视觉 SLAM 十四讲》的个人学习记录，其次是一份可以交给别人复现的技术文档。

两个目标同时成立时，取舍原则是：

- 学习笔记保留推导、实验、踩坑过程，不写成纯 API 手册。
- 教程部分必须能按顺序执行，命令、路径、依赖版本和构建产物要能对上。
- 个人习惯优先，但不能牺牲可复现性；如果两者冲突，以“未来还能重建”为准。

## 2. 需求清单

### 2.1 内容

| 编号 | 要求 | 当前实现 |
| --- | --- | --- |
| C1 | 按《视觉 SLAM 十四讲》顺序整理第 1~6 讲 | `lecture_note/lecture_01_02` ~ `lecture_06` |
| C2 | 每讲有可编译、可运行的示例 | `code/lecture_01_02` ~ `lecture_06` |
| C3 | 每讲笔记包含环境、CMake、构建、运行、排错 | 各讲「环境配置」「构建与运行」 |
| C4 | 第 6 讲包含 Ceres / g2o 实践 | `code/lecture_06/{ceres_curve_fitting,g2o_curve_fitting}` |
| C5 | 常用 API 可检索 | `lecture_note/reference/` 分模块 |

### 2.2 结构

| 编号 | 要求 | 当前实现 |
| --- | --- | --- |
| S1 | 源码、笔记、环境、第三方源码分开 | `code/`、`lecture_note/`、`environment/`、`third_party/` |
| S2 | 目录名统一、可预测 | 讲次目录 `lecture_01_02`、`lecture_03` 等 |
| S3 | 每讲正文使用 `README.md` | 所有笔记目录统一 |
| S4 | 速查手册按模块拆分 | `reference/{cmake,eigen,opencv,pangolin,ceres-g2o}.md` |
| S5 | 构建产物不污染源码目录 | 每个工程使用独立 `build/` |

### 2.3 环境

| 编号 | 要求 | 当前实现 |
| --- | --- | --- |
| E1 | 版本敏感的库不装进 `/usr/local` | Eigen / Pangolin / Sophus / Ceres / g2o 安装在 `environment/` |
| E2 | 系统库用 apt 管理 | OpenCV、Boost、glog、gflags、SuiteSparse、OpenBLAS、Qt |
| E3 | 新终端可一键激活 | `source environment/setup.bash` |
| E4 | 从零可重建 | `setup.sh`、`bootstrap.sh`、`install-apt-deps.sh` |
| E5 | apt 版本不会被源更新卡死 | `requirements.txt` 纯包名 + `requirements*.lock.txt` 版本快照 + 自动回退 |
| E6 | Qt / g2o_viewer 默认可用 | Qt5/QGLViewer/Qt6/Qt Creator 并入 `requirements.txt`；`bootstrap.sh` 构建 g2o_viewer |

### 2.4 构建

| 编号 | 要求 | 当前实现 |
| --- | --- | --- |
| B1 | 统一外部构建 | `cmake -S . -B build`，产物在 `build/` |
| B2 | CMake 必须命中 `environment/` | `code/cmake/SlamLocal.cmake` 使用 `NO_DEFAULT_PATH` |
| B3 | 配置阶段能看到实际路径 | 打印 `Eigen3_DIR`、`Pangolin_DIR`、`Sophus_DIR`、`Ceres_DIR`、`g2o_DIR`、`OpenCV_DIR` |
| B4 | 运行时能找到本地 `.so` | 构建树 RUNPATH 指向 `environment/lib`；`g2o_viewer` 使用 `$ORIGIN/../lib` |
| B5 | 默认 Release，可覆盖 | 各工程 `if(NOT CMAKE_BUILD_TYPE)`；第 1~2 讲默认 Debug 便于 gdb |
| B6 | 可诊断依赖来源 | `cmake --build build --target envcheck` |

### 2.5 文档

| 编号 | 要求 | 当前实现 |
| --- | --- | --- |
| D1 | 笔记既能学也能复现 | 每讲“推导 + 命令 + 输出”并存 |
| D2 | 命令从仓库根目录或明确目录执行 | 所有命令给出 `cd` 或说明执行位置 |
| D3 | 不重复维护环境说明 | 环境细节集中在 `environment/README.md`，README 只做入口 |
| D4 | 标题、链接、文件名整齐 | 统一 H1、`README.md`、模块文件名、链接文字 |
| D5 | 数学公式在 GitHub 与 VS Code 都能渲染 | 块公式 `$$`、行内 `$`，避免全角括号紧贴 `$`、避免 `+ ` 开头行 |
| D6 | 语气克制 | 以技术说明为主，保留必要的“注意/差异”，不写说教句 |

### 2.6 交付

| 编号 | 要求 | 当前实现 |
| --- | --- | --- |
| G1 | 源码和教程上传 GitHub | 已推送 |
| G2 | 第三方源码完整 | `third_party/{Pangolin,Sophus,Ceres,g2o}` 全部入库 |
| G3 | 历史可清理 | 结构重构时清理过一次，之后保持增量提交 |
| G4 | 本地构建目录可保留 | `environment/` 全量提交；`code/**/build` 本机快照也已提交 |

## 3. 总体结构

```text
SLAM_Learning_for_myself/
├── README.md                 # 入口：目标、进度、最短复现
├── REQUIREMENTS.md           # 本文档：需求与设计逻辑
├── .vscode/                  # VS Code 工作区配置
├── setup.sh                  # 一键 apt + bootstrap
├── code/                     # 示例源码与 CMake
│   ├── cmake/SlamLocal.cmake # 依赖来源约束 + envcheck + RPATH
│   ├── lecture_01_02/
│   ├── lecture_03/{use_eigen,use_geometry,visualize_geometry}
│   ├── lecture_04/use_sophus/
│   ├── lecture_05/{image_basics,stereo,rgbd}
│   └── lecture_06/{ceres_curve_fitting,g2o_curve_fitting}
├── lecture_note/             # 学习笔记
│   ├── lecture_01_02/README.md
│   ├── ...
│   ├── lecture_06/README.md
│   └── reference/            # 速查索引 + 分模块
├── environment/              # 仓库内隔离环境
│   ├── install-apt-deps.sh
│   ├── requirements.txt / requirements*.lock.txt
│   ├── bootstrap.sh
│   ├── setup.bash
│   ├── versions.lock
│   └── README.md
└── third_party/              # 第三方源码
    ├── Pangolin/
    ├── Sophus/
    ├── Ceres/
    ├── g2o/
    ├── fetch.sh
    └── README.md
```

### 3.1 各层职责

- `code/`：只放源码、CMakeLists、运行所需数据；不放安装产物。
- `lecture_note/`：只放讲解、公式、命令、输出和排错；不复制完整源码。
- `environment/`：放环境脚本、依赖清单和安装结果；安装结果也随仓库提交，便于直接使用。
- `third_party/`：上游源码，不改业务逻辑；构建参数统一由 `bootstrap.sh` 传入。
- 根目录：只放总入口、总需求、总脚本。

## 4. 依赖边界

### 4.1 为什么这样分

| 库 | 位置 | 原因 |
| --- | --- | --- |
| Eigen | `environment/` | header-only，但版本影响 Sophus / Ceres 的 API |
| Pangolin | `environment/` | 需要固定 CMake 参数源码构建 |
| Sophus | `environment/` | 版本/API 变化频繁 |
| Ceres | `environment/` | 需要固定版本与编译选项 |
| g2o | `environment/` | 需要固定版本；viewer 需要单独 Qt5 参数 |
| OpenCV | `/usr` | 体积大、系统 ABI 集成多 |
| Boost | `/usr` | header-only 为主 |
| glog / gflags | `/usr` | Ceres 的系统依赖 |
| SuiteSparse / OpenBLAS | `/usr` | 数值后端，apt 维护 ABI |
| Qt5 / Qt6 | `/usr` | GUI 平台插件必须系统级 |

原则：

1. **版本敏感、需要自定义 flags、需要和系统旧版隔离的库**放 `environment/`。
2. **体积大、系统集成度高、带插件/ABI 约束的库**用 apt。
3. apt 版本由 `requirements*.lock.txt` 记录，本地库由 `versions.lock` 记录。

### 4.2 ABI 边界

Ceres 是静态库，但它链接系统的 glog / gflags / SuiteSparse / OpenBLAS。  
如果系统这些库发生不兼容升级，需要重建 Ceres：

```bash
FORCE=1 bash environment/bootstrap.sh lecture06
```

## 5. 构建链路

```text
setup.sh
  └─ environment/install-apt-deps.sh base
       ├─ 先试 requirements.lock.txt 的精确版本
       └─ 失败自动回退 requirements.txt 的包名
  └─ environment/bootstrap.sh
       ├─ Eigen：从系统 libeigen3-dev 复制
       ├─ Pangolin / Sophus / Ceres / g2o：源码构建并安装到 environment/
       └─ 缺失源码时调用 third_party/fetch.sh

source environment/setup.bash
  ├─ CMAKE_PREFIX_PATH=environment
  ├─ LD_LIBRARY_PATH=environment/lib
  ├─ PKG_CONFIG_PATH=environment/lib/pkgconfig
  └─ PATH=environment/bin

cmake -S <工程> -B <工程>/build -DCMAKE_BUILD_TYPE=Release
  ├─ include code/cmake/SlamLocal.cmake
  ├─ slam_find_local(...) 只从 environment/ 查找
  └─ 打印实际 *_DIR

cmake --build <工程>/build
  ├─ 编译、链接
  └─ 可执行文件带 environment/lib 的 RUNPATH
```

### 5.1 关键命令

```bash
cd ~/桌面/SLAM_Learning_for_myself

bash setup.sh
source environment/setup.bash

cmake -S code/lecture_06/ceres_curve_fitting \
      -B code/lecture_06/ceres_curve_fitting/build \
      -DCMAKE_BUILD_TYPE=Release
cmake --build code/lecture_06/ceres_curve_fitting/build --parallel 8
./code/lecture_06/ceres_curve_fitting/build/ceresCurveFitting
```

### 5.2 依赖诊断

```bash
cmake --build code/lecture_06/ceres_curve_fitting/build --target envcheck
```

输出应包含：

```text
SLAM_ENV_ROOT=.../environment
Eigen3_DIR=.../environment/share/eigen3/cmake
Ceres_DIR=.../environment/lib/cmake/Ceres
OpenCV_DIR=/usr/lib/x86_64-linux-gnu/cmake/opencv4
```

## 6. 可复现性设计

### 6.1 版本锁定

| 文件 | 作用 |
| --- | --- |
| `environment/requirements.txt` | 只写包名，给人看、给 CI 用 |
| `environment/requirements.lock.txt` | `pkg=ver` 实测快照 |
| `environment/versions.lock` | 源码库和工具链版本 |
| `third_party/README.md` | 上游 URL、版本、许可证 |

### 6.2 源码固定

- `third_party/` 存放固定 tag 的上游源码，已全部入库。
- `fetch.sh` 只用于恢复误删目录，不是首次构建的必需步骤。
- `bootstrap.sh` 用固定 CMake 参数构建，不依赖上游默认值。

### 6.3 构建固定

- 所有组件 `CMAKE_BUILD_TYPE=Release`。
- 安装前缀固定为 `environment/`。
- CMake 配置固定为 `CMAKE_PREFIX_PATH=environment/`。
- 构建目录固定为各工程的 `build/`。

## 7. 文档体系

| 文档 | 面向 | 内容 |
| --- | --- | --- |
| `README.md` | 第一次打开仓库 | 目标、进度、最短复现、目录树 |
| `REQUIREMENTS.md` | 想知道设计原因 | 需求、边界、构建链路、决策 |
| `environment/README.md` | 装环境/排错 | apt、bootstrap、激活、CMake 流程、Qt/viewer |
| `lecture_note/lecture_XX/README.md` | 学这一讲 | 推导、源码解读、环境、构建、运行、错误 |
| `lecture_note/reference/README.md` | 查 API | 模块索引、跨库速查 |
| `lecture_note/reference/*.md` | 查具体库 | CMake / Eigen / OpenCV / Pangolin / Ceres-g2o |

## 8. 命名与格式约定

| 对象 | 约定 | 示例 |
| --- | --- | --- |
| 讲次目录 | `lecture_XX` / `lecture_XX_YY` | `lecture_03`、`lecture_01_02` |
| 示例目录 | snake_case | `use_eigen`、`image_basics` |
| CMake 目标/可执行文件 | camelCase，沿用书本 | `eigenMatrix`、`imageBasics` |
| 笔记文件 | `README.md` | 每讲统一 |
| 速查模块 | 小写/短横线更少，语义优先 | `ceres-g2o.md` |
| 一级标题 | `# 第 X 讲：主题` | `# 第 5 讲：相机模型、双目与 RGB-D 点云` |
| 环境章节 | `## 环境配置` | 第 1~5 讲 |
| 构建章节 | `## 构建与运行` | 第 1~5 讲 |
| 链接文字 | 说明用途，不写裸 URL | `[环境说明]` |

数学公式约定：

- 块公式用 `$$ ... $$`，前后空行。
- 行内公式用 `$...$`，`$` 前留空格，避免全角标点紧贴。
- 块公式内容行不要以 `+ ` / `- ` / `* ` / `1. ` 开头，避免被 Markdown 当列表；必要时用 `{}+`。
- 不使用 GitHub 不支持的宏；`cmake --find-package` 不作为 Ceres 验证手段。

## 9. 关键决策记录

| 决策 | 选择 | 理由 | 代价 |
| --- | --- | --- | --- |
| 依赖放哪 | 混合：本地 `environment/` + 系统 apt | 版本敏感库隔离，GUI/大库交给系统 | 文档必须同时覆盖两处 |
| 构建目录 | 每工程独立 `build/` | 示例独立、可单独构建 | 没有根级统一 build |
| 依赖查找 | `SlamLocal.cmake` + `NO_DEFAULT_PATH` | 防止静默命中 `/usr` 旧版 | 必须先激活环境 |
| 运行时路径 | RUNPATH / `$ORIGIN` | 不依赖手动 `LD_LIBRARY_PATH` | 需要 CMake 配置正确 |
| apt 版本 | 包名 + lock + 自动回退 | 系统更新不会卡死安装 | lock 只是参考，不一定可装 |
| 第三方源码 | 全部入库 + fetch 兜底 | clone 后离线可构建 | 仓库约多 20M |
| 速查手册 | 按模块拆分 | 单文件会到一万行，难检索 | 多文件索引成本 |
| Qt/viewer | 系统 Qt5/Qt6 + 默认构建 | GUI 插件系统级最稳，viewer 随时可用 | 基础 apt 体积略大 |

## 10. 当前实现状态

- 第 1~6 讲示例和笔记已完成。
- `environment/` 支持 base / lecture06 两种构建；g2o_viewer 随 lecture06 一起构建。
- Ceres / g2o 源码已入库，`fetch.sh` 保留。
- Qt5、QGLViewer、Qt6、Qt Creator 已安装；`g2o_viewer` 已构建。
- `requirements` 已拆分，`install-apt-deps.sh` 已实现锁定优先/失败回退。
- 速查手册已拆为 5 个模块 + 索引。
- 数学公式、链接、锚点、编码、构建均已检查。

## 11. 复现步骤

```bash
git clone git@github.com:CIfer4869/SLAM_Learning_for_myself.git
cd SLAM_Learning_for_myself

# 1. apt + environment/
bash setup.sh

# 2. 每个新终端
source environment/setup.bash

# 3. 任选一讲构建
cd code/lecture_05
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
./run.sh rgbd
```

Qt / g2o_viewer 默认包含，不需要额外命令：

```bash
g2o_viewer --help
qtcreator
```

## 12. 验收清单

- [ ] `bash setup.sh` 能从零构建 `environment/`
- [ ] `source environment/setup.bash` 后 `echo $SLAM_ENV_ROOT` 正确
- [ ] 每个工程的 `cmake` 输出 `*_DIR` 指向 `environment/`
- [ ] `cmake --build build` 能生成可执行文件
- [ ] `env -u LD_LIBRARY_PATH ldd <可执行文件>` 无 `not found`
- [ ] 笔记中的链接、锚点、代码围栏无失效
- [ ] 数学公式在 GitHub 渲染正常
- [ ] `g2o_viewer --help` 可运行

## 13. 后续计划

- P1-2：给 `g2oCurveFitting` 增加 `--solver=gn|lm|dl`，对比迭代次数和耗时，并写回第 6 讲。
- 第 7 讲之后继续按 `code/lecture_XX` + `lecture_note/lecture_XX` 扩展。
- 新增库时同步更新 `versions.lock`、`requirements*.lock.txt`、`environment/README.md`。
- 新增速查内容时优先加到对应模块，不再往单文件堆。

## 14. 一句话总结

**代码按讲次独立、依赖按边界隔离、构建按固定流程、文档按层级组织；所有“为什么”都能在仓库里找到一条可执行的复现路径。**
