# 第 6 讲：状态估计与非线性优化

> 这一讲目前以手写推导为主，对应《视觉 SLAM 十四讲》第 6 章“非线性优化”。内容从状态估计的概率表述出发，依次整理贝叶斯公式、MAP/MLE、高斯噪声下的最小二乘、批量状态估计、高斯牛顿法和 Levenberg–Marquardt。
>
> 手写页共 9 张，已按主题裁切并插入正文。图片保留了原始推导和颜色批注；本讲同时补上了 Ceres 与 g2o 两个曲线拟合示例，环境配置与实践过程见第九节。

## 本讲符号

| 符号 | 含义 |
| --- | --- |
| x | 机器人/相机的位姿，离散时刻为 x_k |
| y | 地图点（路标）坐标，第 j 个为 y_j |
| u | 运动输入/控制量 |
| z | 观测数据，z_kj 表示 k 时刻对第 j 个路标的观测 |
| w, v | 运动噪声与观测噪声 |
| f(·), h(·) | 运动模型与观测模型 |

---

## 一、状态估计问题

### 1. 运动方程与观测方程

SLAM 在离散时刻 k 的运动和观测可以写成：

$$
x_k = f(x_{k-1},\, u_k,\, w_k),
$$

$$
z_{k,j} = h(y_j,\, x_k,\, v_{k,j}).
$$

- 运动方程描述位姿如何随输入变化，w_k 是过程噪声；
- 观测方程描述位姿 x_k 与路标 y_j 如何产生观测 z_{k,j}，v_{k,j} 是观测噪声；
- f、h 通常是非线性函数，w、v 假设为随机噪声。

所有待估计的量组成状态变量：

$$
X = \{x_1, x_2, \ldots, x_N,\ y_1, y_2, \ldots, y_M\},
$$

其中 N 是相机/机器人位姿数量，M 是路标数量。

![运动方程、观测方程与先验/似然/后验](images/handwritten/lec6-01-state-estimation.jpg)

图 6-1　运动方程、观测方程，以及先验、似然、后验三个概率的定义

### 2. 从概率角度看状态估计

已知输入 u 和观测 z，状态 X 的后验分布为：

$$
P(X \mid z, u) = \frac{P(z, u \mid X)\,P(X)}{P(z, u)}
\propto P(z \mid X)\,P(X).
$$

其中：

- P(X) 是先验，表示在没有观测时对状态的判断；
- P(z|X) 是似然，表示当前状态下产生这组观测的概率；
- P(X|z,u) 是后验，是融合观测后得到的状态分布。

直接求后验分布通常很困难，工程上更常用的是求一个最优状态，使后验概率最大。

---

## 二、贝叶斯公式、MAP 与 MLE

### 1. 贝叶斯公式

$$
P(A \mid B) = \frac{P(B \mid A)\,P(A)}{P(B)}.
$$

在 SLAM 中把 A 换成状态 X、B 换成观测 z，就得到上一节的后验公式。分母 P(z) 与状态无关，因此在比较不同状态时可以作为常数略去。

### 2. 最大后验估计

最大后验估计（Maximum A Posteriori, MAP）取使后验最大的状态：

$$
X^*_{\mathrm{MAP}}
= \arg\max_X P(X \mid z, u)
= \arg\max_X P(z \mid X)\,P(X).
$$

如果先验 P(X) 没有给出，或者假设先验是均匀分布，MAP 退化为最大似然估计（Maximum Likelihood Estimation, MLE）：

$$
X^*_{\mathrm{MLE}} = \arg\max_X P(z \mid X).
$$

### 3. 独立观测的分解

若各时刻的输入、各次观测相互独立，联合分布可以分解为：

$$
P(z, u \mid X)
= \prod_k P(u_k \mid x_{k-1}, x_k)
  \prod_{k,j} P(z_{k,j} \mid x_k, y_j).
$$

这一步把高维联合概率拆成许多一维因子的乘积，是图优化和因子图的基础。

![贝叶斯公式、MAP 与 MLE](images/handwritten/lec6-02-bayes-map-mle.jpg)

