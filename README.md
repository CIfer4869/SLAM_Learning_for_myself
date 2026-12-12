# SLAM Learning for Myself

这是一个用于学习视觉 SLAM 基础知识和 C++ 工程实践的个人仓库，内容按照《视觉 SLAM 十四讲》的学习顺序逐步整理。

- 第 1~6 讲都有**配合源码的实践记录**，第 6 讲在手写理论推导之外补了 Ceres / g2o 曲线拟合示例；
- 各讲示例均已在当前环境重新编译并运行通过；具体输出见各讲笔记；
- 本地库版本见 `environment/versions.lock`，apt 依赖见 `environment/requirements*.txt`。

## 环境与复现

系统只保留 apt 提供的编译工具链、OpenCV、Boost、glog、gflags、SuiteSparse、OpenBLAS 和 Qt；Eigen、Pangolin、Sophus、Ceres、g2o 安装在仓库内的 `environment/`，避免版本冲突和 `/usr/local` 污染。

最短复现：

```bash
cd ~/桌面/SLAM_Learning_for_myself
bash setup.sh
source environment/setup.bash
```

`setup.sh` 安装 apt 依赖（含 Qt / QGLViewer）并构建全部组件，包括 `g2o_viewer`；组件版本和构建参数见 [环境说明](./environment/README.md)。

每讲笔记的「环境配置」只列本讲新增依赖；具体的 `cmake`、`cmake --build` 和运行命令在每讲末尾的「构建与运行」。

命名约定：目录名用 snake_case（`use_eigen`、`image_basics`）；CMake 目标和可执行文件沿用书上的 camelCase（`eigenMatrix`、`imageBasics`）。两者不同是正常的，不是路径错误。

完整的结构原因和需求清单见 [REQUIREMENTS.md](./REQUIREMENTS.md)。

## 效果预览

第 5 讲用 5 帧 RGB-D 数据拼出的房间点云（约 108 万个点，Pangolin 渲染）：

![RGB-D 点云重建](lecture_note/lecture_05/pointcloud.png)

第 3 讲的 Pangolin 交互窗口（左：实时位姿；右：彩色立方体与坐标轴）：

![Pangolin 可视化](lecture_note/lecture_03/GUI.png)

## 学习进度

| 讲次 | 主题 | 笔记 | 工程 |
| --- | --- | --- | --- |
| 1~2 | C++、g++ 与 CMake 入门 | [笔记](./lecture_note/lecture_01_02/README.md) | [工程](./code/lecture_01_02/) |
| 3 | Eigen 矩阵、几何变换与 Pangolin | [笔记](./lecture_note/lecture_03/README.md) | [工程](./code/lecture_03/) |
| 4 | Sophus 与 SO(3)/SE(3) 李群 | [笔记](./lecture_note/lecture_04/README.md) | [工程](./code/lecture_04/) |
| 5 | 相机模型、双目与 RGB-D 点云 | [笔记](./lecture_note/lecture_05/README.md) | [工程](./code/lecture_05/) |
| 6 | 状态估计与非线性优化 | [笔记](./lecture_note/lecture_06/README.md) | [工程](./code/lecture_06/) |
| 速查 | SLAM 常用函数 | [笔记](./lecture_note/reference/README.md) | — |
| 7~14 | 视觉里程计、后端、回环…… | 待补充 | 待补充 |

> 第 1~5 讲笔记开头有「环境配置」，第 6 讲的环境与示例在第九节；每讲只列**新增**依赖。环境安装、激活与组件版本统一见 [环境说明](./environment/README.md)。

## 快速开始

```bash
cd ~/桌面/SLAM_Learning_for_myself
bash setup.sh
source environment/setup.bash

cd code/lecture_01_02
cmake -B build && cmake --build build
./build/helloslam
```

`setup.sh` 会安装 apt 依赖并构建 `environment/`。其他示例的构建命令见各讲「构建与运行」，环境细节见 [环境说明](./environment/README.md)。

## 课程内容

### 第 1~2 讲：C++、g++ 与 CMake 入门

这一部分主要学习 SLAM 开发所需的基础工具链：

