# 第 3 讲：Eigen、CMake 与 Pangolin 可视化

> 当前实际环境：Ubuntu 24.04.4 LTS 原生系统，g++ 13.3.0、CMake 3.28.3；CPU 为 Intel Core i7-14650HX（16 核 24 线程），内存 15 GiB，GPU 为 Intel UHD 核显 + NVIDIA RTX 4060 Laptop。X11 下 `DISPLAY` 有值（本机当前为 `:0`），可直接运行 Pangolin 窗口。
> 本讲对应高翔《视觉 SLAM 十四讲》第三讲实践，覆盖依赖安装、CMake 构建、Eigen 矩阵运算、Eigen 几何变换、Pangolin 3D 可视化，以及 Pangolin 与 TIFF 的链接问题。
> 重点记录：Eigen 作为头文件库的使用方式、三个独立示例的构建流程、Pangolin 的编译安装、TIFF 链接问题的成因，以及无头模式的用法。

---

## 环境配置

本讲在工具链之上，第一次引入 **Eigen**（纯头文件）和 **Pangolin**（需要从源码编译），以及它们依赖的 TIFF / OpenGL 库。完整清单见 [environment/requirements.txt](../../environment/requirements.txt)。

### 本讲新增

| 依赖 | 版本 | 用途 |
| --- | --- | --- |
| `libeigen3-dev` | 3.4.0 | 矩阵、几何变换（header-only，不需要链接）；bootstrap 会复制到 `environment/include/eigen3` |
| `libtiff-dev` / `libjpeg-dev` / `libpng-dev` | 4.5.1 / 8c / 1.6.43 | Pangolin 图像模块的编解码依赖，其中 TIFF 还用于解决 `undefined reference to TIFF*` |
| `pkg-config` | 1.8.1 | 查询 Eigen 的编译参数；第 5 讲也用于 OpenCV。Pangolin 没有 `.pc` 文件 |
| Pangolin 构建依赖 | — | OpenGL / X11 / Wayland / Python3：`libgl1-mesa-dev`、`libegl1-mesa-dev`、`libglew-dev`、`libepoxy-dev`、`libx11-dev`、`libxkbcommon-dev`、`libwayland-dev`、`libpython3-dev` |
| Pangolin | 0.9.6 | 3D 可视化，源码编译到 `environment/` |

```bash
sudo apt install -y libeigen3-dev libtiff-dev libjpeg-dev libpng-dev pkg-config \
    libgl1-mesa-dev libegl1-mesa-dev libglew-dev libepoxy-dev \
    libx11-dev libxkbcommon-dev libwayland-dev libpython3-dev
```

Pangolin 不在 apt 源里，由 `environment/bootstrap.sh` 从 `third_party/Pangolin` 构建并安装到 `environment/`，不写入 `/usr/local`。组件、版本和完整安装步骤见 [环境说明](../../environment/README.md)。

```bash
cd ~/桌面/SLAM_Learning_for_myself
bash environment/bootstrap.sh base   # Eigen / Pangolin / Sophus
source environment/setup.bash
```

后续所有 `cmake` 命令都应在已激活的终端执行；新开终端后重新执行 `source environment/setup.bash`。

### 验证

```bash
source environment/setup.bash
pkg-config --modversion eigen3        # 3.4.0
ls "$SLAM_ENV_ROOT/include/eigen3"    # Eigen  signature_of_eigen3_matrix_library  unsupported
ls "$SLAM_ENV_ROOT/lib/cmake/Pangolin/PangolinConfig.cmake"
```

> Pangolin 0.9.6 **不生成** `pangolin.pc`，所以 `pkg-config --modversion pangolin` 会失败，这是正常的；判断是否装好要看 `environment/lib/cmake/Pangolin/PangolinConfig.cmake`。

### 图形环境

- 原生 Ubuntu：X11 会话下 `DISPLAY` 有值即可直接运行；本机当前为 `:0`（登录会话不同时可能变化）。报 `Failed to open X display` 时，先检查当前终端是否登录在图形会话中（例如 `sudo -i` 或纯 TTY 里会丢失 `DISPLAY`）。

### 截至本讲的累计依赖

| 类别 | 内容 |
| --- | --- |
| 工具链 | g++、make、cmake、gdb |
| 数学库 | Eigen 3.4.0 |
| 可视化 | Pangolin 0.9.6、OpenGL / X11 / Wayland |
| 图像 | libtiff |

---

## 一、当前工程结构与学习顺序

本讲的 C++ 示例不在讲义目录中，而在 `code/lecture_03` 下。三个子目录都是**独立的 CMake 小工程**，每个目录各自拥有一个 `CMakeLists.txt`、一个源文件和一个 `build` 构建目录：

```text
SLAM_Learning_for_myself/
├── code/lecture_03/
│   ├── use_eigen/
│   │   ├── CMakeLists.txt
│   │   ├── eigenMatrix.cpp
│   │   └── build/
│   ├── use_geometry/
│   │   ├── CMakeLists.txt
│   │   ├── eigenGeometry.cpp
│   │   └── build/
│   └── visualize_geometry/
│       ├── CMakeLists.txt
│       ├── visualizeGeometry.cpp
│       └── build/
├── third_party/Pangolin/      # Pangolin 0.9.6 源码
└── lecture_note/lecture_03/README.md
```

三个示例建议按下面顺序学习：

| 示例 | 主要内容 | 运行结果 |
| --- | --- | --- |
| `useEigen` | 固定尺寸矩阵、动态矩阵、矩阵运算、特征值和线性方程求解 | 终端输出矩阵和计时结果 |
| `useGeometry` | 旋转矩阵、角轴、欧拉角、欧氏变换、四元数 | 终端输出旋转和位姿结果 |
| `visualizeGeometry` | Pangolin 窗口、相机交互、坐标轴、旋转和平移信息显示 | 弹出 3D 可视化交互窗口，实时显示旋转矩阵、平移、欧拉角和四元数 |

建议先理解 `useEigen` 的矩阵类型，再学习 `useGeometry` 的位姿表示，最后阅读 `visualizeGeometry` 中如何把相机状态转换成 Eigen 的旋转矩阵、平移向量、欧拉角和四元数。

### 当前硬件与图形环境

以下信息来自本机（原生 Ubuntu，非虚拟机）：

| 项目 | 当前值 | 对本讲的影响 |
| --- | --- | --- |
| 系统 | Ubuntu 24.04.4 LTS | 内核 `7.0.0-43-generic` |
| CPU | Intel Core i7-14650HX | 16 核 24 线程，可并行编译 |
| 内存 | 15 GiB | Eigen 示例占用很少，Pangolin 构建也不必担心 OOM |
| Swap | 4.0 GiB | 正常情况下几乎不用 |
| 图形环境 | X11，`DISPLAY=:0` | 直接支持 Pangolin GUI |
| GPU | Intel UHD 核显 + NVIDIA RTX 4060 Laptop 8 GB | 本讲不涉及 CUDA |

可以用下面的命令重新检查环境：