图 6-2　贝叶斯公式、MAP/MLE 以及高斯噪声下的马氏距离

![状态变量与观测的符号约定](images/handwritten/lec6-03-notation-bayes.jpg)

图 6-3　x、y、u、z 的符号约定与独立观测的分解

---

## 三、高斯噪声与最小二乘

### 1. 高斯分布

假设观测噪声服从零均值高斯分布：

$$
v_{k,j} \sim \mathcal{N}(0, \Sigma_{k,j}),
$$

那么观测 z_{k,j} 在给定状态下的条件分布为：

$$
P(z_{k,j} \mid x_k, y_j)
= \mathcal{N}\big(h(y_j, x_k),\, \Sigma_{k,j}\big).
$$

多维高斯概率密度函数为：

$$
P(x) = \frac{1}{\sqrt{(2\pi)^N \det(\Sigma)}}
\exp\left(-\frac12 (x-\mu)^\top \Sigma^{-1} (x-\mu)\right).
$$

### 2. 负对数似然

对高斯分布取负对数：

$$
-\ln P(x)
= \frac12 \ln\big((2\pi)^N \det(\Sigma)\big)
{}+ \frac12 (x-\mu)^\top \Sigma^{-1} (x-\mu).
$$

第一项与 x 无关，优化时可以略去；第二项是加权的二次型。对一次观测，误差定义为：

$$
e_{k,j} = z_{k,j} - h(y_j, x_k),
$$

于是最小化负对数似然等价于最小化

$$
J = \sum_{k,j} e_{k,j}^\top \Sigma_{k,j}^{-1} e_{k,j}.
$$

Σ^{-1} 称为信息矩阵，e^\top Σ^{-1} e 是马氏距离的平方。噪声越大，Σ 越大，信息矩阵越小，该误差项的权重越低。

![MAP、MLE 与最小二乘的等价关系](images/handwritten/lec6-04-map-least-squares.jpg)

图 6-4　从 MAP/MLE 到最小二乘、信息矩阵与马氏距离

---

## 四、批量状态估计

### 1. 目标函数

把运动误差和观测误差都写成二次型：

$$
J(X) = \sum_k e_{u,k}^\top R_k^{-1} e_{u,k}
{}+ \sum_{k,j} e_{z,k,j}^\top Q_{k,j}^{-1} e_{z,k,j},
$$

其中

$$
e_{u,k} = x_k - f(x_{k-1}, u_k),
\qquad
e_{z,k,j} = z_{k,j} - h(y_j, x_k).
$$

状态估计转化为一个非线性最小二乘问题：

$$
X^* = \arg\min_X J(X).
$$

### 2. 一维例子：匀速小车

设状态为位置 x_k，输入为速度 u_k，观测为位置 z_k：

$$
x_k = x_{k-1} + u_k + w_k,
\qquad
z_k = x_k + v_k.
$$

噪声服从 w_k ~ N(0, R_k)、v_k ~ N(0, Q_k)。把所有时刻写成向量形式：

$$
y - Hx = e \sim \mathcal{N}(0, \Sigma),
$$

其中 H 是由运动方程和观测方程线性化后得到的系数矩阵，Σ 是分块对角噪声矩阵。目标函数变成

$$
J(x) = e^\top \Sigma^{-1} e
      = (y-Hx)^\top \Sigma^{-1}(y-Hx).
$$

令导数为零，得到正规方程：

$$
H^\top \Sigma^{-1} H\, x = H^\top \Sigma^{-1} y.
$$

若 H^\top Σ^{-1} H 可逆，则

$$
x^* = (H^\top \Sigma^{-1} H)^{-1} H^\top \Sigma^{-1} y.
$$

这就是线性高斯情况下的批量最优解。

![批量状态估计的目标函数与线性解](images/handwritten/lec6-05-objective-batch.jpg)

图 6-5　批量状态估计的目标函数、匀速小车例子与线性正规方程

![批量解与非线性最小二乘的引入](images/handwritten/lec6-06-batch-solution-nls.jpg)