- 使用 `g++` 编译和运行单个 C++ 源文件。
- 理解源文件、头文件、静态库和可执行文件之间的关系。
- 使用 CMake 管理工程、生成构建文件并进行外部构建。
- 创建和链接静态库，理解编译阶段与链接阶段的区别。
- 使用 VS Code、C/C++ 扩展、CMake Tools 和 gdb 进行编辑、构建和调试。
- 排查路径错误、命名空间错误、头文件缺失和 `undefined reference` 等常见问题。

对应工程包含 `main.cpp` 单文件程序、`hello.h` 头文件、`libhello.cpp` 静态库实现和 `useHello.cpp` 调用程序。

[阅读第 1~2 讲笔记](./lecture_note/lecture_01_02/README.md)

### 第 3 讲：Eigen 矩阵、几何变换与 Pangolin 可视化

这一部分开始进入 SLAM 中常用的数学库和可视化工具：

- 使用 Eigen 进行矩阵、向量、特征值和线性方程求解。
- 理解旋转矩阵、角轴、欧拉角、四元数和三维刚体变换。
- 使用 CMake 分别构建 `useEigen`、`useGeometry` 和 `visualizeGeometry` 三个示例。
- 使用 Pangolin 创建 3D 窗口、相机交互、坐标轴和 UI 信息面板。
- 排查 Pangolin 与 libtiff 的链接问题。
- 在 WSL2 中使用 WSLg 运行 Linux 图形程序，并了解 Pangolin 无头模式。
- 结合实际代码学习 Eigen 模板、运算符重载、引用、结构体和链式调用等 C++ 语法。

[阅读第 3 讲笔记](./lecture_note/lecture_03/README.md)

### 第 4 讲：Sophus 与 SO(3)/SE(3) 李群/李代数

这一部分开始引入 SLAM 中常用的位姿表达与流形映射思想：

- 使用 Sophus 中的 `SO3d` 与 `SE3d` 表示三维旋转与刚体位姿。
- 理解 `SO(3)` 与 `SE(3)` 的李群结构，以及对应的 `so(3)` 与 `se(3)` 李代数空间。
- 学习使用 `exp()`、`log()`、`hat()` 与 `vee()` 完成群元素与切空间之间的相互映射。
- 通过 `SO3d::exp(update_so3) * SO3_R` 与 `SE3d::exp(update_se3) * SE3_Rt` 掌握左扰动式位姿增量更新方法。
- 将 Eigen 的旋转矩阵、四元数、齐次位姿表达方式，逐步抽象为 Sophus 的群对象表达。
- 配合 `CMakeLists.txt` 与源码工程结构完成 Sophus 工程的编译与运行。

[阅读第 4 讲笔记](./lecture_note/lecture_04/README.md)

### 第 5 讲：相机模型与图像、双目与 RGB-D 点云

这一部分从数学回到真实的相机数据：

- 理解针孔相机模型、内参矩阵各分量的几何含义，以及径向/切向畸变模型。
- 使用 OpenCV 读取图像、遍历像素，并用 `std::chrono` 计时。
- 手写"反向查表"去畸变，并与 `cv::undistort` 的成熟实现对照。
- 用 SGBM 计算双目视差，按 `Z = f*b/d` 还原深度并生成点云。
- 读取 TUM 格式的 `pose.txt`（四元数顺序为 `qx qy qz qw`），把 RGB-D 反投影后拼接到世界坐标系。
- 用 Pangolin 显示点云，理清 OpenCV / Pangolin / Sophus 三者的 CMake 依赖。
- 排查子目录构建缺失 `find_package`、相对路径与工作目录、snap 版 VSCode 的 `GTK_PATH` 污染等问题。

对应工程包含 `image_basics`（读图与去畸变）、`stereo`（双目点云）和 `rgbd`（RGB-D 拼接）三个子项目，并提供 `run.sh` 一键运行。

[阅读第 5 讲笔记](./lecture_note/lecture_05/README.md)

### 第 6 讲：状态估计与非线性优化（手写笔记 + Ceres/g2o 实践）

这一讲以手写推导为主，并补了两个曲线拟合示例，整理了从概率到最小二乘、再到迭代求解的主线：