```bash
cat /etc/os-release
uname -a
lscpu | grep -E 'Model name|CPU\(s\)|Thread|Core|Socket'
free -h
df -h /
echo "DISPLAY=$DISPLAY"
lspci | grep -i nvidia
```

本机 24 个逻辑线程、15 GiB 内存，三个示例的构建用 `cmake --build . --parallel 8` 足够；并行数不必开满，按内存留出余量更稳。

---

## 二、环境准备：编译工具与依赖安装

> 本讲需要的完整依赖、版本与安装顺序，见文首「环境配置」；这一节保留安装过程与报错处理的细节。

### 1. 基础编译工具安装

```bash
sudo apt update
sudo apt install g++ make cmake
```

- **g++**：C++编译器，负责将源码编译为可执行程序。
- **cmake**：构建脚本生成工具，读取`CMakeLists.txt`生成Makefile，不直接编译代码。

### 2. Eigen3 矩阵库安装

Eigen是SLAM中最常用的矩阵运算库，属于**纯头文件库（header-only）**，没有二进制库文件，只需包含头文件即可使用。

#### 正确安装方式

```bash
sudo apt install libeigen3-dev
```

- 包名是 `libeigen3-dev`；不带 `-dev` 的包不提供头文件。
- 安装后头文件位于 `/usr/include/eigen3`。

#### 验证安装

```bash
ls /usr/include/eigen3
# 输出：Eigen  signature_of_eigen3_matrix_library  unsupported
```

看到`Eigen`目录即安装成功。

> 注意：Eigen库无需链接，编译时只需指定头文件路径，不会出现`undefined reference`错误。

### 3. Pangolin 与 TIFF 依赖

`visualizeGeometry` 依赖 Pangolin 的头文件和动态库，同时会间接使用图像模块依赖的 libtiff。基础依赖可以先安装：

```bash
sudo apt install libtiff-dev pkg-config
```

Pangolin 不是 Eigen 这样的 header-only 库，需要先编译安装，使 CMake 能找到 `pangolin/pangolin.h`、Pangolin 库和 CMake 配置文件。本仓库把它装在 `environment/`（步骤见文首「环境配置」）；激活环境后 `find_package(Pangolin REQUIRED)` 会优先找到这份配置。

---

## 三、CMake 构建系统核心概念

### 1. CMake 角色与执行流程

CMake本身不是编译器，而是**构建系统生成器**：

- `cmake ..`：读取`CMakeLists.txt`，生成Makefile（配置阶段）
- `make`：根据Makefile调用g++完成编译和链接（构建阶段）
- 运行生成的可执行文件。

标准构建流程：

```bash
mkdir build && cd build
cmake ..
make -j4
./程序名
```

### 2. 头文件 vs 库文件

| 类型 | 作用 | 阶段 | 典型报错 | 解决方式 |
| --- | --- | --- | --- | --- |
| 头文件 `.h/.hpp` | 声明函数、类，供编译器检查 | 编译期 | `fatal error: xxx: No such file or directory` | `include_directories()` |
| 库文件 `.so/.a` | 函数二进制实现，供链接器使用 | 链接期 | `undefined reference to xxx` | `target_link_libraries()` |

- **Header-only库**（如Eigen）只有头文件，不存在链接错误。
- **完整库**（如Pangolin、OpenCV）需要同时配置头文件路径和链接库。

“编译通过”只说明源文件能够生成目标文件；还需要链接成功，程序才会生成。动态库缺失时，运行阶段仍可能失败。

### 3. 三个工程的 CMake 配置

- `use_eigen` / `use_geometry`：`find_package(Eigen3 REQUIRED)`，链接 `Eigen3::Eigen`，C++17。
- `visualize_geometry`：额外 `find_package(Pangolin REQUIRED)`，链接 Pangolin 和 `tiff`。

本仓库当前的 `use_eigen/CMakeLists.txt`（省略了文件顶部的 4 行环境检查）：

```cmake
cmake_minimum_required(VERSION 3.16)
project(useEigen LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

slam_find_local(Eigen3)   # 只从 environment/ 查找，并打印 Eigen3_DIR
add_executable(eigenMatrix eigenMatrix.cpp)
target_link_libraries(eigenMatrix PRIVATE Eigen3::Eigen)

slam_add_envcheck()
```

书本旧写法直接硬编码系统路径：

```cmake
include_directories(/usr/include/eigen3)
add_executable(eigenMatrix eigenMatrix.cpp)
```

硬编码路径依赖系统安装位置，换机器或使用 `environment/` 时容易找不到头文件。`slam_find_local(Eigen3)` 只允许从 `environment/` 查找，不会静默命中系统 Eigen。

---

## 四、示例一：Eigen 矩阵运算 `useEigen`

### 1. 构建与运行：矩阵示例

当前 `use_eigen/CMakeLists.txt` 使用 Release 模式、C++17 和 `Eigen3::Eigen` 导入目标，生成 `eigenMatrix`：

```bash
cd ~/桌面/SLAM_Learning_for_myself/code/lecture_03/use_eigen
mkdir -p build
cd build
cmake ..
make -j4
./eigenMatrix
```

也可以使用 CMake 的统一构建接口：

```bash
cmake --build . --parallel 4
```

### 2. 源码演示的 Eigen 类型

`eigenMatrix.cpp` 同时展示了固定尺寸和动态尺寸矩阵：

```cpp
Eigen::Matrix<float, 2, 3> matrix_23;
Eigen::Vector3d v_3d;
Eigen::Matrix3d matrix_33;
Eigen::MatrixXd matrix_x;
```

- `Eigen::Matrix<Scalar, Rows, Cols>` 是 Eigen 矩阵的基本模板。
- `Matrix<float, 2, 3>` 的行数和列数在编译期确定，属于固定尺寸矩阵。
- `MatrixXd` 等价于元素为 `double`、行列数都为 `Eigen::Dynamic` 的矩阵。
- `Vector3d` 是 `Matrix<double, 3, 1>` 的别名，`Matrix3d` 是 `Matrix<double, 3, 3>` 的别名。
- 固定尺寸矩阵通常有更好的编译期优化；动态矩阵适合尺寸运行时才能确定的场景。

#### 这里涉及的 C++ 语法

源码中的声明可以拆开理解：

```cpp
Eigen::Matrix<float, 2, 3> matrix_23;
```

- `Eigen` 是命名空间，`::` 是作用域解析运算符，表示从 `Eigen` 命名空间中使用 `Matrix`。
- `Matrix<...>` 是模板类，尖括号中的 `float`、`2`、`3` 是模板参数，分别表示元素类型、行数和列数。
- `matrix_23` 是变量名，末尾的 `;` 表示一条声明语句结束。
- 模板参数在编译期参与类型检查，所以 `Matrix<float, 2, 3>` 和 `Matrix<double, 2, 3>` 是两种不同的类型。

源码中还使用了类型别名：

```cpp
Eigen::Vector3d v_3d;
Eigen::Matrix3d matrix_33;
```