图 6-6　批量线性解，以及非线性最小二乘的迭代框架

---

## 五、非线性最小二乘

### 1. 问题形式

一般形式为：

$$
\min_x \frac12 \lVert f(x) \rVert^2,
$$

其中 f(x) 是残差向量，x 是待优化变量。对 SLAM 来说，f(x) 由所有运动残差和观测残差拼接而成。

如果 f 是线性的，可以直接求导得到线性方程组；如果 f 是非线性的，则采用迭代法：

1. 给定初始值 x_0；
2. 在当前点附近找一个增量 Δx，使目标函数下降；
3. 若 Δx 足够小，停止；
4. 否则令 x ← x + Δx，继续迭代。

### 2. 一阶与二阶展开

对目标函数在 x 处做泰勒展开：

$$
F(x+\Delta x) \approx F(x) + J^\top \Delta x
{}+ \frac12 \Delta x^\top H \Delta x,
$$

其中 J 是梯度（一阶导），H 是海森矩阵（二阶导）。

- 只保留一阶项，得到最速下降法：沿负梯度方向走，步长由线搜索确定；
- 保留二阶项，令导数为零，得到牛顿法：

$$
H \Delta x = -J.
$$

牛顿法收敛快，但需要计算并求逆海森矩阵，代价高；在 SLAM 中 H 还可能是半正定或病态的。

![一阶、二阶梯度与牛顿法](images/handwritten/lec6-07-gradient-newton.jpg)

图 6-7　泰勒展开、最速下降、牛顿方程与矩阵求导公式

---

## 六、高斯牛顿法

### 1. 残差的一阶近似

高斯牛顿法不直接展开目标函数，而是先对残差做一阶近似：

$$
f(x+\Delta x) \approx f(x) + J(x)\,\Delta x.
$$

代回目标函数：

$$
\frac12 \lVert f(x+\Delta x) \rVert^2
\approx \frac12 \lVert f(x) + J\Delta x \rVert^2.
$$

展开后对 Δx 求导并令其为零，得到正规方程：

$$
J^\top J\,\Delta x = -J^\top f.
$$

记

$$
H = J^\top J,
\qquad
g = -J^\top f,
$$

则方程写成

$$
H \Delta x = g.
$$

H 是海森矩阵的近似（一阶近似），不需要计算二阶导数，这是高斯牛顿法在 SLAM 中常用的原因。

### 2. 算法流程

1. 给定初始值 x_0；
2. 计算当前残差 f(x_k) 和雅可比 J(x_k)；
3. 解线性方程 H Δx = g；
4. 若 Δx 足够小，停止；否则 x_{k+1} = x_k + Δx，返回第 2 步。

H = J^\top J 只能保证半正定，若 J 列满秩则 H 正定、方程有唯一解；否则可能出现奇异或病态。LM 方法通过加阻尼项来处理这种情况。

![高斯牛顿法的推导与流程](images/handwritten/lec6-08-gauss-newton.jpg)

图 6-8　高斯牛顿法的残差近似、正规方程与迭代流程

---

## 七、Levenberg–Marquardt

### 1. 信赖域视角

LM 可以看成高斯牛顿法与最速下降法的结合。它不直接信任二阶近似在整个空间都有效，而是在当前点附近取一个信赖域，只在这个区域内求解增量：

$$
\min_{\Delta x} \frac12 \lVert f(x) + J\Delta x \rVert^2,
\quad \text{s.t.} \quad \lVert D\Delta x \rVert^2 \le \mu.
$$

其中 μ 是信赖域半径。

### 2. 阻尼正规方程

用拉格朗日乘子把约束优化转成无约束问题，得到

$$
(H + \lambda I)\,\Delta x = g,
$$

其中 H = J^\top J，g = -J^\top f。λ 越大，Δx 越接近最速下降方向；λ 越小，越接近高斯牛顿方向。

### 3. 阻尼因子的更新

用实际下降与近似下降的比值

$$
\rho = \frac{f(x+\Delta x) - f(x)}{J(x)^\top \Delta x}
$$