- 运动方程、观测方程，以及状态变量 x、路标 y、输入 u、观测 z 的符号约定。
- 贝叶斯公式、最大后验估计（MAP）与最大似然估计（MLE）。
- 高斯噪声下的负对数似然、信息矩阵、马氏距离与最小二乘目标函数。
- 批量状态估计的线性正规方程，以及非线性最小二乘的迭代框架。
- 最速下降、牛顿法、高斯牛顿法与 Levenberg–Marquardt 的推导和流程。
- 这些概念与 Ceres / g2o 中残差块、雅可比、信息矩阵的对应关系。
- 用 Ceres 与 g2o 分别实现同一曲线拟合问题，对照自动微分/数值雅可比、信息矩阵和线性求解器的差异。

[阅读第 6 讲笔记](./lecture_note/lecture_06/README.md)

### SLAM 常用函数速查

这是一份按库归档的速查手册，覆盖 CMake / Eigen / Sophus / OpenCV / Pangolin / Ceres / g2o；入口是索引，按模块拆分文件，便于检索和继续扩展。

[阅读 SLAM 常用函数速查](./lecture_note/reference/README.md)

## 通用环境与运行约定

- **实测环境**：Ubuntu 24.04、g++ 13、CMake 3.28；精确版本见 [versions.lock](./environment/versions.lock)。
- **依赖**：apt 包由 [install-apt-deps.sh](./environment/install-apt-deps.sh) 安装，优先锁定版本，失败回退到包名；Eigen / Pangolin / Sophus / Ceres / g2o 在 `environment/` 内。
- **构建**：所有示例使用外部构建，`build/` 与源码分离；命令写在各讲「构建与运行」。
- **构建快照**：`environment/build` 和 `code/**/build` 都已入库；移动仓库路径后若 CMake 缓存路径失效，删除对应 `build/` 重新 configure 即可。
- **验证**：配置阶段会打印 `Eigen3_DIR`、`Ceres_DIR` 等实际路径；也可运行 `cmake --build build --target envcheck`。
- **运行**：相对路径以当前工作目录为准；GUI 程序需要图形会话。

## 工程目录

```text
SLAM_Learning_for_myself/
├── README.md                   # 仓库说明、学习路线与快速开始
├── REQUIREMENTS.md             # 需求、底层逻辑与设计决策
├── setup.sh                    # 一键安装 apt 依赖并构建 environment/
├── LICENSE
├── .gitignore
├── .gitattributes
├── .vscode/                    # VS Code 工作区配置（相对路径）
├── code/                       # 各讲示例工程
│   ├── cmake/                  # SlamLocal.cmake：强制从 environment/ 查找依赖
│   ├── lecture_01_02/          # C++、静态库与 CMake 基础
│   ├── lecture_03/             # use_eigen / use_geometry / visualize_geometry
│   ├── lecture_04/use_sophus/  # Sophus 与 SO(3)/SE(3)
│   ├── lecture_05/             # image_basics / stereo / rgbd（run.sh 一键运行）
│   └── lecture_06/             # ceres_curve_fitting / g2o_curve_fitting
├── lecture_note/               # 各讲学习笔记
│   ├── lecture_01_02/README.md
│   ├── lecture_03/             # 含 GUI.png 与手写推导图片
│   ├── lecture_04/
│   ├── lecture_05/             # 含 pointcloud.png 与手写推导图片
│   ├── lecture_06/
│   └── reference/              # 速查索引（cmake / eigen / opencv / pangolin / ceres-g2o）
├── environment/                # 仓库内隔离环境（不污染 /usr/local）
│   ├── README.md
│   ├── install-apt-deps.sh     # 安装 apt 依赖（lock 优先，失败回退）
│   ├── requirements.txt        # 基础 apt 包名（含 Qt / QGLViewer）
│   ├── requirements.lock.txt   # 基础 apt 版本快照
│   ├── versions.lock           # 版本与构建参数快照
│   ├── bootstrap.sh            # 构建全部第三方组件（base / lecture06，含 viewer）
│   └── setup.bash              # 每个新终端激活环境
└── third_party/                # 构建本地环境所需的第三方源码
    ├── README.md               # 版本、来源与许可证
    ├── fetch.sh                # 下载缺失源码
    ├── Ceres/                  # 2.2.0（第 6 讲）
    ├── g2o/                    # 20230806（第 6 讲）
    ├── Pangolin/               # 0.9.6
    └── Sophus/                 # 1.24.6
```

后续讲次继续按 `code/lecture_XX` 与 `lecture_note/lecture_XX` 补充，常用函数整理到 `lecture_note/reference/`。