`Vector3d` 和 `Matrix3d` 并不是新的矩阵机制，而是 Eigen 预先定义好的别名。可以把它们理解为更短、更易读的类型名称。

### 3. 初始化、访问和类型转换

Eigen 支持逗号初始化：

```cpp
matrix_23 << 1, 2, 3,
              4, 5, 6;
```

矩阵使用 `matrix_23(i, j)` 访问元素，行列下标从 `0` 开始；向量可以使用 `v_3d[i]` 或 `v_3d.x()`、`v_3d.y()`、`v_3d.z()` 访问分量。

这几种括号的含义不同：

| 写法 | 语法含义 | 当前示例 |
| --- | --- | --- |
| `Eigen::Matrix3d::Zero()` | 调用类型的静态成员函数 | 创建零矩阵 |
| `matrix_23(i, j)` | 调用对象的 `operator()` | 访问矩阵第 `i` 行、第 `j` 列 |
| `v_3d[i]` | 调用对象的 `operator[]` | 访问向量第 `i` 个元素 |
| `matrix_23.cast<double>()` | 调用成员函数并指定模板参数 | 转换矩阵元素类型 |
| `matrix_23.transpose()` | 调用对象的成员函数 | 获取转置表达式 |

`.` 表示从对象访问成员，`::` 表示从命名空间或类型作用域访问成员。比如 `matrix_23.transpose()` 是对象调用成员函数，而 `Eigen::Matrix3d::Zero()` 是类型调用静态成员函数。

Eigen 对元素类型和矩阵维度检查严格。例如，`matrix_23` 是 `float`，`v_3d` 是 `double`，不能直接混合相乘，需要显式转换：

```cpp
Eigen::Matrix<double, 2, 1> result = matrix_23.cast<double>() * v_3d;
```

维度也必须满足矩阵乘法规则：左矩阵的列数必须等于右矩阵的行数。源码中保留了错误示例的注释，取消注释后可以观察 Eigen 的编译期诊断。

### 4. 常用矩阵运算与线性方程求解

示例还演示了 `transpose()`、`sum()`、`trace()`、`inverse()`、`determinant()`、`adjoint()`，以及使用 `SelfAdjointEigenSolver` 求实对称矩阵的特征值和特征向量。

线性方程组的目标是求解 $Ax=b$。源码使用 50×50 随机矩阵，比较直接求逆和 QR 分解：

```cpp
x = matrix_NN.inverse() * v_Nd;
x = matrix_NN.colPivHouseholderQr().solve(v_Nd);
```

直接求逆写法直观，但一般不建议为了求解方程而显式计算逆矩阵；分解求解通常更高效，也更有数值稳定性。示例中的计时只用于直观比较，随机矩阵、优化级别和机器负载都会影响具体结果。

源码中的计时表达式也包含几个常见语法点：

```cpp
clock_t time_stt = clock();
1000 * (clock() - time_stt) / (double)CLOCKS_PER_SEC;
```

`clock_t` 是 `<ctime>` 提供的时间类型，`clock()` 返回当前进程使用的 CPU 时间。`(double)` 是 C 风格强制类型转换，用于避免整数除法；在现代 C++ 中也可以写成 `static_cast<double>(CLOCKS_PER_SEC)`，可读性和类型检查更好。

## 五、示例二：Eigen 几何模块 `useGeometry`

### 1. 构建与运行：几何示例

当前 `use_geometry/CMakeLists.txt` 只配置 Eigen 头文件并生成 `eigenGeometry`：

```bash
cd ~/桌面/SLAM_Learning_for_myself/code/lecture_03/use_geometry
mkdir -p build
cd build
cmake ..
make -j4
./eigenGeometry
```

### 2. 旋转表示

`eigenGeometry.cpp` 以绕 Z 轴旋转 45 度为例，依次演示：

```cpp
Eigen::AngleAxisd rotation_vector(M_PI / 4, Eigen::Vector3d(0, 0, 1));
Eigen::Matrix3d rotation_matrix = rotation_vector.toRotationMatrix();
Eigen::Quaterniond q(rotation_vector);
```

- **旋转矩阵 `Matrix3d`**：3×3 矩阵，可直接与三维向量相乘。
- **角轴 `AngleAxisd`**：用旋转角度和单位旋转轴表示旋转。
- **欧拉角**：`eulerAngles(2, 1, 0)` 按 Z、Y、X 顺序提取，返回顺序对应 yaw、pitch、roll，单位是弧度。
- **四元数 `Quaterniond`**：`coeffs()` 输出顺序是 `(x, y, z, w)`，其中 `w` 是实部，不要误读为 `(w, x, y, z)`。

对向量 `v = (1, 0, 0)` 应用 Z 轴 45 度旋转后，结果约为 `(0.707, 0.707, 0)`。角轴、旋转矩阵和四元数表示同一个旋转时，转换结果应保持一致。

#### 旋转向量（角轴）

任意旋转都可以描述成"绕某个单位轴 $n$ 转过 $\theta$ 角"，把转轴和转角合成一个向量：