判断近似是否可靠：

- ρ 较大：近似较好，接受增量，减小 λ；
- ρ 较小：近似较差，拒绝增量，增大 λ。

LM 在高斯牛顿法失效（H 奇异、残差下降不稳定）时更稳健，但每次迭代可能需要重新求解方程。

![Levenberg–Marquardt 方法](images/handwritten/lec6-09-lm.jpg)

图 6-9　信赖域、阻尼正规方程与 LM 的迭代流程

---

## 八、最速下降、牛顿法、GN、LM 与 g2o

前几节分别给出了目标函数、高斯牛顿和 LM 的推导。这一节把四种更新方式放在一起，并说明它们在 g2o 里到底有没有现成实现。

### 1. 四种更新方式

设当前残差为 $f(x)$，雅可比为 $J(x)$，目标函数为

$$
F(x)=\frac12\lVert f(x)\rVert^2.
$$

每一步都要求一个增量 $\Delta x$：

| 方法 | 增量方程 | 二阶信息 | 特点 |
| --- | --- | --- | --- |
| 最速下降 | $\Delta x=-\alpha J^\top f$ | 不用 $H$ | 稳定但慢，步长 $\alpha$ 敏感 |
| 牛顿法 | $H\Delta x=-J^\top f$ | 目标函数的海森矩阵 | 二次收敛，但 $H$ 可能非正定、计算昂贵 |
| 高斯牛顿 | $J^\top J\Delta x=-J^\top f$ | 用 $J^\top J$ 近似 $H$ | 近解收敛快， $J$ 病态时不稳定 |
| LM | $(J^\top J+\lambda I)\Delta x=-J^\top f$ | $J^\top J$ + 阻尼 | 稳健， $\lambda$ 调节 GN 与梯度方向 |

严格牛顿法需要目标函数的真实海森矩阵；高斯牛顿并不先算这个海森矩阵再近似，而是从残差的一阶展开直接得到 $J^\top J$，相当于省略了二阶项。

### 2. g2o 里有哪些现成算法

g2o 20230806 的 `g2o/core` 里直接可用的优化算法只有：

- `g2o::OptimizationAlgorithmGaussNewton`
- `g2o::OptimizationAlgorithmLevenberg`
- `g2o::OptimizationAlgorithmDogleg`

**没有** `OptimizationAlgorithmGradientDescent` 或 `OptimizationAlgorithmNewton` 这样的现成类。最速下降和牛顿法要么自己写迭代循环，要么继承 `g2o::OptimizationAlgorithm` 实现自定义算法。

当前示例启用的仍是 GN：

```cpp
using BlockSolverType = g2o::BlockSolver<g2o::BlockSolverTraits<3, 1>>;
using LinearSolverType =
    g2o::LinearSolverDense<BlockSolverType::PoseMatrixType>;

// 高斯牛顿（当前启用）
auto solver = new g2o::OptimizationAlgorithmGaussNewton(
    std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));

// LM（注释掉，取消注释即可替换）
// auto solver = new g2o::OptimizationAlgorithmLevenberg(
//     std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));

// Dogleg（注释掉，取消注释即可替换）
// auto solver = new g2o::OptimizationAlgorithmDogleg(
//     std::make_unique<BlockSolverType>(std::make_unique<LinearSolverType>()));
```

对应的完整代码在 `code/lecture_06/g2o_curve_fitting/g2oCurveFitting.cpp`，LM 和 Dogleg 的写法已经写在里面并注释掉。

### 3. 最速下降与牛顿法在代码里的位置

g2o 没有这两个算法的现成类，所以代码里只能给出伪代码，不能像 GN/LM 那样直接 `new` 一个算法对象：

```text
最速下降：
  dx = -alpha * J^T * f
  x  = x + dx

牛顿法：
  dx = -H^{-1} * J^T * f
  x  = x + dx
```

