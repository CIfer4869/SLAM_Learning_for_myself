# 第 4 讲：Sophus 与 SO(3)/SE(3)

> 当前实际环境：Ubuntu 24.04.4 LTS（本机），g++ 13.3.0、CMake 3.28.3；工程位于 `~/桌面/SLAM_Learning_for_myself/code/lecture_04`，随工程附带 Sophus 1.24.6 源码。
> 本讲对应高翔《视觉 SLAM 十四讲》第四讲“李群与李代数”，覆盖群与李群的基本概念、 so(3) 与 se(3) 的矩阵表示、指数映射与对数映射、`hat`/`vee` 算符、BCH 公式与扰动模型，以及用 Sophus 编写 `useSophus` 示例、编译和排错。
> 重点记录：旋转矩阵为什么不能直接相加；罗德里格斯公式与 se(3) 指数映射中的雅可比 J；左扰动模型 exp(δξ^)·T 的数学含义；Sophus 中 se(3) “平移在前、旋转在后”的约定，以及 ρ 与 t 并不相等这个容易误解的点。
> 第八节另有一份数学补充：矩阵指数的幂级数来源、BCH 公式中 (1/2)[A,B] 的来历，以及 SO(3) 扰动模型左乘/右乘两种三行推导的对照。
> 注意：本机已安装 Eigen 3.4.0 与 Sophus 1.24.6（安装步骤见文首「环境配置」）；执行 `cmake -B build && cmake --build build` 后，产物是 `build/useSophus`。

---

## 环境配置

本讲**没有新增 apt 包**：Eigen 已在第 3 讲装好。唯一需要补的是 **Sophus**，它同样不在 apt 源里，用仓库自带源码安装。完整清单见 [environment/requirements.txt](../../environment/requirements.txt)。

### 本讲新增

| 依赖 | 版本 | 说明 |
| --- | --- | --- |
| Sophus | 1.24.6 | 李群/李代数运算，header-only，但需要安装 CMake 配置文件 |

**前置条件**（第 3 讲已满足）：

- Eigen ≥ 3.4.0（Sophus 1.24 的硬性要求）；
- 编译器支持 C++17（`-std=c++17`）。

Sophus 由 `environment/bootstrap.sh` 从 `third_party/Sophus` 构建并安装到 `environment/`。完整环境说明见 [环境说明](../../environment/README.md)。

```bash
cd ~/桌面/SLAM_Learning_for_myself
bash environment/bootstrap.sh base
source environment/setup.bash
```

后续所有 `cmake` 命令都应在已激活的终端执行；新开终端后重新执行 `source environment/setup.bash`。

安装会产生两样东西：

| 内容 | 位置 | 作用 |
| --- | --- | --- |
| 头文件 `sophus/*.hpp` | `environment/include/sophus/` | 供 `#include <sophus/so3.hpp>` |
| `SophusConfig.cmake` | `environment/share/sophus/cmake/` | 供 `find_package(Sophus REQUIRED)` |

### 验证

```bash
source environment/setup.bash
ls "$SLAM_ENV_ROOT/include/sophus/so3.hpp"
ls "$SLAM_ENV_ROOT/share/sophus/cmake/SophusConfig.cmake"
```

### 常见问题

| 现象 | 原因 | 处理 |
| --- | --- | --- |
| `Could NOT find Sophus` | 只拷了头文件、没装 config | 完整执行上面的 `cmake --install` |
| `SO3 is not a member of Sophus` | 用了旧版 API | `so3.h` → `so3.hpp`，`SO3` → `SO3d` |
| `Eigen3 3.4.0 required` | Eigen 太旧 | 升级到 ≥ 3.4.0 |
| 编译报大量模板错误 | 没开 C++17 | `set(CMAKE_CXX_STANDARD 17)` |

### 截至本讲的累计依赖

| 类别 | 内容 |
| --- | --- |
| 工具链 | g++、make、cmake、gdb |
| 数学库 | Eigen 3.4.0 |
| 位姿库 | Sophus 1.24.6 |
| 可视化 | Pangolin 0.9.6、OpenGL / X11 / Wayland |

---

## 一、当前工程结构与学习顺序

### 1. 目录结构

第 4 讲的示例同样不在讲义目录中，而在 `code/lecture_04/use_sophus` 下。与第 3 讲三个独立小工程不同，本讲只有一个示例，并且依赖仓库内 `third_party/Sophus` 的源码（header-only）：

```text
SLAM_Learning_for_myself/
├── code/lecture_04/
│   └── use_sophus/
│       ├── CMakeLists.txt     # find_package(Sophus) 并生成 useSophus 目标
│       └── useSophus.cpp      # 本讲唯一示例，约 70 行
├── third_party/Sophus/        # Sophus 1.24.6 源码（header-only）
│   ├── CMakeLists.txt
│   ├── SOPHUS_VERSION         # 内容为 1.24.6
│   └── sophus/
│       ├── so3.hpp            # 本讲主要使用
│       ├── se3.hpp            # 本讲主要使用
│       ├── common.hpp
│       └── ...
└── lecture_note/lecture_04/README.md
```

这里要区分四个东西：

| 内容 | 作用 | 当前状态 |
| --- | --- | --- |
| `third_party/Sophus/` | Sophus 的全部头文件源码；Eigen 之外的计算都靠它 | 已随仓库附带，无需联网下载 |
| `useSophus.cpp` | 讲解李群、李代数、指数映射、扰动更新的示例代码 | 已存在 |
| `useSophus` | 编译链接后的可执行文件，用来直接观察终端输出 | 由 `build/` 构建生成 |
| `build/` | CMake 外部构建目录 | 首次构建时生成，已在 `.gitignore` 中忽略 |

`useSophus` 这个可执行文件只依赖 C 和 C++ 运行库：

```text
$ ldd build/useSophus
    linux-vdso.so.1
    libstdc++.so.6 => /lib/x86_64-linux-gnu/libstdc++.so.6
    libm.so.6 => /lib/x86_64-linux-gnu/libm.so.6
    libgcc_s.so.1
    libc.so.6
```

没有 `libsophus.so`。这正是因为 Sophus 是 **header-only** 库：头文件在编译阶段被直接展开进可执行文件，运行阶段不需要额外的动态库。这也解释了为什么本机没装 Sophus，编译出的 `build/useSophus` 仍然能跑。

> **文件名大小写**：工程里的文件名是 `CMakeLists.txt`（`CMake` 的 `M` 大写、`Lists` 的 `L` 大写）。网上不少笔记写成 `CmakeLists.txt` 或 `CMakeList.txt`，CMake 只认 `CMakeLists.txt` 这一个拼写，写成别的会在配置阶段直接报 `does not appear to contain CMakeLists.txt`。

### 2. 建议的学习顺序

| 顺序 | 内容 | 目的 |
| --- | --- | --- |
| 1 | 直接运行 `./build/useSophus`，对照本文第六节 | 先看到“数”长什么样，再回去看公式 |
| 2 | 读第二、三、四节 | 建立群、李代数、指数映射的概念框架 |
| 3 | 读第六节逐段解读 | 把数学符号和代码变量一一对应 |
| 4 | 完成第五节依赖安装，自己重新编译 | 验证环境，避免只会读不会跑 |
| 5 | 读第八节扰动模型 | 为第 7 讲视觉里程计、第 9 讲 BA 做准备 |

### 3. 当前实际环境

> 依赖的安装顺序与命令见文首「环境配置」，这里只记录版本快照。

| 项目 | 当前值 | 说明 |
| --- | --- | --- |
| 系统 | Ubuntu 24.04.4 LTS | 原生 Linux |
| 内核 | `7.0.0-43-generic` | 原生内核 |
| 编译器 | g++ 13.3.0 | 支持 C++17，满足 Sophus 要求 |
| CMake | 3.28.3 | Sophus 1.24.6 要求 CMake ≥ 3.24 |
| Eigen | 3.4.0 | 软件源安装，头文件在 `/usr/include/eigen3` |
| Sophus | 1.24.6 | 源码安装到 `environment/`，提供 `sophus/*.hpp` 与 `SophusConfig.cmake` |
| 图形环境 | 本讲不涉及 | 纯终端程序，不需要 Pangolin |

可以用下面的命令重新确认环境：

```bash
# 系统和编译器
cat /etc/os-release | head -3
g++ --version | head -1
cmake --version | head -1

# 检查 Eigen 和 Sophus 是否已安装
ls /usr/include/eigen3 2>/dev/null || echo "Eigen 未安装"
ls "$SLAM_ENV_ROOT/include/sophus" 2>/dev/null || echo "Sophus 未安装"
dpkg -l | grep -E 'libeigen3-dev|libsophus|libfmt-dev'

# 确认工程内 Sophus 版本
cat ~/桌面/SLAM_Learning_for_myself/third_party/Sophus/SOPHUS_VERSION
```

---

## 二、为什么需要李群：旋转矩阵不能直接做加法

### 1. 旋转矩阵的约束

三维旋转矩阵 $R$ 的定义是：

$$
SO(3) = \{ R \in \mathbb{R}^{3\times 3} \mid R^\top R = I,\ \det R = 1 \}
$$

$R$ 有 9 个元素，但 $R^\top R = I$ 给出了 6 个独立约束（对称矩阵的 6 个独立分量），所以只剩下 3 个自由度。这 3 个自由度对应“绕某个轴转某个角”。

问题在于：**矩阵加法会破坏这个约束**。举个最直接的例子：

$$
R + (-R) = 0,\qquad \det(0) = 0 \ne 1
$$

两个旋转矩阵相加之后不再是旋转矩阵。同理，`R + δR` 一般也不在 $SO(3)$ 里。

而在优化问题中，我们几乎总是要写：