> 手写推导见[附录 A](#附录-a手写推导整理)：A.3 从 $SE(3)$ 的逆矩阵出发，推导旋转向量与罗德里格斯公式。

$$
\phi = \theta\, n
$$

方向表示转轴，模长表示转角。这样只用 3 个参数就能表示旋转，比 9 个元素的矩阵紧凑，也不需要维护正交约束。

旋转向量与旋转矩阵之间由罗德里格斯公式联系：

$$
R = \cos\theta\, I + (1-\cos\theta)\, n n^\top + \sin\theta\, n^\wedge
$$

其中 $n^\wedge$ 是 $n$ 的反对称矩阵。反方向的公式（矩阵求旋转向量）在第 4 讲的对数映射里给出。

有两点需要注意：

- $\theta$ 与 $\theta + 2\pi$ 对应同一个旋转，所以旋转向量到旋转是多对一的。习惯上把 $\theta$ 限制在 $[0, \pi]$ 内，此时除 $\theta = \pi$ 处转轴正负号有二义性外，映射基本唯一。
- 构造 `AngleAxisd` 时**轴必须是单位向量**。Eigen 不会自动归一化，传入非单位轴会让旋转矩阵产生缩放。

```cpp
Eigen::AngleAxisd aa(M_PI / 4, Eigen::Vector3d(0, 0, 1));
aa.angle();            // 转角，弧度
aa.axis();             // 单位转轴
aa.toRotationMatrix(); // 转成旋转矩阵
```

第 4 讲会看到， $\mathfrak{so}(3)$ 里的向量就是旋转向量，指数映射 $\exp(\phi^\wedge)$ 展开后正好是上面的罗德里格斯公式。所以"旋转向量"和"李代数"在数值上是同一个东西，区别只在于是否把它放在群结构里讨论。

#### 欧拉角

欧拉角把旋转拆成绕三个坐标轴的三次转动，按固定顺序依次作用。常见的约定有：

| 顺序 | 常用叫法 | 三个分量 |
| --- | --- | --- |
| ZYX | yaw-pitch-roll（航空、机器人常用） | 偏航、俯仰、滚转 |
| XYZ | roll-pitch-yaw | 横滚、俯仰、偏航 |
| ZXZ | 经典欧拉角（进动、章动、自转） | φ, θ, ψ |

"顺序"包含两层含义：绕哪三个轴、以及是绕固定轴转还是绕转动后的轴转（外旋与内旋）。同一组角度在不同约定下对应的姿态可能完全不同，跨库交换数据时必须先确认约定。

Eigen 的接口是 `eulerAngles(a0, a1, a2)`，三个参数指定旋转轴的顺序，返回三个弧度值：

```cpp
Eigen::Vector3d rpy = R.eulerAngles(2, 1, 0);  // 依次绕 Z、Y、X
// rpy[0] = yaw, rpy[1] = pitch, rpy[2] = roll
```

**万向锁**是欧拉角固有的问题：当第二个角（例如 pitch）转到 $\pm 90^\circ$ 时，第一次和第三次转动会绕到同一根轴上，两个自由度退化成一个，姿态无法由角度唯一确定。表现到工程上就是插值时姿态突然跳变。这也是优化中不用欧拉角、而用李代数和四元数的原因之一。

还有一点：`eulerAngles` 的返回值不唯一。同一个旋转矩阵通常对应两组解，Eigen 返回其中一组，各分量范围在 $[-\pi, \pi]$。需要连续的角度序列时，要自己做解卷绕（判断相邻两帧的差值是否跨过 $\pm\pi$）。

#### 旋转矩阵为什么是正交矩阵

$SO(3)$ 的定义是

$$
SO(3) = \{ R \in \mathbb{R}^{3\times 3} \mid R^\top R = I,\ \det R = 1 \}
$$

这两个条件不是人为规定的，而是从"旋转不改变长度"推出来的。

设 $R$ 是任意一个保持向量长度的线性变换，即对任意 $v$ 都有 $\lVert Rv \rVert = \lVert v \rVert$。两边平方：

$$
(Rv)^\top (Rv) = v^\top v
\quad \Longrightarrow \quad
v^\top R^\top R\, v = v^\top v
$$

上式对任意 $v$ 成立，因此二次型对应的矩阵必须相等，即 $R^\top R = I$。这同时说明 $R$ 可逆，且

$$
R^{-1} = R^\top
$$

再对 $R^\top R = I$ 两边取行列式：

$$
\det(R^\top R) = (\det R)^2 = \det I = 1
\quad \Longrightarrow \quad
\det R = \pm 1
$$

$\det R = 1$ 的行列式为正，对应"旋转"； $\det R = -1$ 的那一支包含镜像反射，会把左手系变成右手系，因此被排除。于是旋转矩阵的集合恰好是 $SO(3)$。

由 $R^{-1} = R^\top$ 还能得到一个实用结论：**求旋转矩阵的逆只需要转置**，不需要做高斯消元，也没有数值误差。

#### 罗德里格斯公式的推导

旋转向量 $\phi = \theta n$ 对应的反对称矩阵是 $\phi^\wedge = \theta n^\wedge$。按定义，

$$
\exp(\phi^\wedge) = \sum_{k=0}^{\infty} \frac{1}{k!}(\theta n^\wedge)^k
= I + \theta n^\wedge + \frac{\theta^2}{2!}(n^\wedge)^2 + \frac{\theta^3}{3!}(n^\wedge)^3 + \cdots
$$

对单位向量 $n$，反对称矩阵有两条恒等式：

$$
(n^\wedge)^2 = n n^\top - I, \qquad (n^\wedge)^3 = -n^\wedge
$$

第一条可以直接展开验证（ $n^\wedge$ 的每一列都与 $n$ 正交）；第二条来自"连续叉乘三次等于反向一次叉乘"，因为 $\lVert n \rVert = 1$。

把高次项按奇偶分组。偶数次项用第一条不断降阶：

$$
(n^\wedge)^{2k} = (-1)^{k-1}(n^\wedge)^2 \quad (k \ge 1)
$$

奇数次项用第二条：

$$
(n^\wedge)^{2k+1} = (-1)^k n^\wedge
$$

代回级数：

$$
\exp(\theta n^\wedge) = I + \left(\theta - \frac{\theta^3}{3!} + \frac{\theta^5}{5!} - \cdots\right) n^\wedge + \left(\frac{\theta^2}{2!} - \frac{\theta^4}{4!} + \cdots\right)(n^\wedge)^2
$$

两个括号分别是 $\sin\theta$ 与 $1-\cos\theta$ 的泰勒展开，于是

$$
R = \exp(\theta n^\wedge) = I + \sin\theta\, n^\wedge + (1-\cos\theta)(n^\wedge)^2
$$

再把 $(n^\wedge)^2 = n n^\top - I$ 代进去，就得到常见的罗德里格斯公式：

$$
R = \cos\theta\, I + (1-\cos\theta)\, n n^\top + \sin\theta\, n^\wedge
$$

这个推导同时说明了一件事：**指数映射把李代数"卷"成旋转矩阵的过程，本质上是把三个泰勒级数重新组合**，并不神秘。第 4 讲会在此基础上讨论 $\mathfrak{so}(3)$ 与 $SO(3)$ 的对应关系。

#### 从旋转矩阵反解旋转向量

对上式两边取迹。用到 $\mathrm{tr}(I) = 3$、 $\mathrm{tr}(n n^\top) = \lVert n \rVert^2 = 1$、 $\mathrm{tr}(n^\wedge) = 0$：

$$
\mathrm{tr}(R) = 3\cos\theta + (1-\cos\theta)\cdot 1 + 0 = 1 + 2\cos\theta
$$

于是转角可以直接从矩阵的迹得到：

$$
\theta = \arccos\left(\frac{\mathrm{tr}(R) - 1}{2}\right)
$$

转轴则由反对称部分给出。因为 $R - R^\top = 2\sin\theta  n^\wedge$，所以

$$
n = \frac{(R - R^\top)^\vee}{2\sin\theta}
$$

$\theta = 0$ 时 $R - R^\top$ 为零矩阵，转轴无定义（没有旋转）； $\theta = \pi$ 时 $\sin\theta = 0$，也不能直接除，需要从 $R + I$ 的列向量里取非零的那一列。实际实现（包括 Sophus 的 `log()`）都对这两种情况做了特殊处理。

#### 四元数的定义与运算

四元数把复数从两个分量扩展到四个：

> 手写推导见[附录 A](#附录-a手写推导整理)：A.4 给出四元数乘法、共轭、逆以及与旋转矩阵互转的完整过程。

$$
q = q_0 + q_1 i + q_2 j + q_3 k, \qquad i^2 = j^2 = k^2 = ijk = -1
$$

写成标量加向量的形式更方便： $q = (s, v)$，其中 $s = q_0$ 是实部， $v = (q_1, q_2, q_3)$ 是虚部。

两个四元数的乘积按分配律展开，并利用 $i,j,k$ 的关系，得到

$$
q_a q_b = \big(s_a s_b - v_a \cdot v_b,\ s_a v_b + s_b v_a + v_a \times v_b\big)
$$

注意虚部最后一项是叉积，这说明**四元数乘法不满足交换律**，交换两个因子会改变叉积的符号。

四元数的共轭是把虚部取反： $q^* = (s, -v)$。对单位四元数有 $q q^* = 1$，所以 $q^{-1} = q^*$。

用单位四元数旋转一个向量 $u$，做法是把 $u$ 看成纯虚四元数 $(0, u)$，做"三明治"乘法：

$$
(0, u') = q\,(0, u)\,q^{-1}
$$

展开后得到一个不含四元数乘法的等价形式，这个形式在代码里更常用：

$$
u' = u + 2s\,(v \times u) + 2\,v \times (v \times u)
$$

它说明四元数旋转仍然是"线性组合 + 叉积"，和旋转矩阵作用于向量是同一件事，只是参数化方式不同。

#### 四元数与旋转矩阵的互转

把上面的展开写成矩阵形式，就得到单位四元数 $q = (w, x, y, z)$ 对应的旋转矩阵：

$$
R = \begin{bmatrix}
1 - 2y^2 - 2z^2 & 2xy - 2wz & 2xz + 2wy \\
2xy + 2wz & 1 - 2x^2 - 2z^2 & 2yz - 2wx \\
2xz - 2wy & 2yz + 2wx & 1 - 2x^2 - 2y^2
\end{bmatrix}
$$

反方向（矩阵求四元数）可以用迹来算。记 $m = \mathrm{tr}(R)$，当 $m > 0$ 时：

$$
w = \frac{\sqrt{1 + m}}{2}, \qquad
x = \frac{R_{32} - R_{23}}{4w}, \qquad
y = \frac{R_{13} - R_{31}}{4w}, \qquad
z = \frac{R_{21} - R_{12}}{4w}
$$

$m$ 接近 $-1$ 时 $w$ 接近 0 ，上式会出现除以接近零的数，此时要改从最大的对角元素分支计算。Eigen 的 `Quaterniond(R)` 内部就是按这几种情况分支处理的。

四元数到旋转是 **2:1 映射（双覆盖）**： $q$ 与 $-q$ 给出完全相同的旋转矩阵。原因是上式中每个二次项都不变号，而一次项虽然变号，但两组符号整体翻转后结果一致。所以四元数到旋转是 2:1 的映射，比较姿态和做插值时都要考虑这一点。

#### 四种旋转表示之间的转换

Eigen 的几何模块提供了四种常用表示，本讲的示例都涉及到了：

| 表示 | 类型 | 自由度 | 特点 |
| --- | --- | --- | --- |
| 旋转矩阵 | `Eigen::Matrix3d` | 3（9 个元素带 6 个约束） | 变换点最直接，不含奇异，但冗余 |
| 角轴 / 旋转向量 | `Eigen::AngleAxisd` | 3 | 直观，就是"绕某轴转多少度" |
| 欧拉角 | `Eigen::Vector3d`（`eulerAngles`） | 3 | 便于人理解，但存在万向锁 |
| 四元数 | `Eigen::Quaterniond` | 3（4 个分量带单位约束） | 无奇异、适合插值，存储紧凑 |

它们之间的互转都有现成接口：

```cpp
Eigen::Matrix3d R = rotation_vector.toRotationMatrix();   // 角轴 → 矩阵
Eigen::Quaterniond q(R);                                  // 矩阵 → 四元数
Eigen::AngleAxisd aa(q);                                  // 四元数 → 角轴
Eigen::Vector3d euler = R.eulerAngles(2, 1, 0);           // 矩阵 → 欧拉角（Z-Y-X）
```

需要注意两点：`eulerAngles` 的返回顺序由参数决定，且同一个旋转对应的欧拉角不唯一；四元数 `coeffs()` 的顺序是 `(x, y, z, w)`，而构造函数是 `(w, x, y, z)`。

#### 几何示例中的 C++ 语法

```cpp
Eigen::AngleAxisd rotation_vector(
  M_PI / 4, Eigen::Vector3d(0, 0, 1));
```

这里是在声明对象的同时调用构造函数：类型是 `Eigen::AngleAxisd`，对象名是 `rotation_vector`，圆括号中的内容是传给构造函数的参数。`Eigen::Vector3d(0, 0, 1)` 又是在当前位置临时创建一个三维向量对象。

源码中的 `rotation_vector * v` 能够成立，是因为 `AngleAxisd` 重载了乘法运算符；这不是普通指针乘法，而是 Eigen 为“旋转对象乘向量”提供的数学语义。类似地，`rotation_matrix * v` 调用了矩阵类型的乘法运算符。

`rotation_vector.matrix()` 和 `rotation_vector.toRotationMatrix()` 都是成员函数调用，区别在于前者用于取得可用于输出的矩阵表达式，后者明确返回一个 `Matrix3d` 旋转矩阵。

### 3. 欧氏变换与坐标变换

源码使用 `Eigen::Isometry3d` 表示三维刚体变换：

```cpp
Eigen::Isometry3d T = Eigen::Isometry3d::Identity();
T.rotate(rotation_vector);
T.pretranslate(Eigen::Vector3d(1, 3, 4));
Eigen::Vector3d v_transformed = T * v;
```

齐次变换矩阵可以写成：

```text
T = [ R  t ]
    [ 0  1 ]
```

对应点的齐次坐标写法为：

```text
[ v' ] = [ R  t ] [ v ]
[  1 ]   [ 0  1 ] [ 1 ]
```

等价地，三维空间中的欧氏形式可以写为：

```text
v' = Rv + t
```

这里 `T.matrix()` 返回 4×4 矩阵，`T.rotation()` 和 `T.translation()` 分别访问内部旋转和平移部分。阅读 `rotate`、`pretranslate` 等接口时需确认乘法方向和坐标系约定：变换是“世界到相机”还是“相机到世界”。

`T` 是一个对象，`T.rotate(...)`、`T.matrix()` 使用点运算符访问对象成员；`Eigen::Isometry3d::Identity()` 则使用 `::` 调用类型的静态成员函数。下面几种形式可以对照学习：

```cpp
T.rotate(rotation_vector);                         // 对象调用成员函数
T.translation() = Eigen::Vector3d(1, 3, 4);       // 修改成员函数返回的可写对象
Eigen::Isometry3d::Identity();                    // 类型调用静态成员函数
```

需要注意，`T.translation()` 返回的是位姿内部平移向量的引用，因而可以作为赋值号左侧；而 `T.matrix()` 通常用于读取或输出整个齐次矩阵。是否能够修改返回值，取决于函数返回的是可写引用、常量引用还是临时表达式。

---

#### 齐次坐标下的四类变换

把三维点写成齐次坐标 $(x, y, z, 1)^\top$ 后，刚体变换可以统一写成 $4\times4$ 矩阵乘向量的形式。按约束从强到弱，常见的四类变换是：

| 变换 | 矩阵形式 | 自由度 | 保持不变的性质 | SLAM 中的用途 |
| --- | --- | --- | --- | --- |
| 欧氏变换 SE(3) | `[R t; 0 1]` ， R ∈ SO(3) | 6 | 长度、角度、体积 | 相机位姿、位姿图 |
| 相似变换 Sim(3) | `[sR t; 0 1]` ， s > 0 | 7 | 角度、长度之比 | 单目 SLAM 尺度对齐、回环 |
| 仿射变换 | `[A t; 0 1]` ， A 可逆 | 12 | 平行性、共线性 | 一般不做位姿表示 |
| 射影变换 | `[A t; a^T 1]` | 15 | 共线性 | 多视图几何里的单应矩阵 |

四类变换层层包含：欧氏 ⊂ 相似 ⊂ 仿射 ⊂ 射影。约束越强，自由度越少，能描述的运动也越具体。

与 $SE(3)$ 对应的齐次矩阵写成：

$$
T = \begin{bmatrix} R & t \\ 0^\top & 1 \end{bmatrix}
$$

对它求逆可以直接写出闭式解，不需要矩阵求逆：

$$
T^{-1} = \begin{bmatrix} R^\top & -R^\top t \\ 0^\top & 1 \end{bmatrix}
$$

验证一下：把两者相乘，左上角是 $R R^\top = I$，右上角是 $R(-R^\top t) + t = 0$，右下角是 1，结果确实是单位矩阵。这个公式在变换链求逆时很常用，也解释了为什么 $SE(3)$ 的逆运算比一般 $4\times4$ 矩阵快得多。

单目 SLAM 里之所以会出现 $Sim(3)$，是因为单目只能恢复"相差一个尺度"的结构，本质上是相似变换而不是欧氏变换——这一点在第 7 讲之后会反复用到。

## 六、Pangolin 可视化实践：`visualizeGeometry`

### 1. 当前程序做了什么

`visualizeGeometry.cpp` 同时使用 Eigen 和 Pangolin。程序通过下面的调用创建一个名为 `visualize geometry`、大小为 1000×600 的 GUI 窗口：

```cpp
pangolin::CreateWindowAndBind("visualize geometry", 1000, 600);
```

随后启用深度测试，配置 `OpenGlRenderState` 和 `Handler3D`，在循环中完成以下工作：

1. 清空颜色缓冲区和深度缓冲区。
2. 获取 Pangolin 当前相机的 ModelView 矩阵。
3. 将 OpenGL 的 4×4 矩阵手动拷贝到 Eigen 矩阵。
4. 从矩阵中提取旋转矩阵、平移向量、欧拉角（rpy）和四元数。
5. 绘制彩色立方体以及红、绿、蓝三条坐标轴。
6. 调用 `pangolin::FinishFrame()` 完成一帧渲染。

GUI 窗口分为左右两栏：

- **左侧 UI 面板**：实时显示当前位姿，包括旋转矩阵 `R`、平移向量 `t`、欧拉角 `rpy` 和四元数 `q`；鼠标拖动改变视角时，数值同步更新。
- **右侧视口**：渲染彩色立方体和 RGB 坐标轴，分别对应 X、Y、Z 轴；可以使用鼠标拖动旋转视角，使用滚轮缩放。

运行效果如下（当前 Ubuntu 24.04 环境下的实拍，左侧实时显示 `R`/`t`/`rpy`/`q`，右侧是彩色立方体与 RGB 坐标轴）：

![Pangolin GUI 运行效果](GUI.png)

本机原生 Ubuntu 下可直接弹出 Pangolin GUI（`./build/visualizeGeometry` 实测正常）。如果显示环境不可用（例如在 `sudo`、纯 TTY 或远程会话里运行），先确认 `echo $DISPLAY` 是否为空，再退回到无头模式验证位姿计算逻辑。

源码中定义了 `RotationMatrix`、`TranslationVector` 和 `QuaternionDraw` 三个包装结构体，并重载流输出运算符，使 Eigen 位姿数据能够按照 Pangolin UI 变量所需的格式显示。

#### Pangolin 示例中的 C++ 语法

源码中的结构体定义如下：

```cpp
struct TranslationVector
{
    Vector3d trans = Vector3d(0, 0, 0);
};
```

`struct` 默认成员访问权限为 `public`，因此 Pangolin 可以直接访问成员 `trans`。`trans` 后面的表达式是类内成员初始化；创建 `TranslationVector` 对象时，`trans` 自动初始化为零向量。

输出运算符重载如下：

```cpp
ostream& operator<<(ostream& out, const TranslationVector& t)
{
    out << "=[" << t.trans(0) << ',' << t.trans(1) << ',' << t.trans(2) << "]";
    return out;
}
```

- `operator<<` 是流输出运算符重载函数，用于自定义打印格式。
- 返回 `ostream&`，支持连续输出。
- `const TranslationVector& t` 使用常量引用，避免对象拷贝，同时保证函数不修改输入对象。
- `t.trans(0)` 调用 Eigen 向量重载的 `operator()`，读取向量第 0 个分量。

输入运算符没有实际的读取逻辑，但 Pangolin 的自定义 UI 变量要求成对提供输入、输出运算符，因此源码保留空的 `operator>>`。`pangolin::Var<RotationMatrix>` 为模板类对象，尖括号指定 UI 变量存储的数据类型。`CreateDisplay().SetBounds(...).SetHandler(...)` 为链式调用，依次配置视口范围和鼠标交互处理器。

### 2. 编译报错：TIFF 未定义引用

#### 错误现象

编译链接阶段曾出现大量 `undefined reference to TIFF...`：

```text
/usr/local/lib/libpango_image.so: undefined reference to `TIFFSetWarningHandler'
/usr/local/lib/libpango_image.so: undefined reference to `TIFFClose'
...
collect2: error: ld returned 1 exit status
```

> 这条报错记录的是早期把 Pangolin 装在 `/usr/local` 时的输出。现在 Pangolin 安装在 `environment/lib/`，路径会变成 `environment/lib/libpango_image.so`，链接修复方法相同。

#### 根本原因

- Pangolin 的图像模块 `libpango_image.so` 内部依赖 libtiff，但库本身没有正确传递该依赖。
- GNU 链接器默认开启 `--as-needed`；主程序没有直接调用 TIFF 接口时，链接器可能丢弃 libtiff，造成符号缺失。
- 单纯调整库链接顺序不一定有效，需要临时关闭该选项并显式引入 TIFF 库。

#### 解决方案：强制保留 TIFF 链接依赖

修改 `CMakeLists.txt`，使用 `-Wl,--no-as-needed` 临时保留 TIFF 依赖，之后恢复链接器默认行为：

```cmake
target_link_libraries(visualizeGeometry
    -Wl,--no-as-needed
    tiff
    -Wl,--as-needed
    ${Pangolin_LIBRARIES}
)
```

`-Wl,` 表示把参数传递给链接器；两个选项成对设置，将 `--no-as-needed` 的影响限制在 TIFF 库附近。

也可以直接使用命令行编译：

```bash
g++ -std=c++17 visualizeGeometry.cpp -o visualizeGeometry \
  $(pkg-config --cflags eigen3 pangolin) \
  -Wl,--no-as-needed -ltiff -Wl,--as-needed \
  $(pkg-config --libs pangolin)
```

重新构建并运行：

```bash
cd ~/桌面/SLAM_Learning_for_myself/code/lecture_03/visualize_geometry
rm -rf build && mkdir build && cd build
cmake ..
cmake --build . --parallel 4
./visualizeGeometry
```

### 3. 图形环境检查

原生 Ubuntu 桌面下不需要任何额外配置，直接运行即可：

```bash
cd ~/桌面/SLAM_Learning_for_myself/code/lecture_03/visualize_geometry
./build/visualizeGeometry
```

正常情况下会弹出 Pangolin 3D 交互窗口：左侧面板显示 `R`、`t`、`rpy` 和 `q`，右侧视口显示彩色立方体和 RGB 坐标轴，鼠标拖动旋转、滚轮缩放。

如果出现下面的错误：

```text
terminate called after throwing an instance of 'std::runtime_error'
  what():  Pangolin X11: Failed to open X display
Aborted
```

说明进程没拿到可用的 X 显示，按顺序检查：

```bash
echo "DISPLAY=$DISPLAY"     # 应为 :0 / :1 之类，空值说明不在图形会话里
ls /tmp/.X11-unix/          # 应能看到 X0 / X1
xeyes                       # 装 x11-apps 后测试，能弹窗说明 X11 连接正常
```

最常见的原因是：在 `sudo -i`、纯 TTY 或 ssh 会话里运行，这些环境没有继承 `DISPLAY`；用 `sudo` 启动 GUI 程序同样会丢失显示变量。`xeyes` 能弹出只能说明 X11 通了，并不代表 Pangolin 的 OpenGL 上下文一定初始化成功。

### 4. Pangolin 无头模式（备选）

当 GUI 图形环境暂时不可用时，可以使用 Pangolin 无头模式验证 Eigen 矩阵变换和位姿提取逻辑。不同 Pangolin 版本的 headless 参数接口可能不同，下面的写法适用于支持 `pangolin::Params` 的版本：

```cpp
pangolin::Params params;
params.Set("pangolin.window", "headless");
pangolin::CreateWindowAndBind("visualize geometry", 1000, 600, params);
```

其余 OpenGL 渲染、矩阵提取和绘制代码可以保持不变。由于无头模式没有窗口退出事件，`pangolin::ShouldQuit()` 可能一直返回 `false`，应增加帧计数让程序自动结束：

```cpp
int frame_count = 0;
while (!pangolin::ShouldQuit())
{
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    // 相机激活、矩阵提取和绘制逻辑保持不变
    pangolin::FinishFrame();
    ++frame_count;
    if (frame_count >= 1)
        break;
}
```

也可以调用 `pangolin::SaveFramebufferToFile("result.png")` 保存渲染帧，实际效果取决于 Pangolin 的构建选项。无头模式只作为 GUI 异常时的备选方案，本实验的标准运行结果仍是原生桌面下的 Pangolin 交互窗口。

---

## 七、三个工程的 CMake 配置

三个示例各自有 `CMakeLists.txt`，分别配置、分别构建，不共享 `build/`。

| 工程 | 目标 | 依赖 | 关键配置 |
| --- | --- | --- | --- |
| `use_eigen` | `eigenMatrix` | Eigen | `slam_find_local(Eigen3)` + `Eigen3::Eigen` |
| `use_geometry` | `eigenGeometry` | Eigen | 同上 |
| `visualize_geometry` | `visualizeGeometry` | Eigen、Pangolin、tiff | 额外 `slam_find_local(Pangolin)` |

### 1. `use_eigen`

```cmake
slam_find_local(Eigen3)
add_executable(eigenMatrix eigenMatrix.cpp)
target_link_libraries(eigenMatrix PRIVATE Eigen3::Eigen)
```

### 2. `use_geometry`

```cmake
slam_find_local(Eigen3)
add_executable(eigenGeometry eigenGeometry.cpp)
target_link_libraries(eigenGeometry PRIVATE Eigen3::Eigen)
```

### 3. `visualize_geometry`

```cmake
slam_find_local(Eigen3)
slam_find_local(Pangolin)

add_executable(visualizeGeometry visualizeGeometry.cpp)
target_link_libraries(visualizeGeometry PRIVATE
    Eigen3::Eigen
    ${Pangolin_LIBRARIES}
    tiff)
```

Pangolin 0.9.6 在本机不生成 `pangolin.pc`，`pkg-config --modversion pangolin` 失败是正常的。判断是否装好应看：

```bash
ls "$SLAM_ENV_ROOT/lib/cmake/Pangolin/PangolinConfig.cmake"
```

配置阶段会打印 `Eigen3_DIR` / `Pangolin_DIR`，可以用 `envcheck` 再确认：

```bash
cmake --build build --target envcheck
```

具体构建和运行命令见第九节。

## 八、常见错误速查表

| 错误现象 | 阶段 | 根因 | 解决方案 |
| --- | --- | --- | --- |
| `Unable to locate package libeigen` | apt安装 | 包名错误 | 使用`libeigen3-dev` |
| `fatal error: Eigen/Dense: No such file` | 编译期 | 未配置 Eigen 头文件路径 | `find_package(Eigen3 REQUIRED)` 并链接 `Eigen3::Eigen` |
| `undefined reference to TIFFxxx` | 链接期 | tiff库被`--as-needed`丢弃 | 链接时加入`-Wl,--no-as-needed -ltiff -Wl,--as-needed` |
| `Failed to open X display` | 运行期 | 进程没有可用的 X 显示（sudo / TTY / ssh） | 确认 `echo $DISPLAY` 有值，在图形会话的终端里运行；否则用无头模式 |
| `DISPLAY`环境变量冲突 | 运行期 | 手动设置错误DISPLAY | 删除`~/.bashrc`中的DISPLAY设置 |

---

## 九、构建与运行

### 1. 环境

```bash
cd ~/桌面/SLAM_Learning_for_myself

bash environment/install-apt-deps.sh base
bash environment/bootstrap.sh
source environment/setup.bash
```

### 2. 三个工程分别构建

```bash
# use_eigen
cd code/lecture_03/use_eigen
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
./build/eigenMatrix

# use_geometry
cd ../use_geometry
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
./build/eigenGeometry

# visualize_geometry（需要图形会话）
cd ../visualize_geometry
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
./build/visualizeGeometry
```

### 3. CMake 过程

- `use_eigen` / `use_geometry`：
  `slam_find_local(Eigen3)` 只从 `environment/` 查找 Eigen，目标链接 `Eigen3::Eigen`。
- `visualize_geometry`：
  `slam_find_local(Eigen3)` + `slam_find_local(Pangolin)`，并额外链接 `tiff` 和 Pangolin 库。
- 每个目录的 `cmake -S . -B build` 都会在配置阶段打印实际命中的 `Eigen3_DIR` / `Pangolin_DIR`。
- 构建完后可以检查：

```bash
cmake --build build --target envcheck
```

### 4. 产物

| 工程 | 可执行文件 | 依赖 |
| --- | --- | --- |
| `use_eigen` | `build/eigenMatrix` | Eigen |
| `use_geometry` | `build/eigenGeometry` | Eigen |
| `visualize_geometry` | `build/visualizeGeometry` | Eigen、Pangolin、tiff |

### 5. GUI 异常处理

如果 `visualizeGeometry` 报 `Failed to open X display`：

```bash
echo "$DISPLAY"       # 应为 :0 / :1 之类
sudo apt install x11-apps
xeyes                 # 能弹窗说明 X11 正常
```

在 `sudo`、纯 TTY 或 ssh 里运行时不会继承显示变量；需要图形会话。

## 十、学习与调试建议

- 养成在每个工程的 `build` 目录中进行外部构建的习惯，不要在源码目录执行 `cmake .`。
- `useEigen` 和 `useGeometry` 不需要链接 Eigen；看到 Eigen 相关链接错误时，先检查是否把问题误判成库链接问题。
- `useEigen` 中的 `inverse()` 适合演示，不应作为求解大规模线性方程的默认实现；实际工程通常优先使用 QR、Cholesky、LU 或更合适的分解方法。
- `useGeometry` 和 `visualizeGeometry` 都涉及坐标系约定，阅读代码时要明确旋转和平移分别描述哪个坐标系到哪个坐标系。
- `visualizeGeometry` 中从 OpenGL 矩阵提取旋转和平移时涉及矩阵存储布局、转置和相机外参约定，不能只凭变量名判断含义。
- 本机内存 15 GiB、24 线程，建议用 `cmake --build . --parallel 8`；并行数不必按线程数开满，留出内存余量更稳。
- 调试时可以把 `CMAKE_BUILD_TYPE` 改为 `Debug`，并结合 gdb 或 VS Code 的 C/C++ 扩展设置断点。
- 如果只想确认代码能否编译，可以先构建 `useEigen` 和 `useGeometry`；如果要验证窗口显示，再检查 `DISPLAY` 与 Pangolin 运行时环境。

---

## 附录 A：手写推导整理

这一组手写页按第 3 讲的顺序整理，覆盖向量运算、旋转矩阵、齐次坐标、罗德里格斯公式和四元数。图片保留了原始推导与颜色批注，正文中的公式可以在这些页上找到完整的展开过程。

### A.1 向量、内积、外积与旋转矩阵

手写页从“点、向量和坐标系”开始，先说明向量在不同基下的坐标写法，再给出内积与外积的坐标公式。外积部分把 $a \times b$ 写成行列式，并进一步写成矩阵 $a^\wedge b$，为后面的反对称矩阵和旋转矩阵做铺垫。

![向量、内积、外积与坐标表示](images/handwritten/lec3-01-vector-coordinates.jpg)

图 A-1　向量加法、内积、外积与坐标表示

![外积的矩阵形式与旋转矩阵的正交性](images/handwritten/lec3-02-cross-product-rotation-matrix.jpg)

图 A-2　外积的反对称矩阵形式，以及由两组基的内积得到 RᵀR = I

这一页的后半部分从“旋转不改变长度”推出 $R^\top R=I$，再把 $R$ 写成两组单位正交基的内积矩阵。它与正文“旋转矩阵为什么是正交矩阵”一节对应。

### A.2 SO(n)、齐次坐标与 SE(3)

$SO(n)$ 的定义、坐标变换的复合，以及用齐次坐标把旋转和平移写进同一个矩阵，都在这一页上完成。 $T$ 的写法是

$$
T = \begin{bmatrix} R & t \\ 0^\top & 1 \end{bmatrix},
$$

它把“先旋转再平移”的复合写成一次矩阵乘法。

![SO(n)、齐次坐标与变换矩阵](images/handwritten/lec3-03-so-n-homogeneous.jpg)

图 A-3　SO(n) 的定义、坐标变换的复合与齐次坐标

### A.3 旋转向量、罗德里格斯公式与欧拉角

这一部分从 $SE(3)$ 的逆矩阵开始，随后转入旋转向量 $\phi=\theta n$。手写页把 $b=Ra$ 拆成平行于转轴和垂直于转轴的两个分量，逐步得到

$$
b = \cos\theta\,a + \sin\theta\,(n\times a) + (1-\cos\theta)\,n(n\cdot a),
$$

再写成矩阵形式，就是正文里的罗德里格斯公式。下一页继续用迹的关系

$$
\mathop{\mathrm{tr}}\nolimits(R) = 1 + 2\cos\theta
$$

反解转角，并讨论转轴、欧拉角和万向锁。

![SE(3) 与旋转向量](images/handwritten/lec3-04-se3-rotation-vector.jpg)

图 A-4　SE(3) 的逆矩阵与旋转向量的几何推导

![罗德里格斯公式、欧拉角与万向锁](images/handwritten/lec3-05-rodrigues-euler.jpg)

图 A-5　罗德里格斯公式、由迹反解转角、ZYX 欧拉角与万向锁

### A.4 四元数

四元数部分共三页：第一页给出定义、虚数单位的乘法表、加法与乘法；第二页整理乘积的标量/向量形式、模长、共轭、逆和数乘，并说明用 $q (0,u) q^{-1}$ 旋转向量；第三页把四元数乘法写成矩阵形式，推出四元数到旋转矩阵的转换，并用迹反解转角。

![四元数的定义与基本运算](images/handwritten/lec3-06-quaternion-definition.jpg)

图 A-6　四元数的定义、虚数单位关系、加法与乘法

![四元数的运算与向量旋转](images/handwritten/lec3-07-quaternion-operations.jpg)

图 A-7　四元数的模长、共轭、逆、数乘与向量旋转

![四元数与旋转矩阵的互转](images/handwritten/lec3-08-quaternion-matrix.jpg)

图 A-8　四元数的矩阵表示、与旋转矩阵的互转及双覆盖

> 手写页中的推导与正文的符号基本一致；个别页面上有涂改和颜色标记，保留了当时的推导过程。图片已裁去桌面背景，仅做白平衡、对比度和尺寸调整，未改动内容。

---

## 十一、总结与补充

- **Eigen**：header-only 库，链接 `Eigen3::Eigen` 不会引入额外的运行时库。
- **CMake**：现代写法推荐`find_package`+`target_*`，提高可移植性。
- **Pangolin TIFF错误**：根源是`--as-needed`，通过`-Wl,--no-as-needed`显式保留tiff解决。
- **Pangolin GUI**：原生 X11 下直接运行；显示不可用时先查 `DISPLAY`，无头模式作为备选方案。
- **其他建议**：
  - 养成在`build`目录中构建的习惯，保持源码目录整洁。
  - 使用`-j4`加速编译（多核并行）。
  - 调试时可将`CMAKE_BUILD_TYPE`设为`Debug`，配合gdb使用。

本实践涵盖了SLAM开发中最重要的基础工具链：CMake、Eigen、Pangolin，为后续学习十四讲奠定基础。