如果要在 g2o 框架内实现，需要自己继承 `g2o::OptimizationAlgorithm`，重写 `solve()`，并在其中访问顶点的 `oplusImpl()`、边的 `computeError()` / `linearizeOplus()`。这已经超出本讲曲线拟合示例的范围，所以代码里只保留注释说明。

### 4. 切换方法时看什么

- `optimizer.optimize(10)` 里的 10 是最大迭代次数，不是“保证迭代 10 次”。
- `setVerbose(true)` 会打印每次迭代的 `chi2`、耗时和边数。
- GN 在近解处通常最快，但残差初始值离解很远时可能发散。
- LM 通过阻尼因子在 GN 和梯度方向之间折中，通常更稳。
- Dogleg 是信赖域方法，在 GN 步和梯度步之间做插值；它不是 LM。
- 切换算法后需要重新编译；示例默认只启用 GN，LM/Dogleg 保持注释状态。

---

## 九、环境配置与曲线拟合实践

这一讲开始同时使用两个非线性优化库：**Ceres** 和 **g2o**。安装方式与第 3、4 讲一致——源码放在 `third_party/`，编译安装到仓库内的 `environment/`，不写入 `/usr/local`；OpenCV、glog、gflags、SuiteSparse 等仍使用系统 apt 包。

### 1. 第 6 讲新增的依赖

| 组件 | 版本 | 来源 / 安装位置 |
| --- | --- | --- |
| Eigen | 3.4.0 | 复用第 3 讲的 `environment/` |
| Ceres Solver | 2.2.0 | `third_party/Ceres` 源码构建 → `environment/` |
| g2o | 20230806 | `third_party/g2o` 源码构建 → `environment/` |
| glog / gflags | 0.6.0 / 2.2.2 | 系统 apt |
| SuiteSparse | 7.6.1 | 系统 apt |
| OpenBLAS | 0.3.26 | 系统 apt，提供 BLAS / LAPACK |
| OpenCV | 4.6.0 | 系统 apt，仅用于生成带噪声的观测数据 |

apt 部分（从仓库根目录执行）：

```bash
cd ~/桌面/SLAM_Learning_for_myself
bash environment/install-apt-deps.sh base
```

> 不要同时安装 `libceres-dev` 或 `libg2o-dev`，否则系统里会多一份同名库，容易和 `environment/` 中的版本混用。

### 2. 构建 Ceres 与 g2o

`environment/bootstrap.sh` 会按固定版本构建 Ceres 2.2.0 与 g2o 20230806；源码放在 `third_party/`，缺失时会自动调用 `third_party/fetch.sh` 下载：

```bash
cd ~/桌面/SLAM_Learning_for_myself
bash environment/bootstrap.sh lecture06
source environment/setup.bash
```

构建参数、版本与清理方式见 [环境说明](../../environment/README.md)；源码来源见 [第三方源码说明](../../third_party/README.md)。

装好后应能看到：

```text
environment/lib/libceres.a
environment/lib/cmake/Ceres/CeresConfig.cmake
environment/lib/cmake/g2o/g2oConfig.cmake
```

> **验证时不要用 `cmake --find-package -DNAME=Ceres ...`。** 这个模式不会启用 C/C++ 语言，Ceres 的 `FindSuiteSparse.cmake` 会调用 `check_library_exists()`，于是报 `CHECK_FUNCTION_EXISTS needs either C or CXX language enabled` 或 `Ceres not found`。这是探测模式本身的限制，不是安装失败。用真实的 `project(... LANGUAGES CXX)` 工程验证即可。

### 3. 示例与构建运行

两个示例拟合同一个模型：

$$
y = \exp(a x^2 + b x + c)
$$

取真实参数 $a=1,\ b=2,\ c=1$，在 $x \in [0, 1)$ 上均匀采样 100 个点，并叠加 $\sigma=1$ 的高斯噪声。Ceres 示例当前把初值设为 $(0,0,0)$，g2o 示例保持书上的 $(2,-1,5)$，两者用于对照不同初值下的收敛。