$$
x_{k+1} = x_k + \delta x
$$

如果 $x$ 是旋转矩阵，这个式子在数学上就是错的。这是“不能直接对旋转矩阵求导、做增量”的根源。

### 2. 群的定义

**群**（group）是一个集合 $G$ 加上一种二元运算 $\cdot$，满足四条性质：

| 性质 | 含义 |
| --- | --- |
| 封闭性 | ∀ a,b ∈ G，有 a· b ∈ G |
| 结合律 | ∀ a,b,c ∈ G，有 (a· b)· c = a·(b· c) |
| 幺元 | 存在 e ∈ G，使 a· e = e· a = a |
| 逆 | 每个 a 都存在 a^-1，使 a· a^-1 = e |

把 $SO(3)$ 和矩阵乘法代进去逐条检查：

- 封闭性：两个旋转矩阵相乘仍是旋转矩阵， $(R_1R_2)^\top(R_1R_2) = R_2^\top R_1^\top R_1 R_2 = I$。
- 结合律：矩阵乘法天然满足。
- 幺元：单位矩阵 $I$。
- 逆： $R^{-1} = R^\top$，且 $R^\top$ 也是旋转矩阵。

所以 $SO(3)$ 关于**矩阵乘法**构成群。注意运算必须是乘法，换成加法立刻失效。

### 3. 李群：带光滑结构的群

$SO(3)$ 不只是一个群，它的元素还可以**连续、光滑地变化**：从一个旋转缓慢转到另一个旋转，中间每个状态都是合法的旋转矩阵。这种“既是群、又是光滑流形”的对象叫**李群**（Lie group）。

- $SO(3)$ 是嵌在 $\mathbb{R}^9$ 里的 3 维光滑流形；
- $SE(3)$ 是嵌在 $\mathbb{R}^{16}$ 里的 6 维光滑流形。

“流形”可以直观理解为：局部看起来像欧氏空间，但整体不是。 $SO(3)$ 的局部看起来就像 $\mathbb{R}^3$——这个局部坐标系，就是李代数。

### 4. 常见李群一览

| 李群 | 维数 | 元素形式 | 含义 | SLAM 中的用途 |
| --- | --- | --- | --- | --- |
| SO(2) | 1 | 2×2 旋转矩阵 | 平面旋转 | 2D 激光 SLAM 位姿 |
| SO(3) | 3 | 3×3 旋转矩阵 | 三维旋转 | 相机姿态、IMU 姿态 |
| SE(2) | 3 | `[R t; 0 1]` ， R∈ SO(2) | 平面刚体变换 | 2D 位姿图 |
| SE(3) | 6 | `[R t; 0 1]` ， R∈ SO(3) | 三维刚体变换 | 相机位姿、位姿图、BA |
| Sim(3) | 7 | `[sR t; 0 1]` | 相似变换（带尺度） | 单目 SLAM 尺度对齐、回环 |

### 5. 位姿 T 的齐次形式

$SE(3)$ 的元素写成 $4\times4$ 齐次矩阵：

$$
T = \begin{bmatrix} R & t \\ 0^\top & 1 \end{bmatrix},\qquad R\in SO(3),\ t\in\mathbb{R}^3
$$

对三维点 $p$ 作用时：

$$
T p = R p + t
$$

齐次坐标下写成：

$$
\begin{bmatrix} T p \\ 1 \end{bmatrix}
= \begin{bmatrix} R & t \\ 0 & 1 \end{bmatrix}
\begin{bmatrix} p \\ 1 \end{bmatrix}
$$

第 3 讲里用 `Eigen::Isometry3d` 表示的这种变换，本讲要换成 `Sophus::SE3d`。两者的矩阵内容完全一样，区别在于 $SE3d$ 是一个**群对象**，知道自己的乘法、逆、指数映射和对数映射。

---

## 三、李代数：群元素附近的“切空间”

### 1. so(3) 的定义

$SO(3)$ 对应的李代数记作 $\mathfrak{so}(3)$，它是三维向量空间：

> 手写推导见[附录 B](#附录手写推导整理)：B.1–B.2 从 $R^\top R=I$ 出发推导 $\mathfrak{so}(3)$、 $\mathfrak{se}(3)$ 与李括号。

$$
\mathfrak{so}(3) = \{ \phi \in \mathbb{R}^3 \}
$$

也可以等价地写成反对称矩阵的集合：

$$
\mathfrak{so}(3) = \{ \Phi \in \mathbb{R}^{3\times3} \mid \Phi^\top = -\Phi \}
$$

两种写法之间靠 **`hat`** 算符（也叫“帽子”）转换：

$$
\phi^\wedge = \begin{bmatrix}
0 & -\phi_3 & \phi_2 \\
\phi_3 & 0 & -\phi_1 \\
-\phi_2 & \phi_1 & 0
\end{bmatrix} \in \mathbb{R}^{3\times3}
$$

反过来，把反对称矩阵恢复成向量叫 **`vee`** 算符（“鞋子”）：

$$
\Phi^\vee = \phi \in \mathbb{R}^3
$$

反对称矩阵有几个在本讲会反复用到的性质：

| 性质 | 表达式 | 用途 |
| --- | --- | --- |
| 与叉积等价 | a^∧ b = a × b = -b^∧ a | 把叉积写成矩阵乘法 |
| 自乘为零 | a^∧ a = 0 | 简化展开 |
| 平方可展开 | (a^∧)^2 = a a^ᵀ - ‖ a ‖^2 I | 推导罗德里格斯公式 |

### 2. 李括号

李代数上还定义了**李括号**（Lie bracket）：

$$
[\phi_1, \phi_2] = (\phi_1^\wedge \phi_2^\wedge - \phi_2^\wedge \phi_1^\wedge)^\vee
$$

代入反对称矩阵的性质可以化简为：

$$
[\phi_1, \phi_2] = (\phi_1 \times \phi_2)^\vee
$$

也就是说， $\mathfrak{so}(3)$ 的李括号就是三维向量的叉积。李括号衡量的是“两个运算交换次序后的差异”，这正是 BCH 公式里出现的那一项。

### 3. se(3) 的定义

$SE(3)$ 对应的李代数 $\mathfrak{se}(3)$ 是六维向量空间，元素记作 $\xi$：

$$
\xi = \begin{bmatrix} \rho \\ \phi \end{bmatrix} \in \mathbb{R}^6,\qquad \rho \in \mathbb{R}^3,\ \phi \in \mathbb{R}^3
$$

它的 `hat` 算符生成 $4\times4$ 矩阵：

$$
\xi^\wedge = \begin{bmatrix} \phi^\wedge & \rho \\ 0^\top & 0 \end{bmatrix} \in \mathbb{R}^{4\times4}
$$

注意两件事：

1. $\phi$ 放在左上角， $\rho$ 放在右上角，右下角是 $0$ 而不是 $1$；
2. $\rho$ 虽然叫“平移分量”，但它**不是** $T$ 里的 $t$。

### 4. 群与李代数的对应关系

| 李群 | 李代数 | 维数 | 向量参数 | 矩阵形式 |
| --- | --- | --- | --- | --- |
| SO(3) | so(3) | 3 | φ ∈ ℝ^3 | φ^∧ ∈ ℝ^3×3 |
| SE(3) | se(3) | 6 | ξ = (ρ,φ) ∈ ℝ^6 | ξ^∧ ∈ ℝ^4×4 |

直观理解：李群是“弯曲的空间”，李代数是它在单位元处的“切平面”。切平面是平坦的向量空间，可以自由地做加法、求导、求极限——优化算法真正需要的正是这个平坦空间。

---

## 四、指数映射与对数映射

### 1. 从 so(3) 到 SO(3)：指数映射

矩阵指数定义为级数：

$$
\exp(\phi^\wedge) = \sum_{n=0}^{\infty} \frac{1}{n!}(\phi^\wedge)^n
$$

把 $\phi = \theta a$ 代入（ $\theta = \lVert\phi\rVert$ 是旋转角， $a$ 是单位旋转轴），利用 $(a^\wedge)^2 = aa^\top - I$ 逐项化简，得到**罗德里格斯公式**：

$$
\exp(\phi^\wedge) = \cos\theta\, I + (1-\cos\theta)\, a a^\top + \sin\theta\, a^\wedge
$$

等价地写成“含 $\phi$ 本身”的形式：

$$
\exp(\phi^\wedge) = I + \frac{\sin\theta}{\theta}\phi^\wedge + \frac{1-\cos\theta}{\theta^2}(\phi^\wedge)^2
$$

几何意义非常直白： $\exp$ 就是“绕单位轴 $a$ 旋转 $\theta$ 角”。所以李代数向量 $\phi$ 在数值上就是**旋转向量**（第 3 讲的 `AngleAxisd` 里存的那个东西）。

> $\theta = 0$ 时 $\frac{\sin\theta}{\theta}$ 和 $\frac{1-\cos\theta}{\theta^2}$ 是 $0/0$，实际实现会做泰勒展开。Sophus 内部用 `TaylorSeries` 处理这个奇异点，所以 `exp(0)` 能正常返回单位旋转。

### 2. 从 SO(3) 到 so(3)：对数映射

反过来，已知 $R$ 求 $\phi$：

$$
\theta = \arccos\left(\frac{\mathrm{tr}(R)-1}{2}\right)
$$

$$
\phi = \frac{\theta}{2\sin\theta}(R - R^\top)^\vee
$$

这里 $\theta \in [0, \pi]$。当 $\theta = \pi$ 时 $\sin\theta = 0$，也要特殊处理；当 $\theta$ 接近 $0$ 时 $R - R^\top$ 接近零矩阵，同样需要数值稳定的写法。

对数映射的结果是**主值**：同一个旋转对应无穷多个 $\phi$（因为可以加 $2\pi$ 的整数倍），`log()` 只返回落在 $[0,\pi]$ 里的那一个。这一点在后面比较“两个旋转的角度差”时很重要。

### 3. 从 se(3) 到 SE(3)：指数映射

$\mathfrak{se}(3)$ 的指数映射不能简单地“旋转部分取 exp、平移部分照抄”，因为 $\rho$ 和 $\phi$ 是耦合的：

$$
\exp(\xi^\wedge) = \begin{bmatrix}
\exp(\phi^\wedge) & J\rho \\
0^\top & 1
\end{bmatrix}
$$

其中 $J$ 是 $3\times3$ 矩阵（十四讲里记作 $J$，有些教材写成 $V$ 或 $\mathcal{J}$）：

$$
J = \frac{\sin\theta}{\theta} I + \left(1 - \frac{\sin\theta}{\theta}\right) a a^\top + \frac{1-\cos\theta}{\theta} a^\wedge
$$

于是 $t = J\rho$，而不是 $t = \rho$。这就是 $\rho \ne t$ 的来源。

### 4. 从 SE(3) 到 se(3)：对数映射

$$
\phi = \ln(R)^\vee,\qquad \rho = J^{-1} t
$$

即先对旋转部分做 $SO(3)$ 的对数映射，再用 $J^{-1}$ 把平移 $t$ 换算回 $\rho$。

### 5. 一个具体的数值例子：ρ ≠ t

用第六节 `useSophus` 的实际输出来验证。示例取 $R$ 为绕 $Z$ 轴转 $90^\circ$， $t = (1,0,0)^\top$，程序打印出：

```text
se3 =  0.785398 -0.785398         0         0         0    1.5708
```

后三维 $\phi = (0,0,\pi/2)$ 是对的（ $1.5708 \approx \pi/2$），但前三维 $\rho = (0.7854, -0.7854, 0)$ 并不是 $t=(1,0,0)$。手算一下 $J^{-1} t$ 就能对上：

取 $\theta = \pi/2$， $\frac{\sin\theta}{\theta} = \frac{2}{\pi} \approx 0.6366$， $a = (0,0,1)^\top$：

$$
J = 0.6366 I + 0.3634 \begin{bmatrix}0&0&0\\0&0&0\\0&0&1\end{bmatrix} + 0.6366 \begin{bmatrix}0&-1&0\\1&0&0\\0&0&0\end{bmatrix}
= \begin{bmatrix}
0.6366 & -0.6366 & 0\\
0.6366 & 0.6366 & 0\\
0 & 0 & 1
\end{bmatrix}
$$

$J^{-1}$ 左上角的 $2\times2$ 块为 `[0.7854 0.7854; -0.7854 0.7854]`，乘 $(1,0)^\top$ 得 $(0.7854, -0.7854)$，与输出完全一致。

**结论： $\mathfrak{se}(3)$ 的前三维只是“李代数参数”，不能当成位姿里的平移向量来读。** 想拿平移，直接读 $T$ 的最后一列，或者用 `SE3d::translation()`，不要从 `log()` 的结果里取。

### 6. Sophus 中的对应接口

| 数学操作 | Sophus 接口 | 返回类型 |
| --- | --- | --- |
| 指数映射 exp(φ^∧) | `SO3d::exp(Vector3d)` | `SO3d` |
| 对数映射 ln(R)^vee | `SO3d::log()` | `Eigen::Vector3d` |
| 对数映射并取角度 | `SO3d::logAndTheta()` | 结构体，含 `tangent` 与 `theta` |
| `hat` 算符 | `SO3d::hat(Vector3d)` | `Eigen::Matrix3d` |
| `vee` 算符 | `SO3d::vee(Matrix3d)` | `Eigen::Vector3d` |
| 指数映射 exp(ξ^∧) | `SE3d::exp(Vector6d)` | `SE3d` |
| 对数映射 | `SE3d::log()` | `Eigen::Matrix<double,6,1>` |
| `hat` 算符 | `SE3d::hat(Vector6d)` | `Eigen::Matrix4d` |
| `vee` 算符 | `SE3d::vee(Matrix4d)` | `Vector6d` |
| 取齐次矩阵 | `SO3d::matrix()` / `SE3d::matrix()` | `Matrix3d` / `Matrix4d` |
| 取旋转 / 平移 | `SE3d::so3()`、`SE3d::translation()` | `SO3d` / `Vector3d` |
| 伴随矩阵 | `SO3d::Adj()` / `SE3d::Adj()` | 用于坐标系变换下协方差传播 |

这些接口都是**静态成员函数**（`exp`、`log` 是特例，`log` 是普通成员函数），调用时用 `::` 而不是 `.`，这是读代码时最容易看错的地方。

---

## 五、环境准备：Eigen 与 Sophus

### 1. 安装基础依赖

```bash
sudo apt update
sudo apt install build-essential cmake libeigen3-dev
# 可选：仅当开启 Sophus 的 Python 绑定时才需要
# sudo apt install libfmt-dev
```

| 包名 | 作用 |
| --- | --- |
| `build-essential` | 提供 `g++`、`make` 等编译工具 |
| `cmake` | 读取 `CMakeLists.txt`，生成 Makefile |
| `libeigen3-dev` | Eigen 头文件；Sophus 1.24.6 要求 **Eigen ≥ 3.4.0**，Ubuntu 24.04 源中正好是 3.4.0 |
| `libfmt-dev` | 格式化库，**只有开启 Sophus 的 Python 绑定时才需要**；纯 C++ 用法可以不装 |

- Eigen 是 header-only 库，安装后头文件在 `/usr/include/eigen3`。
- 验证：

```bash
ls /usr/include/eigen3
# Eigen  signature_of_eigen3_matrix_library  unsupported
dpkg -l | grep -E 'libeigen3-dev|libfmt-dev'
```

### 2. 安装 Sophus

Ubuntu 官方源里没有 `libsophus-dev`，所以从源码安装。`environment/bootstrap.sh base` 会把 Eigen、Pangolin、Sophus 一起装到 `environment/`，不会写入 `/usr/local`；完整命令见 [环境说明](../../environment/README.md)。安装内容：

| 安装内容 | 目的地 | 作用 |
| --- | --- | --- |
| 头文件 `sophus/*.hpp` | `environment/include/sophus/` | 供 `#include <sophus/so3.hpp>` 使用 |
| CMake 配置 `SophusConfig.cmake` | `environment/share/sophus/cmake/` | 供 `find_package(Sophus REQUIRED)` 使用 |

`SophusConfig.cmake` 描述头文件位置和依赖包，本身不包含二进制代码；只拷头文件、不提供这个配置文件时，`find_package(Sophus REQUIRED)` 仍然会失败。

验证安装：

```bash
source environment/setup.bash
ls "$SLAM_ENV_ROOT/include/sophus/so3.hpp"
ls "$SLAM_ENV_ROOT/share/sophus/cmake/SophusConfig.cmake"
```

### 3. 本机现状

本机已在 `environment/` 中装好 Eigen 3.4.0 与 Sophus 1.24.6；执行 `source environment/setup.bash` 后，`cmake ..` 会优先找到这份配置。但请注意：**如果某个依赖没装**，配置阶段会以这种方式失败（这也是最初的环境状态，留作对照）：

```text
CMake Error at CMakeLists.txt:6 (find_package):
  By not providing "FindSophus.cmake" in CMAKE_MODULE_PATH this project has
  asked CMake to find a package configuration file provided by "Sophus", but
  CMake did not find one.
```

这个错误表示 Sophus 的 CMake 配置未找到；按文首安装依赖后重新配置。

> 另一种不安装系统的做法：在 `CMakeLists.txt` 里直接 `add_subdirectory(../../../third_party/Sophus)`，或把 `third_party/Sophus` 加进 `include_directories`。这样可以避开 `find_package`，但和书本、和真实工程的习惯不一致，作为排错备选即可。

---

## 六、示例程序 `useSophus.cpp` 逐段解读

先把整个程序的主线列出来，后面再逐段展开：

1. 用 `AngleAxisd` 构造“绕 Z 轴转 90°”的旋转；
2. 用旋转矩阵、`SO3d::exp()`、四元数三种方式表示同一个 $SO(3)$ 元素；
3. 用 `SO3d::log()` 取回对应的三维李代数向量；
4. 用 `SO3d::hat()` / `SO3d::vee()` 在向量与反对称矩阵之间互换；
5. 用 `SO3d::exp(update_so3) * SO3_R` 做 $SO(3)$ 的左扰动更新；
6. 用 `SE3d(R, t)` / `SE3d(q, t)` 构造刚体位姿；
7. 用 `SE3d::log()` 得到 6 维 $\mathfrak{se}(3)$ 向量（平移在前、旋转在后）；
8. 用 `SE3d::hat()` / `SE3d::vee()` 做 $\mathfrak{se}(3)$ 的矩阵与向量互换；
9. 用 `SE3d::exp(update_se3) * SE3_Rt` 做 $SE(3)$ 的左扰动更新。

### 1. 头文件与命名空间

```cpp
#include <iostream>
#include <cmath>
using namespace std;

#include <Eigen/Core>
#include <Eigen/Geometry>

// 新版模板 Sophus，后缀 hpp，类名 SO3d / SE3d
#include <sophus/so3.hpp>
#include <sophus/se3.hpp>
```

- `<cmath>` 提供 `M_PI`。注意 `M_PI` 并不是 ISO C++ 标准宏，而是 POSIX 扩展；在 MSVC 上需要先定义 `_USE_MATH_DEFINES`。
- `using namespace std;` 让 `cout`、`endl` 不必写 `std::` 前缀。小示例里可以接受，工程代码里通常不这么写，避免命名冲突。
- Sophus 的头文件后缀是 `.hpp`、类名带 `d` 后缀，这是**新版模板 Sophus** 的标志。如果从网上抄到 `#include <sophus/so3.h>` 和 `Sophus::SO3`，那是旧版 API，和老代码混用会编译失败（见第七节）。

### 2. 用三种方式构造 SO(3)

```cpp
// 沿 Z 轴转 90 度的旋转矩阵
Eigen::Matrix3d R = Eigen::AngleAxisd(M_PI / 2, Eigen::Vector3d(0, 0, 1)).toRotationMatrix();

Sophus::SO3d SO3_R(R);                                              // 从旋转矩阵构造
Sophus::SO3d SO3_v = Sophus::SO3d::exp(Eigen::Vector3d(0, 0, M_PI / 2));  // 从旋转向量构造
Eigen::Quaterniond q(R);                                            // 从旋转矩阵得到四元数
Sophus::SO3d SO3_q(q);                                              // 从四元数构造
```

实际输出：

```text
SO(3) from matrix:
2.22045e-16          -1           0
          1 2.22045e-16           0
          0           0           1
SO(3) from vector:
2.22045e-16          -1           0
          1 2.22045e-16           0
          0           0           1
SO(3) from quaternion:
2.22045e-16          -1           0
          1 2.22045e-16           0
          0           0           1
```

三个结果完全一致，说明三条路径描述的是同一个旋转：绕 $Z$ 轴转 $90^\circ$， $(1,0,0)$ 转到 $(0,1,0)$，所以第二列是 $(-1, 0, 0)^\top$、第一列是 $(0,1,0)^\top$。

`2.22045e-16` 是 $\cos(90^\circ)$ 的浮点误差，约等于 `double` 的机器精度 $2^{-52} \approx 2.22\times10^{-16}$，不是 bug。判断“矩阵是否为单位矩阵/是否为零”时永远要用容差，不能写 `if (value == 0)`。

三种构造方式对应的数学关系：

| 构造方式 | 数学含义 | 代码 |
| --- | --- | --- |
| 旋转矩阵 | SO(3) ni R 直接包装成群元素 | `SO3d SO3_R(R)` |
| 旋转向量 | 指数映射 exp(φ^∧) | `SO3d::exp(phi)` |
| 四元数 | 单位四元数 ↔ 旋转矩阵 | `SO3d SO3_q(q)` |

### 3. `log`、`hat`、`vee`

```cpp
// 使用对数映射获得它的李代数
Eigen::Vector3d so3 = SO3_R.log();
cout << "so3 = " << so3.transpose() << endl;
// hat：向量 -> 反对称矩阵
cout << "so3 hat=\n" << Sophus::SO3d::hat(so3) << endl;
// vee：反对称矩阵 -> 向量
cout << "so3 hat vee= " << Sophus::SO3d::vee(Sophus::SO3d::hat(so3)).transpose() << endl;
```

实际输出：

```text
so3 =      0      0 1.5708
so3 hat=
      0 -1.5708       0
 1.5708       0      -0
     -0       0       0
so3 hat vee=      0      0 1.5708
```

解读：

- `so3` 等于 $(0,0,\pi/2)^\top$，和“绕 $Z$ 轴转 $90^\circ$”完全对应：方向是旋转轴，模长是旋转角。
- `hat` 输出的是 $\phi^\wedge$，左上角出现 $-\pi/2$ 和 $\pi/2$ 的反对称结构，第三行第三列是 $0$。
- `-0` 是 `-0.0` 的打印结果（因为 $\phi_1 = -0$），数值上等于 $0$。
- `vee(hat(so3))` 还原出原向量，验证了 `hat` 和 `vee` 互逆。

可以用一行代码验证 `hat` 的几何意义（ $a^\wedge b = a\times b$）：

```cpp
Eigen::Vector3d a(1, 2, 3), b(4, 5, 6);
cout << (Sophus::SO3d::hat(a) * b - a.cross(b)).norm() << endl;  // 应输出 0
```

### 4. 左扰动更新

```cpp
// 增量扰动模型的更新
Eigen::Vector3d update_so3(1e-4, 0, 0);   // 沿 X 轴的微小旋转
Sophus::SO3d SO3_updated = Sophus::SO3d::exp(update_so3) * SO3_R;
cout << "SO3 updated = \n" << SO3_updated.matrix() << endl;
```

实际输出：

```text
SO3 updated =
          0          -1           0
          1           0     -0.0001
     0.0001 2.03288e-20           1
```

这里只多出了 $-10^{-4}$ 和 $+10^{-4}$ 两个元素，正好对应 $\exp(\delta\phi^\wedge) \approx I + \delta\phi^\wedge$ 的一阶近似：

$$
R_{\text{new}} = \exp(\delta\phi^\wedge) R \approx (I + \delta\phi^\wedge) R = R + \delta\phi^\wedge R
$$

而 $\delta\phi^\wedge$ 在 $X$ 方向的旋转会作用到 $R$ 的第二、三行，于是第 2 行第 3 列出现 $-10^{-4}$、第 3 行第 2 列出现 $+10^{-4}$。

**左乘还是右乘，含义不同：**

| 写法 | 名称 | 扰动所在的坐标系 |
| --- | --- | --- |
| Rexp(δφ^∧) | 右乘 / 右扰动 | 自身（body）坐标系 |
| exp(δφ^∧)R | 左乘 / 左扰动 | 参考（world / 父）坐标系 |

示例用的是**左乘**。这个选择会直接决定第八节里雅可比矩阵的形式，写优化代码时必须和优化器里定义的“加法”保持一致。

### 5. SE(3) 的构造

```cpp
Eigen::Vector3d t(1, 0, 0);
Sophus::SE3d SE3_Rt(R, t);   // 从 R, t 构造
Sophus::SE3d SE3_qt(q, t);   // 从 q, t 构造
cout << "SE3 from R,t= \n" << SE3_Rt.matrix() << endl;
cout << "SE3 from q,t= \n" << SE3_qt.matrix() << endl;
```

实际输出：

```text
SE3 from R,t=
2.22045e-16          -1           0           1
          1 2.22045e-16           0           0
          0           0           1           0
          0           0           0           1
```

第 4 列就是平移 $(1,0,0)^\top$，左上 $3\times3$ 是旋转，最后一行是 $(0,0,0,1)$。两种构造方式的输出一致。

### 6. se(3) 的 `log`：平移在前、旋转在后

```cpp
typedef Eigen::Matrix<double, 6, 1> Vector6d;
Vector6d se3 = SE3_Rt.log();
cout << "se3 = " << se3.transpose() << endl;

// 观察输出，会发现在 Sophus 中，se(3) 的平移在前，旋转在后
cout << "se3 hat = \n" << Sophus::SE3d::hat(se3) << endl;
cout << "se3 hat vee = " << Sophus::SE3d::vee(Sophus::SE3d::hat(se3)).transpose() << endl;
```

实际输出：

```text
se3 =  0.785398 -0.785398         0         0         0    1.5708
se3 hat =
        0   -1.5708         0  0.785398
   1.5708         0        -0 -0.785398
       -0         0         0         0
        0         0         0         0
se3 hat vee =  0.785398 -0.785398         0         0         0    1.5708
```

三个要点：

1. **排列顺序是 $(\rho, \phi)$**，前三维是平移分量，后三维是旋转分量。这和某些库（例如 g2o 内部某些实现、部分论文）的 $(\phi, \rho)$ 顺序**相反**，混用时要非常小心。
2. ** $\rho \ne t$**。前面第四节已经算过 $J^{-1}t = (0.7854, -0.7854, 0)$，与第 1 个数字对得上。
3. `hat` 结果是 $4\times4$：左上角是 $\phi^\wedge$，右上角是 $\rho$（输出为 $1.5708$ 的反对称块加上 $0.785398$、 $-0.785398$ 那一列），底行全零。

### 7. SE(3) 的左扰动更新

```cpp
Vector6d update_se3;
update_se3.setZero();
update_se3(0, 0) = 1e-4;                                   // 沿 X 轴的微小平移
Sophus::SE3d SE3_updated = Sophus::SE3d::exp(update_se3) * SE3_Rt;
cout << "SE3 updated = \n" << SE3_updated.matrix() << endl;
```

实际输出：

```text
SE3 updated =
2.22045e-16          -1           0      1.0001
          1 2.22045e-16           0           0
          0           0           1           0
          0           0           0           1
```

这里 $\phi = 0$，所以 $J = I$， `exp(δξ^) = [I δρ; 0 1]`。左乘之后：

$$
T_{\text{new}} = \begin{bmatrix}I&\delta\rho\\0&1\end{bmatrix}\begin{bmatrix}R&t\\0&1\end{bmatrix}
= \begin{bmatrix}R & t+\delta\rho\\0&1\end{bmatrix}
$$

于是平移从 $(1,0,0)$ 变成 $(1.0001, 0, 0)$。注意这里 $\delta\rho$ 直接加在 $t$ 上，是因为 $\phi=0$ 时 $J$ 退化成单位阵；如果 $\phi \ne 0$， $\delta\rho$ 和 $\delta\phi$ 就会通过 $J$ 耦合，不能分开看。

### 8. 这里涉及的 C++ 语法

**（1）`typedef` 与 `using`**

```cpp
typedef Eigen::Matrix<double, 6, 1> Vector6d;
// 等价的现代写法
using Vector6d = Eigen::Matrix<double, 6, 1>;
```

`typedef` 是 C 风格的类型别名，`using` 是 C++11 引入的写法，语法更接近赋值，读起来更清楚，在模板场景下也更灵活。两者在示例中完全等价。

**（2）静态成员函数与对象成员函数**

```cpp
Sophus::SO3d::exp(v);      // 用 :: 调用静态成员函数，不需要对象
SO3_R.log();               // 用 . 调用对象成员函数
```

`exp`、`hat`、`vee` 是 `static` 成员函数，它们只依赖参数，不依赖某个具体对象；`log()`、`matrix()` 是普通成员函数，必须由一个具体的 `SO3d` 对象来调用。这两类调用在阅读时容易混：`.` 左边是对象，`::` 左边是类型或命名空间。

**（3）Eigen 矩阵的两种下标写法**

```cpp
update_se3(0, 0) = 1e-4;   // operator()(row, col)
update_se3(0) = 1e-4;      // 向量也可以用单个下标
```

`Vector6d` 是 $6\times1$ 的矩阵，所以 `(0,0)` 和 `(0)` 指向同一个元素。示例为了和矩阵下标保持一致，写成了双参数形式。

**（4）群乘法的运算符重载**

```cpp
Sophus::SO3d::exp(update_so3) * SO3_R;
```

这里的 `*` 不是普通数值乘法，而是 Sophus 为群元素重载的**群乘法**，内部对应矩阵乘法 $R_1R_2$。同理，`SE3d * Eigen::Vector3d` 会按 $Rp+t$ 变换一个点，`SO3d * Vector3d` 会按 $Rp$ 旋转一个向量。读代码时要意识到：`*` 的语义由左右操作数的类型决定。

**（5）`const` 引用参数**

Sophus 的接口签名类似：

```cpp
static SO3<Scalar> exp(const Tangent& omega);
```

参数是 `const` 引用，表示“只读、不拷贝”。这意味着 `exp` 不会修改你传进去的向量，也意味着传一个大对象时不会产生额外拷贝。理解这一点有助于看懂库函数的声明。

---

### 9. 四元数、旋转矩阵与李代数的分工

本讲用三种方式构造 `SO(3)`：旋转矩阵、旋转向量（指数映射）、四元数。代码里四元数只出现了两行，但它其实是 `Sophus::SO3d` 内部的存储形式，值得单独说明。

#### （1）定义与单位约束

四元数写成 $q = q_0 + q_1 i + q_2 j + q_3 k$，四个实数记作 $(q_0, q_1, q_2, q_3)$。表示旋转时要求它是单位四元数：

$$
\lVert q \rVert = \sqrt{q_0^2 + q_1^2 + q_2^2 + q_3^2} = 1
$$

四个分量加一个约束，实际自由度仍是 3，和旋转矩阵、 $\mathfrak{so}(3)$ 一致。

Eigen 的接口有一个容易记错的地方：**构造函数按 $(w, x, y, z)$ 传参，`coeffs()` 取出来却是 $(x, y, z, w)$**。

```cpp
Eigen::Quaterniond q(w, x, y, z);   // 构造：实部 w 在第一个
q.coeffs();                          // 取出：顺序是 (x, y, z, w)
```

#### （2）与旋转矩阵互转

设 $q=(w,x,y,z)$ 为单位四元数，对应的旋转矩阵是：

$$
R = \begin{bmatrix}
1-2y^2-2z^2 & 2xy-2wz & 2xz+2wy \\
2xy+2wz & 1-2x^2-2z^2 & 2yz-2wx \\
2xz-2wy & 2yz+2wx & 1-2x^2-2y^2
\end{bmatrix}
$$

反过来，已知 $R$ 求 $q$ 要处理对角线元素的大小关系，属于数值实现细节，实际使用时交给库即可：

```cpp
Eigen::Quaterniond q(R);                 // 旋转矩阵 → 四元数
Eigen::Matrix3d R2 = q.toRotationMatrix(); // 四元数 → 旋转矩阵
```

#### （3）双覆盖：q 与 −q 是同一个旋转

单位四元数到旋转是 2:1 的映射，即 $q$ 与 $-q$ 表示同一个姿态。这带来两个实际影响：

- **不能直接比较两个四元数判断"是不是同一个旋转"**。要么比较 $\min(\lVert q_1-q_2 \rVert, \lVert q_1+q_2 \rVert)$，要么都转成旋转矩阵再比较。
- **插值前要统一半球**。SLERP 要求两个四元数点积为正，否则先把其中一个取反，不然会沿"远的那条路"旋转过去。

#### （4）Sophus 中的四元数

`Sophus::SO3d` 内部以单位四元数存储旋转，`matrix()` 是调用时现算出来的：

```cpp
Sophus::SO3d R(q);                              // 从四元数构造
Eigen::Quaterniond q2 = R.unit_quaternion();    // 取出内部四元数
Eigen::Matrix3d Rm = R.matrix();                // 转成 3×3 矩阵
```

`SE3d` 则是"旋转 + 平移"，旋转部分用 `SE3d::so3()` 取出。

#### （5）为什么优化时不直接对四元数求导

四元数仍然带着 $\lVert q \rVert = 1$ 的约束，四个分量不是独立的；直接对分量求导得到的梯度不在切空间上，还要再投影回去。

所以优化时统一回到 $\mathfrak{so}(3)$：用 $\exp(\delta\phi^\wedge)$ 左乘或右乘来更新旋转，四元数只承担"存储"的角色。第 8 节讲的扰动模型，作用对象是旋转本身，与内部用矩阵还是四元数存储无关。

#### （6）三种表示的对比

| 表示 | 参数个数 | 约束 | 奇异性 | 主要用途 |
| --- | --- | --- | --- | --- |
| 旋转矩阵 R | 9 | R^ᵀ R = I ， det R = 1 | 无 | 变换计算、组合变换 |
| 四元数 q | 4 | ‖ q ‖ = 1 | 无（双覆盖） | 存储、插值（slerp） |
| 李代数 φ | 3 | 无 | θ = π 附近需特殊处理 | 求导、增量更新 |

三者的分工可以这样记：**矩阵负责变换计算，四元数负责存储与插值，李代数负责求导与更新**。`useSophus.cpp` 只用四元数构造了一次 `SO3d`，但这一转换在后面第 7、9 讲的位姿优化里会反复出现。

---

## 七、CMakeLists 与编译运行

### 1. 当前 CMakeLists 逐行说明

```cmake
cmake_minimum_required(VERSION 3.16)

project(useSophus LANGUAGES CXX)

# 文件顶部还有 4 行：检查 SLAM_ENV_ROOT 并 include code/cmake/SlamLocal.cmake
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# 只从 environment/ 查找，并打印实际路径
slam_find_local(Eigen3)
slam_find_local(Sophus)

add_executable(useSophus useSophus.cpp)
target_link_libraries(useSophus PRIVATE Sophus::Sophus Eigen3::Eigen)

slam_add_envcheck()
```

| 行 | 作用 |
| --- | --- |
| `cmake_minimum_required(VERSION 3.16)` | 声明最低 CMake 版本 |
| `project(useSophus LANGUAGES CXX)` | 声明工程名，只启用 C++ |
| `CMAKE_CXX_STANDARD 17` | Sophus 1.22+ 的硬性要求，C++11 下编译会失败 |
| `slam_find_local(Eigen3)` | 只从 `environment/` 查找 Eigen，并打印 `Eigen3_DIR` |
| `slam_find_local(Sophus)` | 只从 `environment/` 查找 `SophusConfig.cmake`，找不到就报错终止 |
| `target_link_libraries(... PRIVATE Sophus::Sophus Eigen3::Eigen)` | 链接导入目标，自动带上头文件目录与依赖 |

⚠️ 书本原版写的是 `include_directories( ${Sophus_INCLUDE_DIRS})` + `${Sophus_LIBRARIES}`，这在新版 Sophus 下**两个变量都是空的**，会导致两个错误：`Eigen/Core: 没有那个文件或目录`、甚至 `sophus/so3.hpp` 找不到。这就是本工程改用导入目标的原因。

### 2. 构建与运行

```bash
cd ~/桌面/SLAM_Learning_for_myself/code/lecture_04/use_sophus

cmake -B build
cmake --build build --parallel 8
./build/useSophus
```

说明：

- 构建产物（`useSophus`）会生成在 `build/` 里，源码目录只保留 `CMakeLists.txt` 与 `useSophus.cpp`。
- `.gitignore` 已经忽略了 `**/build/`，构建目录不会进版本库。
- 如果改了 `CMakeLists.txt` 后仍报旧错误，删掉 `build/` 重新执行 `cmake ..`。
- `--parallel 4` 对这个小工程已经足够，不必开满 16 线程。

### 3. 手工 g++ 编译（不经过 CMake）

只想快速试一下时，可以绕开 CMake 直接编译。因为 Sophus 和 Eigen 都是 header-only，命令行只需要指定两个头文件目录：

```bash
cd ~/桌面/SLAM_Learning_for_myself
source environment/setup.bash
cd code/lecture_04/use_sophus

g++ -std=c++17 \
    -I"$SLAM_ENV_ROOT/include/eigen3" \
    -I"$SLAM_ENV_ROOT/include" \
    useSophus.cpp -o useSophus_manual

./useSophus_manual
```

两个 `-I` 分别指向 `environment/` 里的 Eigen 和 Sophus 头文件；`-std=c++17` 是 Sophus 1.24.x 的要求。

手工编译的优缺点：

| 方式 | 优点 | 缺点 |
| --- | --- | --- |
| `g++` 直编 | 一条命令，排错时最快定位是“头文件问题”还是“CMake 问题” | 不能管理多个目标，改配置要重敲 |
| CMake | 工程化，后续加源文件、加库都方便 | 多一层配置，出错时要分清是配置期还是编译期 |

注意输出文件名不要叫 `useSophus`，否则会和 CMake 构建出的 `build/useSophus` 同名，容易混淆。上面用了 `useSophus_manual`。

### 4. 输出格式控制

Eigen 和 Sophus 的输出都走 `operator<<`，默认保留 6 位有效数字，所以会看到 `2.22045e-16` 这种值。想按固定小数位打印，可以在输出前设置：

```cpp
cout.precision(3);          // 之后都保留 3 位有效数字
cout << fixed << setprecision(3);   // 想固定小数位数时用这个，需要 <iomanip>
```

设置一次 `cout.precision()` 会对后续所有输出生效，不是只对下一条语句生效。这一点在第 3 讲打印矩阵时也提到过。

### 5. 新旧版 Sophus 的差异

书本和网上的代码存在两个版本的写法，混用是初学者最常见的错误：

| 项目 | 旧版（十四讲第一版时代，≤ 1.0） | 新版（1.22+，本工程为 1.24.6） |
| --- | --- | --- |
| 头文件 | `#include <sophus/so3.h>` | `#include <sophus/so3.hpp>` |
| 类名 | `Sophus::SO3`（只支持 double） | `Sophus::SO3d`（即 `SO3<double>`） |
| 模板 | 非模板类 | 模板类，`SO3<Scalar>`、`SE3<Scalar>` |
| 依赖 | Eigen | Eigen ≥ 3.4.0，C++17 |
| CMake | `${Sophus_LIBRARIES}` | 导入目标 `Sophus::Sophus` |
| 链接 | 旧版有静态库需要链接 | header-only，无二进制库 |

典型报错：

```text
error: ‘SO3’ is not a member of ‘Sophus’
```

原因就是用新库去编译旧代码（或反过来）。改法：`.h` → `.hpp`，`SO3` → `SO3d`，`SE3` → `SE3d`。

### 6. 一个自测小实验

编译通过后，建议自己加几行代码验证映射关系是否正确：

```cpp
// 1. exp 与 log 互逆
Sophus::SO3d R0 = Sophus::SO3d::exp(Eigen::Vector3d(0.1, 0.2, 0.3));
Sophus::SO3d R1 = Sophus::SO3d::exp(R0.log());
cout << (R0.matrix() - R1.matrix()).norm() << endl;   // 应接近 0

// 2. hat 与叉积等价
Eigen::Vector3d a(1, 2, 3), b(4, 5, 6);
cout << (Sophus::SO3d::hat(a) * b - a.cross(b)).norm() << endl;  // 应接近 0

// 3. SE(3) 的 log/exp 互逆
Sophus::SE3d T0 = Sophus::SE3d::exp(Eigen::Matrix<double,6,1>::Random());
Sophus::SE3d T1 = Sophus::SE3d::exp(T0.log());
cout << (T0.matrix() - T1.matrix()).norm() << endl;   // 应接近 0

// 4. log 的平移分量不等于 translation()
cout << T0.log().head<3>().transpose() << endl;
cout << T0.translation().transpose() << endl;         // 两者不同
```

这四行能同时验证“映射互逆”“hat 与叉积一致”“ $\rho \ne t$”三个结论，比只看讲义可靠得多。

---

## 八、李代数求导与扰动模型

这一节是本讲真正的落点：前几节回答“是什么”，这一节回答“怎么求导”。第 6、7 讲之后的所有优化问题都绕不开它。

### 1. 为什么要在李代数上求导

> 手写推导见[附录 B](#附录手写推导整理)：B.4 给出 BCH 展开与 $\partial(Rp)/\partial\phi$ 的过程。

SLAM 里的位姿估计通常写成最小二乘：

$$
\min_{T} \sum_i \left\lVert z_i - h(T, p_i) \right\rVert^2
$$

要用高斯-牛顿或列文伯格-马夸尔特求解，就需要雅可比 $\frac{\partial e}{\partial T}$。但 $T$ 是矩阵，维数 16、约束一堆，直接对矩阵元素求导既冗余又不满足约束。

于是把 $T$ 参数化成李代数 $\xi$（6 维），对 $\xi$ 求导。问题变成：**如何定义 $T$ 的加法**？两种常见做法。

### 2. 矩阵指数：从微分方程到幂级数

矩阵指数 $e^{A}$ 由幂级数定义：

$$
e^{A} = \sum_{n=0}^{\infty}\frac{1}{n!}A^{n}
= I + A + \frac{1}{2!}A^{2} + \frac{1}{3!}A^{3} + \cdots
$$

这不是近似，而是精确定义，是标量 $e^{x}=\sum x^{n}/n!$ 在矩阵空间上的推广。它也不是凭空规定的，从常系数一阶线性微分方程可以自然推出来：

$$
\dot{x}(t) = A\,x(t),\qquad x(0)=x_{0}
$$

把方程写成积分形式 $x(t)=x_{0}+\int_{0}^{t}A x(\tau) d\tau$，从零次近似 $x^{(0)}(t)=x_{0}$ 开始做 Picard 逐次逼近：

$$
\begin{aligned}
x^{(1)}(t) &= x_{0} + A x_{0} t \\
x^{(2)}(t) &= x_{0} + A x_{0} t + \frac{1}{2!}A^{2}x_{0}t^{2} \\
x^{(n)}(t) &= \left(I + At + \frac{1}{2!}(At)^{2} + \cdots + \frac{1}{n!}(At)^{n}\right)x_{0}
\end{aligned}
$$

$n \to \infty$ 时括号内正是 $e^{At}$ 的级数，于是微分方程的解写成 $x(t)=e^{At}x_{0}$。由此直接得到两个性质：

- $\frac{d}{dt}e^{At}=A e^{At}$，级数逐项求导即得；
- $A$ 退化为标量时，与经典指数函数完全一致。

> 上标 $(n)$ 表示“第 $n$ 次近似”，和幂级数求和里的下标 $n$ 不是同一个东西，读的时候别混。

**在 SLAM 里为什么可以截断**：扰动模型只关心 $\delta\phi=0$ 附近：

$$
\exp(\delta\phi^{\wedge}) = I + \delta\phi^{\wedge} + \frac{1}{2!}(\delta\phi^{\wedge})^{2} + \cdots
$$

二次及以上项是 $\delta\phi$ 的高阶无穷小，除以 $\delta\phi$ 后趋于零，求导（线性化）时贡献为零，于是：

$$
\exp(\delta\phi^{\wedge}) \approx I + \delta\phi^{\wedge}
$$

> 截断只在“无穷小 + 求导线性化”的语境下成立。对有限的旋转必须用完整级数，其闭合形式就是第四节的罗德里格斯公式。

### 3. 矩阵指数乘法为什么不等于指数相加：BCH 公式

原因只有一个：矩阵乘法不满足交换律。把两边展开到二阶项即可看出差异：

$$
e^{A}e^{B}
= \left(I+A+\frac{A^{2}}{2!}+\cdots\right)\left(I+B+\frac{B^{2}}{2!}+\cdots\right)
= I + (A+B) + AB + \frac{A^{2}+B^{2}}{2} + \cdots
$$

而

$$
e^{A+B} = I + (A+B) + \frac{1}{2}\left(A^{2}+AB+BA+B^{2}\right) + \cdots
$$

两者在二阶交叉项上相差

$$
AB - \frac{1}{2}(AB+BA) = \frac{1}{2}(AB-BA) = \frac{1}{2}[A,B]
$$

其中 $[A,B]=AB-BA$ 就是李括号。所以**当且仅当 $A$ 与 $B$ 可交换**时，才有 $e^{A}e^{B}=e^{A+B}$，标量的指数乘法法则才成立。

精确的乘积由 Baker-Campbell-Hausdorff（BCH）公式给出：

$$
e^{A}e^{B} = \exp\left( A + B + \frac{1}{2}[A,B] + \frac{1}{12}\big[A,[A,B]\big] - \frac{1}{12}\big[B,[A,B]\big] + \cdots \right)
$$

含义很清楚：李群上的乘法，落到李代数上不是向量加法，而是一串由李括号修正的无穷级数。**这正是“旋转矩阵没有加法”的数学根源**——两个旋转矩阵相加一般不再是旋转矩阵，两个旋转向量也不能相加后直接取指数来合成旋转。

### 4. BCH 在 SLAM 中的线性化含义

后端优化每次迭代的增量 $\Delta\phi$ 很小，BCH 的高阶项是高阶小量，可以只保留一阶。对 $SO(3)$ 的两种乘序：

**右乘**（扰动作用在自身坐标系）：

$$
\exp(\phi^{\wedge})\exp(\Delta\phi^{\wedge}) \approx \exp\big((\phi + J_{r}\Delta\phi)^{\wedge}\big)
$$

**左乘**（扰动作用在参考坐标系）：

$$
\exp(\Delta\phi^{\wedge})\exp(\phi^{\wedge}) \approx \exp\big((\phi + J_{l}\Delta\phi)^{\wedge}\big)
$$

其中 $J_{l}$ 就是第四节里的那个 $J$ 的 $SO(3)$ 形式， $J_{r}=J_{l}^{\top}$。

所以“李代数加法近似李群乘法”这句话要加限定：它是**一阶近似**，而且增量要先过一遍 $J$。很多讲义直接写

$$
\exp(\phi^{\wedge})\exp(\Delta\phi^{\wedge}) \approx \exp\big((\phi+\Delta\phi)^{\wedge}\big)
$$

等于把 $J$ 当成了单位阵。在 $\phi$ 很小或只做定性分析时没问题，但推导雅可比时这个偏差会直接进入结果，这也是工程上更偏爱下面“扰动模型”的原因。

### 5. 扰动模型：直接乘一个小量

不做 $\phi+\delta\phi$，而是直接在群上乘一个增量。以左乘为例：

$$
R_{\text{new}} = \exp(\delta\phi^{\wedge})\,R
$$

对点 $p$ 的变换 $Rp$ 求导：

$$
\frac{\partial(Rp)}{\partial\delta\phi}
= \lim_{\delta\phi\to 0}\frac{\exp(\delta\phi^{\wedge})Rp - Rp}{\delta\phi}
\approx \lim_{\delta\phi\to 0}\frac{(I+\delta\phi^{\wedge})Rp - Rp}{\delta\phi}
= \lim_{\delta\phi\to 0}\frac{\delta\phi^{\wedge}Rp}{\delta\phi}
$$

利用 $\delta\phi^{\wedge}x=-x^{\wedge}\delta\phi$，得到：

$$
\frac{\partial(Rp)}{\partial\delta\phi} = -(Rp)^{\wedge}
$$

结果非常干净：**没有 $J_{l}$，只有一个反对称矩阵**。这就是扰动模型比“李代数加法”更好用的原因。

### 6. SO(3) 扰动模型的三行推导

下面两个版本建议都能默写。它们形式不同，根源只有一个：扰动乘在哪一侧。

**（1）右乘版本**（扰动定义在自身坐标系）：

$$
\frac{\partial\left(R\exp(\delta\phi^{\wedge})p\right)}{\partial\delta\phi}
\approx \frac{\partial\left(R(I+\delta\phi^{\wedge})p\right)}{\partial\delta\phi}
= \frac{\partial\left(Rp + R\,\delta\phi^{\wedge}p\right)}{\partial\delta\phi}
$$

再用恒等式 $a^{\wedge}b=-b^{\wedge}a$：

$$
R\,\delta\phi^{\wedge}p = -R\,p^{\wedge}\delta\phi
\quad\Longrightarrow\quad
\frac{\partial(Rp)}{\partial\delta\phi} = -R\,p^{\wedge}
$$

**（2）左乘版本**（扰动定义在参考坐标系，与 `useSophus.cpp` 一致）：

$$
\frac{\partial\left(\exp(\delta\phi^{\wedge})Rp\right)}{\partial\delta\phi}
\approx \frac{\partial\left((I+\delta\phi^{\wedge})Rp\right)}{\partial\delta\phi}
= \frac{\partial\left(Rp + \delta\phi^{\wedge}Rp\right)}{\partial\delta\phi}
\quad\Longrightarrow\quad
\frac{\partial(Rp)}{\partial\delta\phi} = -(Rp)^{\wedge}
$$

两个结果的关系是 $(Rp)^{\wedge}=R p^{\wedge}R^{\top}$，也就是“左乘结果 = 右乘结果左右各乘一个 $R$”。对照表：

| 扰动写法 | 导数 | 代码中的对应 |
| --- | --- | --- |
| 右乘 Rexp(δφ^∧) | -R p^∧ | 较少直接用 |
| 左乘 exp(δφ^∧)R | -(Rp)^∧ | `SO3d::exp(update_so3) * SO3_R` |

**写雅可比之前先确认扰动乘在哪一侧，再选公式。** 符号写反，优化会直接发散，而且现象往往是“残差先降后炸”，很难从日志里看出来。

### 7. SE(3) 的左扰动

对 $Tp=Rp+t$ 做左扰动：

$$
\exp(\delta\xi^{\wedge})\,T\,p \approx (I+\delta\xi^{\wedge})(Rp+t)
= Rp + t + \delta\phi^{\wedge}(Rp+t) + \delta\rho
$$

于是：

$$
\frac{\partial(Tp)}{\partial\delta\xi}
= \begin{bmatrix} I & -(Rp+t)^{\wedge} \end{bmatrix}
$$

这是 $3\times 6$ 的矩阵（补上齐次行则写成 $4\times6$）：

$$
\frac{\partial(Tp)}{\partial\delta\xi} =
\begin{bmatrix}
I & -(Rp+t)^{\wedge} \\
0^{\top} & 0^{\top}
\end{bmatrix}
$$

> 注意别把它和 $6\times6$ 的**伴随矩阵**混为一谈。 $SE(3)$ 的伴随是 `Ad(T) = [R, t^R; 0, R]`，用来在坐标系之间搬运协方差；上面这个是“变换后的点对位姿增量的导数”，两者维度、用途都不同。

### 8. 结果汇总

| 模型 | 增量写法 | 导数 |
| --- | --- | --- |
| SO(3) 李代数加法 | exp((φ+δφ)^∧) | -(Rp)^∧J_l |
| SO(3) 左扰动 | exp(δφ^∧)R | -(Rp)^∧ |
| SO(3) 右扰动 | Rexp(δφ^∧) | -R p^∧ |
| SE(3) 左扰动 | exp(δξ^∧)T | `[I, -(Rp+t)^]` |
| SE(3) 右扰动 | Texp(δξ^∧) | `[R, -(Rp)^; 0, 0]` |

要点：

- 左扰动作用在**参考坐标系**，右扰动作用在**自身坐标系**；两者只差一个 $R$ 的共轭。
- 工程里最常用的是左扰动（g2o 的 `SE3Quat` 更新、Sophus 的 `exp` 用法都属于这一类）。
- 具体用哪一个，要看优化器里“加法”是怎么定义的。Ceres 中的 `SophusManifold` 定义 `Plus(x, delta) = exp(delta) * x`，所以雅可比必须按左扰动来写；g2o 里同理。

### 9. 与后续章节的联系

- **第 7 讲视觉里程计**：用 $SE(3)$ 表示相邻帧位姿，用扰动模型对重投影误差求导。
- **第 9 讲后端**：BA 中每个相机位姿是一个 $SE(3)$，每次迭代更新 ξ ← ξ ⊞ δξ，其中 ⊞ 就是 `exp(δξ) * T`。
- **位姿图优化**：节点是 $SE(3)$，边是相对位姿，误差同样是李代数上的差。
- **协方差传播**： $SE(3)$ 的伴随矩阵 `Adj()` 用来把协方差从一个坐标系换到另一个坐标系。

---

## 九、常见错误速查表

| 错误现象 | 阶段 | 根因 | 解决方案 |
| --- | --- | --- | --- |
| `Could not find a package configuration file provided by "Sophus"` | 配置期 | 未安装 Sophus，或只拷了头文件没装 `SophusConfig.cmake` | 执行 `bash environment/bootstrap.sh`，再 `source environment/setup.bash` |
| `fatal error: sophus/so3.hpp: No such file or directory` | 编译期 | 头文件路径未配置 | `find_package(Sophus)` + 导入目标，或 `include_directories` |
| `'SO3' is not a member of 'Sophus'` | 编译期 | 用新版库编译旧版 API | `so3.h` → `so3.hpp`，`SO3` → `SO3d` |
| `Eigen3 3.4.0 required but found 3.3.7` | 配置期 | Eigen 版本过低 | 升级 Eigen 到 ≥ 3.4.0 |
| `undefined reference to Sophus::...` | 链接期 | 混用了旧版需要链接的 Sophus，或没链接目标 | 用 `target_link_libraries(... Sophus::Sophus)` |
| CMake 报 `CMake 3.24 or higher is required` | 配置期 | 构建 Sophus 源码时 CMake 太旧 | 升级 CMake（本机 3.28.3 满足） |
| 输出里出现 `2.22045e-16`、`-0` | 运行期 | 浮点误差、`-0.0` 打印 | 正常现象，比较时用容差 |
| `log()` 的结果和 `translation()` 对不上 | 运行期 | 误把 ρ 当 t | 取平移用 `translation()`，不要用 `log().head<3>()` |
| 优化不收敛、结果乱飞 | 运行期 | 左/右扰动约定与优化器不一致 | 统一成左扰动，检查雅可比符号 |
| `M_PI` 未定义 | 编译期 | MSVC 不默认提供 | 定义 `_USE_MATH_DEFINES` 或改用 `std::numbers::pi` |
| `does not appear to contain CMakeLists.txt` | 配置期 | 文件名写成 `CmakeLists.txt` / `CMakeList.txt` | 改回 `CMakeLists.txt` |
| 安装 Sophus 时提示 `Could NOT find Ceres` | 配置期 | 默认 `BUILD_SOPHUS_TESTS=ON`，测试用例需要 Ceres | 加 `-DBUILD_SOPHUS_TESTS=OFF`，或直接忽略该警告 |
| 安装 Sophus 时提示 `Could NOT find fmt` | 配置期 | 开启了 Python 绑定 | `sudo apt install libfmt-dev`，或保持 `BUILD_PYTHON_BINDINGS=OFF` |

---

## 十、构建与运行

### 1. 环境

```bash
cd ~/桌面/SLAM_Learning_for_myself

bash environment/install-apt-deps.sh base
bash environment/bootstrap.sh
source environment/setup.bash
```

### 2. 构建

```bash
cd code/lecture_04/use_sophus

cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
./build/useSophus
```

### 3. CMake 过程

`use_sophus/CMakeLists.txt` 的关键步骤：

- `slam_find_local(Eigen3)`、`slam_find_local(Sophus)`：只从 `environment/` 查找
- `target_link_libraries(useSophus PRIVATE Sophus::Sophus Eigen3::Eigen)`：导入目标会自动带上头文件目录和依赖
- 配置阶段会打印 `Eigen3_DIR`、`Sophus_DIR`，应指向 `environment/`

检查依赖来源：

```bash
cmake --build build --target envcheck
```

### 4. 运行与输出

`useSophus` 会依次演示：

- 旋转矩阵、旋转向量、四元数三种方式构造 `SO(3)`
- `log()` / `hat()` / `vee()`
- 左扰动更新
- `SE(3)` 的构造、指数映射和扰动

输出以矩阵和向量为主，约 60 行；每次运行结果一致。

### 5. 清理

```bash
rm -rf build
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
```

## 十一、学习与调试建议

- **先跑再看公式**。`./build/useSophus` 的输出只有 60 行左右，对照第六节逐段看一遍，比直接读第四节公式直观得多。
- **把映射关系写成断言**。第七节末尾的自测小实验建议真正敲进代码里跑一遍，尤其是 `(R0.matrix() - exp(log(R0)).matrix()).norm()`，能建立对“指数/对数互逆”的直觉。
- **不要从 `log()` 里取平移**。这是最容易犯的错误，第八节和第六节都用具体数字验证过 $\rho \ne t$。
- **左右扰动要统一**。自己写代码时先定一个约定（建议左扰动），然后在雅可比、更新公式、优化器配置三处保持一致。
- **注意 Sophus 的版本**。新旧 API 差异很大，抄代码前先看 `SOPHUS_VERSION` 和头文件后缀。
- **浮点比较用容差**。`2.2e-16`、`-0` 这类输出不要当成逻辑错误，比较用 `norm() < 1e-9`。
- **调试时可以打印 `logAndTheta()`**，它同时返回 `tangent`（李代数向量）和 `theta`（旋转角），比只看 `log()` 更容易发现“角度绕了一圈”的问题：`auto t = R.logAndTheta(); cout << t.theta << endl;`。
- **和 Eigen 对照着学**。第 3 讲的 `AngleAxisd`、`Quaterniond`、`Isometry3d` 与 `SO3d`、`SE3d` 是一一对应的，只是后者多了群运算和指数映射：

| 数学对象 | 第 3 讲 Eigen 写法 | 本讲 Sophus 写法 |
| --- | --- | --- |
| 旋转矩阵 | `Eigen::Matrix3d` | `Sophus::SO3d` |
| 轴角 | `Eigen::AngleAxisd` | `Sophus::SO3d::exp(phi)` |
| 四元数 | `Eigen::Quaterniond` | `Sophus::SO3d(q)` |
| 刚体变换 | `Eigen::Isometry3d` | `Sophus::SE3d` |
| 6 维向量 | `Eigen::Matrix<double,6,1>` | `Sophus::SE3d::Tangent` |

- **把三条推导默写出来**。第八节里 $\exp(\delta\phi^\wedge)\approx I+\delta\phi^\wedge$、BCH 的二次项差、以及 SO(3) 扰动的三行推导，是后面写雅可比的肌肉记忆，建议合上笔记手推一遍。
- **左右乘先定死再动笔**。默写时最容易混的就是这一点：同一个点 $p$，左乘得到 $-(Rp)^\wedge$，右乘得到 $-Rp^\wedge$，两者相差一个 $R$ 的共轭，符号写反优化就发散。
- **本讲不涉及图形界面**，不需要 Pangolin；如果运行时出现显示相关报错，说明跑错了程序。

---

## 附录：手写推导整理

这一组手写页按第 4 讲的顺序整理，从“旋转矩阵为什么不能直接做加法”开始，依次推导 $\mathfrak{so}(3)$、 $\mathfrak{se}(3)$、指数映射、左雅可比和 BCH 扰动模型。最后一页是全章的一页纸总结。

### B.1 从旋转矩阵的约束到 so(3)

从 $R^\top R=I$ 出发对时间求导：

$$
\dot R^\top R + R^\top \dot R = 0
\quad\Longrightarrow\quad
\dot R R^\top = -(\dot R R^\top)^\top,
$$

说明 $\dot R R^\top$ 是反对称矩阵，于是可以写成 $\dot R = \phi(t)^\wedge R$。这就是 $\mathfrak{so}(3)$ 出现的位置：它不是人为定义出来的，而是旋转矩阵约束在单位元处的切空间。

![从旋转矩阵约束到 so(3)](images/handwritten/lec4-01-lie-group-so3.jpg)

*图 B-1　SO(3)、SE(3) 的定义与旋转矩阵导数的推导*

### B.2 so(3)、se(3) 与李括号

这一页把 $\mathfrak{so}(3)$ 写成三维向量 $\phi$ 与反对称矩阵 $\phi^\wedge$ 两种形式，并给出 $\mathfrak{se}(3)$ 的六维向量

$$
\xi = \begin{bmatrix}\rho\\\phi\end{bmatrix},
\qquad
\xi^\wedge = \begin{bmatrix}\phi^\wedge & \rho\\ 0^\top & 0\end{bmatrix}.
$$

李括号定义为 $[\phi_1,\phi_2]=(\phi_1^\wedge\phi_2^\wedge-\phi_2^\wedge\phi_1^\wedge)^\vee$，对 $\mathfrak{so}(3)$ 化简后就是叉积。

![so(3)、se(3) 与李括号](images/handwritten/lec4-02-so3-se3-bracket.jpg)

*图 B-2　so(3)、se(3) 的矩阵形式、李括号与指数级数*

### B.3 SO(3) 与 SE(3) 的指数映射

$SO(3)$ 部分把 $\exp(\phi^\wedge)$ 的级数按 $a a^\top$、 $a^\wedge$ 和 $I$ 三项合并，得到罗德里格斯公式。 $SE(3)$ 部分把 $\exp(\xi^\wedge)$ 展开成 $4\times4$ 分块矩阵，逐项合并后得到

$$
\exp(\xi^\wedge) = \begin{bmatrix}
\exp(\phi^\wedge) & J\rho\\
0^\top & 1
\end{bmatrix},
\qquad
J = \frac{\sin\theta}{\theta}I
{}+ \left(1-\frac{\sin\theta}{\theta}\right)aa^\top
{}+ \frac{1-\cos\theta}{\theta}a^\wedge.
$$

因此 $t=J\rho$，而不是 $t=\rho$。

![SO(3) 的指数映射](images/handwritten/lec4-03-so3-exp.jpg)

*图 B-3　指数映射的级数展开与罗德里格斯公式*

![SE(3) 的指数映射与左雅可比](images/handwritten/lec4-04-se3-exp-jacobian.jpg)

*图 B-4　SE(3) 指数映射的分块展开、雅可比 J 与 t = Jρ*

### B.4 BCH 与扰动模型

从 BCH 公式

$$
\ln(\exp(A)\exp(B)) = A + B + \frac12[A,B] + \frac1{12}[A,[A,B]] - \frac1{12}[B,[A,B]] + \cdots
$$

出发，左右各乘一个小量时，二次项分别由 $J_l$ 和 $J_r$ 描述。对 $R p$ 关于 $\phi$ 求导，得到

$$
\frac{\partial(Rp)}{\partial\phi} = -(Rp)^\wedge J_l,
$$

再代入 $R=\exp(\phi^\wedge)$ 的扰动 $R\leftarrow\exp(\delta\phi^\wedge)R$，就是正文里的左扰动模型。

![BCH 公式与李代数求导](images/handwritten/lec4-05-bch-perturbation.jpg)

*图 B-5　BCH 展开、左右雅可比与 ∂(Rp)/∂φ*

### B.5 一页纸总结

最后一页把 $SO(3)$、 $SE(3)$ 的定义、指数/对数映射、左雅可比和扰动更新压缩到一张纸上，适合在推导雅可比时快速对照。

![SO(3)/SE(3) 一页纸总结](images/handwritten/lec4-06-summary.jpg)

*图 B-6　SO(3) 与 SE(3) 全章总结*

> 手写页保留了原有的颜色标记与涂改，图片只做了裁切、白平衡和对比度调整。

---

## 十二、总结与补充

- **李群解决的是“旋转矩阵不能直接做加法”的问题**。 $SO(3)$ 对矩阵乘法封闭，对加法不封闭，所以位姿更新必须在李代数上做。
- **李代数是切空间**。 $\mathfrak{so}(3)$ 是 3 维向量， $\mathfrak{se}(3)$ 是 6 维向量；前者对应旋转向量，后者对应 $(\rho,\phi)$。
- **指数映射是桥梁**。 $\exp(\phi^\wedge)$ 就是罗德里格斯公式， $\exp(\xi^\wedge)$ 则多了一个雅可比 $J$ 把 $\rho$ 变成 $t$。
- **`hat`/`vee` 是向量与反对称矩阵的互换**，`hat(a) * b == a.cross(b)` 是最好用的验证方式。
- **Sophus 把上述操作全部封装成静态成员函数**：`SO3d::exp`、`SO3d::log`、`SO3d::hat`、`SO3d::vee`，以及 `SE3d` 上对应的版本。
- ** $\mathfrak{se}(3)$ 的顺序是平移在前、旋转在后**，且 $\rho \ne t$；这是本讲最容易出错的地方。
- **工程上最常用左扰动**： $T_{\text{new}} = \exp(\delta\xi^\wedge)T$，导数为 `[I, -(Rp+t)^]`，形式简单、不含 $J_l$。
- **与后续章节的衔接**：第 7 讲用 $SE(3)$ 做视觉里程计，第 9 讲用 $SE(3)$ 做 BA 和位姿图，第 10 讲回环检测后的位姿图优化同样以李代数增量迭代。

整讲的抽象层次可以画成一条链：

```text
Eigen 表示：旋转矩阵 / 四元数 / 欧氏变换（Isometry3d）
    ↓ 包装成群对象
Sophus 表示：SO3d / SE3d（群元素，对乘法封闭）
    ↓ 取对数 log()
李代数表示：so(3) / se(3) 向量（切空间，可加、可导）
    ↓ 指数映射 exp()
位姿增量更新：T_new = exp(δξ^) · T（左扰动）
```

本讲要点可以概括为：**把“带约束的矩阵”换成“无约束的向量”，用指数映射在两者之间来回，再用扰动模型求导**——这就是李群李代数在 SLAM 中的全部用途。