| 概念 | Ceres 实现 | g2o 实现 |
| --- | --- | --- |
| 待优化变量 | `double abc[3]` | `CurveFittingVertex : BaseVertex<3, Eigen::Vector3d>` |
| 残差块 | `AutoDiffCostFunction<CURVE_FITTING_COST, 1, 3>` | `CurveFittingEdge : BaseUnaryEdge<1, double, CurveFittingVertex>` |
| 雅可比 | 自动微分 | 解析雅可比（`linearizeOplus`） |
| 信息矩阵 | 残差块权重 | `edge->setInformation(...)` |
| 线性求解器 | `DENSE_NORMAL_CHOLESKY` | `LinearSolverDense` |
| 迭代策略 | 信赖域 / LM | 高斯牛顿 |

两个示例的源码直接取自 `slambook2/ch6`，只做了少量适配：C++17、补齐必要的标准库/头文件、g2o 20230806 的 `std::make_unique`、`read`/`write` 返回 `false`，以及 CMake 改用 `environment/` 中的 imported target。

代码位置：

- Ceres：[`code/lecture_06/ceres_curve_fitting/`](../../code/lecture_06/ceres_curve_fitting/)
- g2o：[`code/lecture_06/g2o_curve_fitting/`](../../code/lecture_06/g2o_curve_fitting/)

构建与运行（每个新终端先 `source environment/setup.bash`）：

```bash
cd ~/桌面/SLAM_Learning_for_myself
source environment/setup.bash

# Ceres
cmake -S code/lecture_06/ceres_curve_fitting \
      -B code/lecture_06/ceres_curve_fitting/build \
      -DCMAKE_BUILD_TYPE=Release
cmake --build code/lecture_06/ceres_curve_fitting/build --parallel 8
./code/lecture_06/ceres_curve_fitting/build/ceresCurveFitting

# g2o
cmake -S code/lecture_06/g2o_curve_fitting \
      -B code/lecture_06/g2o_curve_fitting/build \
      -DCMAKE_BUILD_TYPE=Release
cmake --build code/lecture_06/g2o_curve_fitting/build --parallel 8
./code/lecture_06/g2o_curve_fitting/build/g2oCurveFitting
```

CMake 过程：

- 两个 `CMakeLists.txt` 都在顶部 include `code/cmake/SlamLocal.cmake`
- `slam_find_local(Ceres)` / `slam_find_local(g2o)` 只从 `environment/` 查找
- 目标分别链接 `Ceres::ceres` 和 `g2o::core`、`g2o::stuff`、`g2o::solver_dense`
- 配置阶段会打印 `Ceres_DIR` / `g2o_DIR`；可继续检查：

```bash
cmake --build code/lecture_06/ceres_curve_fitting/build --target envcheck
cmake --build code/lecture_06/g2o_curve_fitting/build --target envcheck
```

清理重建：

```bash
rm -rf code/lecture_06/ceres_curve_fitting/build
rm -rf code/lecture_06/g2o_curve_fitting/build
```

本机实测输出（每次运行噪声不同，迭代次数和数值都会变化；下面是两次运行的例子）：

```text
# Ceres
Ceres Solver Report: Iterations: 22, Initial cost: 1.824887e+04, Final cost: 5.096854e+01, Termination: CONVERGENCE
estimated a,b,c = 0.891943 2.17039 0.944142

# g2o（高斯牛顿 + 解析雅可比，迭代 10 次）
estimated model: 0.890912   2.1719 0.943629
```

运行截图：

![Ceres 曲线拟合运行截图](images/lec6-10-ceres-run.png)

图 6-10　Ceres 终端输出：22 次迭代，最终参数 0.891943、2.17039、0.944142

![g2o 曲线拟合运行截图](images/lec6-11-g2o-run.png)

图 6-11　g2o 终端输出：10 次迭代，最终参数 0.890912、2.1719、0.943629

Ceres 从 $(0,0,0)$、g2o 从 $(2,-1,5)$ 出发，都收敛到接近真实值的 $(1,2,1)$。Ceres 用自动微分和信赖域策略，这次运行 22 次收敛；g2o 用高斯牛顿和手写解析雅可比，10 次迭代达到几乎相同的精度。不同噪声/环境下迭代次数可能变化。两者的差别主要不在结果，而在**残差、雅可比、信息矩阵和求解器分别由谁负责**：Ceres 用模板自动求导，g2o 需要自己定义顶点、边和 `linearizeOplus()`。

### 4. 常见问题

- **`Ceres not found` / `CHECK_FUNCTION_EXISTS needs either C or CXX language enabled`**：不是安装问题，是 `cmake --find-package` 探测模式的限制；用真实 `project(... LANGUAGES CXX)` 工程验证。
- **`Could NOT find METIS`**：Ceres 的可选依赖，只影响 SuiteSparse 的排序性能，不影响编译和求解；需要时 `sudo apt install libmetis-dev`。
- **找不到 `g2oConfig.cmake`**：确认已经 `source environment/setup.bash`；g2o 的包名是小写 `g2o`，target 为 `g2o::core`、`g2o::solver_dense`。
- **运行时找不到 `libg2o_*.so`**：g2o 编译为共享库，`setup.bash` 已把 `environment/lib` 加入 `LD_LIBRARY_PATH`，不要跳过环境激活。
- **构建目录**：两个示例都构建在各自目录的 `build/` 下；`build/` 也已入库。

---

## 十、与 Ceres / g2o 的对应

手写页给出的是“从概率到最小二乘、再到迭代求解”的完整链路。实际使用 Ceres 或 g2o 时，对应关系大致如下：

| 手写页中的概念 | 优化库中的对应 |
| --- | --- |
| 残差 f(x) | 代价函数 / 误差项 |
| 雅可比 J | 自动微分或手写雅可比 |
| 信息矩阵 Σ^{-1} | 残差块的权重 / 鲁棒核 |
| 正规方程 H Δx = g | 线性求解器中的稀疏方程 |
| 高斯牛顿 / LM | 优化策略与阻尼参数 |

具体实现见第九节的曲线拟合示例；两个库的残差、雅可比、信息矩阵与求解器设置可以直接对照上表。

更完整的 API 速查见 [Ceres 与 g2o](../reference/ceres-g2o.md)。

---

## 十一、图片索引

| 图片 | 主题 |
| --- | --- |
| [图 6-1](images/handwritten/lec6-01-state-estimation.jpg) | 运动方程、观测方程、先验/似然/后验 |
| [图 6-2](images/handwritten/lec6-02-bayes-map-mle.jpg) | 贝叶斯公式、MAP、MLE、高斯噪声 |
| [图 6-3](images/handwritten/lec6-03-notation-bayes.jpg) | 状态变量与观测的符号约定 |
| [图 6-4](images/handwritten/lec6-04-map-least-squares.jpg) | 从 MAP 到最小二乘、信息矩阵 |
| [图 6-5](images/handwritten/lec6-05-objective-batch.jpg) | 批量状态估计的目标函数 |
| [图 6-6](images/handwritten/lec6-06-batch-solution-nls.jpg) | 批量线性解与非线性最小二乘 |
| [图 6-7](images/handwritten/lec6-07-gradient-newton.jpg) | 一阶/二阶梯度、牛顿法 |
| [图 6-8](images/handwritten/lec6-08-gauss-newton.jpg) | 高斯牛顿法 |
| [图 6-9](images/handwritten/lec6-09-lm.jpg) | Levenberg–Marquardt |
| [图 6-10](images/lec6-10-ceres-run.png) | Ceres 运行输出 |
| [图 6-11](images/lec6-11-g2o-run.png) | g2o 运行输出 |

> 手写页按主题重新排序，不完全是拍照顺序；图片只做了裁切、白平衡和对比度调整。图 6-10 / 6-11 是终端运行截图，不是手写页。

---

## 十二、说明

本人目前对图优化完全不了解。这一讲里关于 g2o、图优化、求解器、信息矩阵的内容，主要是照着书本、示例代码和终端输出整理的，理解还很浅，可能存在错误或过度简化。后续可能会继续补充、修正，甚至重写这一部分。
