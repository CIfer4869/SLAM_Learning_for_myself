# Eigen 与 Sophus

> 返回 [速查索引](README.md)。对应第 3、4 讲。

## 二、第 3 讲：Eigen

Eigen 是**纯头文件库**，不需要链接 `.so`，编译时加 `-I/usr/include/eigen3`（CMake 用 `Eigen3::Eigen`）即可。它负责 SLAM 里所有“矩阵、向量、旋转、四元数、刚体变换”的数值表达。

### 2.1 头文件、命名空间与类型

```cpp
#include <Eigen/Core>       // Matrix / Vector 基本类型
#include <Eigen/Dense>      // 稠密矩阵运算：逆、特征值、分解
#include <Eigen/Geometry>   // 旋转、四元数、Isometry
using namespace Eigen;      // 小示例可用；工程里通常写全 Eigen::
```

Eigen 的一切都基于模板类：

```cpp
Eigen::Matrix<Scalar, Rows, Cols>
```

三个模板参数分别是**元素类型、行数、列数**。行或列写 `Eigen::Dynamic` 表示运行时确定。

```cpp
Eigen::Matrix<float, 2, 3> matrix_23;      // 固定尺寸 2×3，栈上分配
Eigen::Matrix3d matrix_33;                 // 3×3 double
Eigen::MatrixXd matrix_x;                  // 动态尺寸 double
Eigen::Matrix<double, Eigen::Dynamic, Eigen::Dynamic> matrix_dynamic;  // 同上
```

#### 2.1.1 常用别名

| 别名 | 等价写法 | 含义 |
| --- | --- | --- |
| `Vector2d` / `Vector2f` | `Matrix<double,2,1>` / `Matrix<float,2,1>` | 二维列向量 |
| `Vector3d` / `Vector3f` | `Matrix<double,3,1>` / `Matrix<float,3,1>` | 三维列向量 |
| `Vector4d` | `Matrix<double,4,1>` | 四维列向量（齐次坐标、颜色打包） |
| `Vector6d` | `Matrix<double,6,1>` | 六维向量（se(3)、点云 xyz+rgb） |
| `Matrix3d` / `Matrix3f` | `Matrix<double,3,3>` / `Matrix<float,3,3>` | 3×3 矩阵 |
| `Matrix4d` | `Matrix<double,4,4>` | 4×4 矩阵 |
| `MatrixXd` / `MatrixXf` | `Matrix<double,Dynamic,Dynamic>` | 动态矩阵 |
| `VectorXd` | `Matrix<double,Dynamic,1>` | 动态列向量 |
| `RowVector3d` | `Matrix<double,1,3>` | 行向量 |

> 后缀 `d` = double，`f` = float，`i` = int。SLAM 里统一用 `d`，避免和 OpenCV、Sophus 混用时出现类型不匹配。

#### 2.1.2 固定尺寸 vs 动态尺寸

| | 固定尺寸 | 动态尺寸 |
| --- | --- | --- |
| 大小确定时机 | 编译期 | 运行期 |
| 内存 | 栈（或内联在对象里） | 堆 |
| 速度 | 快，可向量化 | 有分配开销 |
| 适用 | 3×3、4×4、三维向量 | 图像、点云、优化的海森矩阵 |

原则：**小于等于 4 维用固定尺寸，大小依赖运行时的用动态尺寸**。

### 2.2 初始化与元素访问

#### 2.2.1 逗号初始化

```cpp
Eigen::Matrix<float, 2, 3> matrix_23;
matrix_23 << 1, 2, 3,
             4, 5, 6;          // 按行填充：先第一行，再第二行

Eigen::Vector3d v_3d;
v_3d << 3, 2, 1;               // 列向量按顺序填
```

逗号初始化等价于逐个赋值：

```cpp
matrix_23(0,0) = 1;  matrix_23(0,1) = 2;  matrix_23(0,2) = 3;
matrix_23(1,0) = 4;  matrix_23(1,1) = 5;  matrix_23(1,2) = 6;
```

#### 2.2.2 特殊矩阵

```cpp
Eigen::Matrix3d I  = Eigen::Matrix3d::Identity();   // 单位阵
Eigen::Matrix3d Z  = Eigen::Matrix3d::Zero();       // 零矩阵
Eigen::Matrix3d R  = Eigen::Matrix3d::Random();     // [-1,1] 均匀随机
Eigen::Matrix3d C  = Eigen::Matrix3d::Constant(3.0);// 全 3
Eigen::MatrixXd D  = Eigen::MatrixXd::Random(50, 50);// 动态尺寸随机

matrix_33.setZero();        // 原地置零
matrix_33.setIdentity();    // 原地单位化
```

#### 2.2.3 索引与分量

矩阵用 `(行, 列)`，**下标从 0 开始**：

```cpp
double a = matrix_23(1, 2);    // 第 2 行第 3 列
matrix_23(0, 0) = 9;           // 可读可写
```

向量既可用 `[]`，也可用分量名：

```cpp
Eigen::Vector3d v(1, 0, 0);
v[0] = 5;          // 下标访问
v.x() = 6;         // 分量访问，x()/y()/z() 返回引用，可读可写
double y = v.y();
```

> 源码注释里的 `v[0] <==> v.x()` 是“等价关系”的记号，**不是合法 C++**。真写代码时二选一。

#### 2.2.4 块操作（后面第 5 讲会大量用到）

```cpp
Eigen::Vector6d p;
p.head<3>() = pointWorld;        // 前 3 维
p.tail<3>() = color;             // 后 3 维
p.segment<3>(0);                 // 从下标 0 起取 3 维
p.head(3);                       // 也可传运行时长度

Eigen::Matrix4d M;
M.block<3,3>(0,0);               // 从 (0,0) 起取 3×3
M.topLeftCorner<3,3>();
M.row(0);  M.col(3);
M.bottomRows<1>();
```

| 写法 | 含义 |
| --- | --- |
| `head<n>()` | 前 n 个元素 |
| `tail<n>()` | 后 n 个元素 |
| `segment<n>(i)` | 从下标 i 起 n 个 |
| `block<p,q>(i,j)` | 从 (i, j) 起 p×q 子块 |
| `topLeftCorner<p,q>()` | 左上角子块 |
| `row(i)` / `col(j)` | 整行 / 整列 |

#### 2.2.5 类型转换 `cast`

Eigen 不会对不同标量类型的矩阵做隐式转换，需要显式 `cast`：

```cpp
Eigen::Matrix<float, 2, 3> matrix_23;
Eigen::Vector3d v_3d;

// 错误：float 矩阵 * double 向量，编译不过
// Eigen::Matrix<double, 2, 1> bad = matrix_23 * v_3d;

// 正确：先把 float 转成 double
Eigen::Matrix<double, 2, 1> result = matrix_23.cast<double>() * v_3d;
```

```cpp
matrix.cast<float>();      // 元素类型转 float
matrix.cast<int>();        // 转 int（会截断）
```

#### 2.2.6 输出与精度

```cpp
std::cout << matrix_23 << std::endl;   // Eigen 重载了 operator<<
std::cout << v.transpose() << std::endl; // 列向量转行向量，打印成一行

std::cout.precision(3);                // 总有效数字 3 位，不是小数点后 3 位
std::cout << std::fixed << std::setprecision(3);  // 固定小数位（需 <iomanip>）
```

`endl` 换行并刷新缓冲区。调试大矩阵时，`cout << M << endl;` 配合 `precision` 更便于对齐查看；默认 6 位有效数字在矩阵较大时不容易对齐。

### 2.3 基本运算

#### 2.3.1 四则运算与矩阵乘法

```cpp
A + B;  A - B;         // 逐元素，要求同尺寸
A * 2.0;  2.0 * A;     // 数乘
A / 2.0;               // 数除
A * B;                 // 矩阵乘法：A.cols() == B.rows()
A.transpose() * B;     // 结合顺序
```

**维度要求**： $2\times3$ 乘 $3\times1$ 得到 $2\times1$； $2\times3$ 乘 $2\times1$ 会直接编译报错。

```cpp
Eigen::Matrix<double, 2, 1> result = matrix_23.cast<double>() * v_3d; // 2×3 · 3×1 = 2×1
```

> 向量默认是**列向量**。标量 vᵀv 可写 `v.transpose() * v` 或 `v.squaredNorm()`；矩阵 vvᵀ 可写 `v * v.transpose()`。

#### 2.3.2 归约与统计

```cpp
matrix_33.transpose();     // 转置（返回表达式，不修改原矩阵）
matrix_33.sum();           // 所有元素之和
matrix_33.trace();         // 迹 = 对角线元素之和
matrix_33.mean();          // 平均值
matrix_33.minCoeff();      // 最小值
matrix_33.maxCoeff();      // 最大值
matrix_33.norm();          // Frobenius 范数
matrix_33.squaredNorm();   // 范数平方
v.normalize();             // 原地单位化
v.normalized();            // 返回单位化副本
```

#### 2.3.3 逆、行列式、转置

```cpp
matrix_33.inverse();       // 逆矩阵，要求可逆
matrix_33.determinant();   // 行列式
matrix_33.adjoint();       // 共轭转置（实矩阵 = 转置）
```

> **术语差异**：Eigen 的 `adjoint()` 对应线性代数中的 **adjoint / conjugate transpose**，实矩阵下即转置；中文教材中的“伴随矩阵”通常指 **adjugate**（代数余子式转置），二者不同。adjugate 可由 `inverse() * determinant()` 得到。

#### 2.3.4 逐元素运算

```cpp
A.cwiseProduct(B);     // 逐元素乘（Hadamard 积），不是矩阵乘
A.cwiseAbs();          // 逐元素绝对值
A.cwiseSqrt();         // 逐元素开方
A.array() * B.array(); // 转成 Array 后可用 + - * / 做逐元素运算
A.cwiseMax(0.0);       // 逐元素截断：小于 0 的置 0
```

> `*` 是矩阵乘；想做逐元素乘，要么 `cwiseProduct`，要么转 `array()`。这是 Eigen 中常见的混淆点。

### 2.4 线性代数求解

#### 2.4.1 特征值与特征向量

对称矩阵用 `SelfAdjointEigenSolver`：

```cpp
Eigen::SelfAdjointEigenSolver<Eigen::Matrix3d> eigen_solver(
    matrix_33.transpose() * matrix_33);   // 构造即求解

std::cout << "eigenvalues:\n"  << eigen_solver.eigenvalues()  << std::endl;
std::cout << "eigenvectors:\n" << eigen_solver.eigenvectors() << std::endl;
```

- 模板参数是**矩阵类型**，构造参数是**要求解的矩阵**。
- `eigenvalues()` 返回 `Vector3d`，**按升序**排列。
- `eigenvectors()` 返回 `Matrix3d`，**每一列**是一个特征向量，第 $i$ 列对应第 $i$ 个特征值。
- `matrix_33.transpose() * matrix_33` 一定是半正定对称阵，保证能对角化。

非对称矩阵：

```cpp
Eigen::EigenSolver<Eigen::Matrix3d> es(A);   // 一般实矩阵，特征值可能为复数
es.eigenvalues();                            // 复数向量
es.eigenvectors();
```

#### 2.4.2 解线性方程组 Ax=b

```cpp
// 方法 1：直接求逆——写法直观，但最慢、数值稳定性较差，适合小矩阵演示
Eigen::Matrix<double, N, 1> x = matrix_NN.inverse() * v_Nd;

// 方法 2：QR 分解——稳定、通用（书中采用）
x = matrix_NN.colPivHouseholderQr().solve(v_Nd);

// 方法 3：Cholesky——仅限对称正定，最快
x = matrix_NN.llt().solve(v_Nd);

// 方法 4：LDLT——对称（半）正定，比 LLT 更稳
x = matrix_NN.ldlt().solve(v_Nd);

// 方法 5：SVD——最稳，可处理秩亏/病态，代价最高
x = matrix_NN.bdcSvd(Eigen::ComputeThinU | Eigen::ComputeThinV).solve(v_Nd);
```

| 分解 | 适用条件 | 复杂度 | 适用场景 |
| --- | --- | --- | --- |
| `inverse()` | 无 | O(n³)，常数大 | 仅作演示 |
| `llt()` | 对称正定 | 最快 | 正态方程、信息矩阵 |
| `ldlt()` | 对称半正定 | 快 | 优化中的 H 矩阵 |
| `colPivHouseholderQr()` | 任意方阵/超定 | 中等 | 通用 |
| `fullPivLu()` | 任意 | 中等 | 需要秩判断时 |
| `bdcSvd()` | 任意，含秩亏 | 最慢 | 病态、最小二乘 |

> 数值线性代数中通常通过分解求解，不显式求逆：`solve()` 内部完成分解，`inverse()` 既慢又会放大误差。只有确实需要显式逆矩阵时才使用 `inverse()`。

#### 2.4.3 计时

书中用 `clock()` 测 CPU 时间：

```cpp
#include <ctime>

clock_t t0 = clock();
x = matrix_NN.inverse() * v_Nd;
double ms = 1000.0 * (clock() - t0) / CLOCKS_PER_SEC;
std::cout << "inverse: " << ms << " ms" << std::endl;
```

第 5 讲改用 `std::chrono` 测**墙钟时间**，更适合包含 I/O、等待的代码：

```cpp
#include <chrono>

auto t1 = std::chrono::steady_clock::now();
// ... 被测代码 ...
auto t2 = std::chrono::steady_clock::now();
std::chrono::duration<double> dt = t2 - t1;     // 秒
std::cout << dt.count() << " s" << std::endl;
```

| 方式 | 度量 | 适用 |
| --- | --- | --- |
| `clock()` | 进程 CPU 时间 | 纯计算、单线程 |
| `steady_clock` | 单调墙钟 | 图像遍历、I/O、端到端 |
| `system_clock` | 系统时间 | 打时间戳；会被 NTP 调整，不用于测耗时 |

### 2.5 几何模块：旋转的四种表示

第 3 讲的核心是“同一个旋转的四种写法”，以及它们之间的互转。**四种表示描述的是同一个 SO(3) 元素**，只是存储方式不同。

| 表示 | 类型 | 自由度 | 优点 | 缺点 |
| --- | --- | --- | --- | --- |
| 旋转矩阵 | `Matrix3d` | 9 存 3 用 | 直接做乘法、复合 | 有正交约束，不能直接优化 |
| 旋转向量 / 角轴 | `AngleAxisd` | 3 | 紧凑、几何直观 | 接近 2π 时有周期性问题 |
| 欧拉角 | `Vector3d` | 3 | 人最易读 | 万向锁、依赖旋转顺序 |
| 四元数 | `Quaterniond` | 4 存 3 用 | 无奇异、插值好 | 有单位约束、q 与 −q 双覆盖 |

#### 2.5.1 旋转向量 `AngleAxisd`

```cpp
#include <Eigen/Geometry>

// 绕 Z 轴旋转 45°：第一个参数是角（弧度），第二个是单位轴
Eigen::AngleAxisd rotation_vector(M_PI / 4, Eigen::Vector3d(0, 0, 1));

rotation_vector.angle();          // 旋转角
rotation_vector.axis();           // 旋转轴（单位向量）
rotation_vector.toRotationMatrix(); // → Matrix3d，罗德里格斯公式
rotation_vector.matrix();           // 同上，matrix() 是通用接口
```

`AngleAxis` 可以直接旋转向量：

```cpp
Eigen::Vector3d v(1, 0, 0);
Eigen::Vector3d v_rotated = rotation_vector * v;   // R * v
```

> `AngleAxisd` 内部不是 `Matrix3d`，但它重载了 `operator*` 并提供了到矩阵的转换，所以能像矩阵一样用。

#### 2.5.2 旋转矩阵与欧拉角

```cpp
Eigen::Matrix3d rotation_matrix = Eigen::Matrix3d::Identity(); // 无旋转
rotation_matrix = rotation_vector.toRotationMatrix();

Eigen::Vector3d euler_angles = rotation_matrix.eulerAngles(2, 1, 0); // ZYX
std::cout << "yaw pitch roll = " << euler_angles.transpose() << std::endl;
```

`eulerAngles(a0, a1, a2)` 的参数是**旋转轴顺序**，`0/1/2` 分别代表 X/Y/Z：

- `(2,1,0)` → 先绕 Z，再绕 Y，最后绕 X，即 **yaw-pitch-roll**；
- 返回值 `[0]` 是绕 `a0` 轴的角度（yaw），`[1]` 是 pitch，`[2]` 是 roll；
- 单位弧度；pitch 的取值范围通常是 $[0,\pi]$，不是 $[-\pi/2,\pi/2]$。

> **欧拉角主要用于展示**：同一旋转在不同顺序下数值不同，且存在万向锁。SLAM 内部通常使用矩阵、四元数或李代数，界面显示时再转欧拉角。

#### 2.5.3 四元数 `Quaterniond`

```cpp
Eigen::Quaterniond q1(rotation_vector);   // 从角轴构造
Eigen::Quaterniond q2(rotation_matrix);   // 从旋转矩阵构造
Eigen::Quaterniond q3(w, x, y, z);        // 从四个系数构造：实部在前！

q.coeffs();          // Vector4d，顺序 (x, y, z, w)，实部 w 在最后
q.w(); q.x(); q.y(); q.z();   // 分量访问
q.normalize();       // 原地单位化（从系数构造后通常需要）
q.normalized();      // 返回单位化副本
q.conjugate();       // 共轭
q.inverse();         // 逆（单位四元数时等于共轭）
q.toRotationMatrix();// → Matrix3d
q.slerp(t, other);   // 球面线性插值，t∈[0,1]
q * v;               // 旋转向量，数学上等价于 q v q^{-1}
q1 * q2;             // 旋转复合
```

> **两处顺序差异**：
> 1. 构造函数是 `Quaterniond(w, x, y, z)`，**实部在前**；`coeffs()` 返回的是 `(x, y, z, w)`，**实部在最后**。
> 2. TUM 的 `pose.txt` 存的是 `tx ty tz qx qy qz qw`，读入时对应写法为 `Quaterniond(qw, qx, qy, qz)`，见第 6 讲。

#### 2.5.4 欧氏变换 `Isometry3d`

`Isometry3d` 表示“旋转 + 平移”的刚体变换，内部是 `Matrix3d R` + `Vector3d t`，对外可导出 $4\times4$ 齐次矩阵：

```cpp
Eigen::Isometry3d T = Eigen::Isometry3d::Identity();  // 单位变换

T.rotate(rotation_vector);              // T = T * R，右乘叠加旋转
T.pretranslate(Eigen::Vector3d(1,3,4)); // T = T * Translation(t)，局部系平移
```

| 成员 | 作用 | 语义 |
| --- | --- | --- |
| `T.rotation()` | 返回内部旋转矩阵引用 | 可读可写，赋值会**覆盖**旋转 |
| `T.translation()` | 返回内部平移向量引用 | 可读可写 |
| `T.matrix()` | 返回 4×4 齐次矩阵 | 用于打印/传给其他库 |
| `T.rotate(R)` | 右乘旋转 | `T = T * R` |
| `T.pretranslate(t)` | 右乘平移 | `T = T * Translation(t)`，即 t ← t + R·t_local |
| `T.inverse()` | 逆变换 | T⁻¹ |
| `T * v` | 变换三维点 | R v + t |
| `T * T2` | 变换复合 | 先 `T2` 后 `T` |

```cpp
Eigen::Vector3d v_transformed = T * v;   // 等价于 R * v + t
```

> **`rotate` / `pretranslate` 与 `rotation()` / `translation()` 的区别**：前者是“在当前位姿上叠加”，后者是“直接覆盖内部存储”。源码注释中也说明了这一点：`T.rotation() = R_new;` 会丢掉旧旋转，而 `T.rotate(R_new);` 是乘上去。

其他变换类型：

| 类型 | 含义 | 自由度 |
| --- | --- | --- |
| `Isometry3d` | 欧氏变换（旋转+平移） | 6 |
| `Affine3d` | 仿射（+缩放/剪切） | 12 |
| `Projective3d` | 射影变换 | 15 |

### 2.6 坐标变换的完整链路

一个点从相机系到世界系：

$$
p_w = T_{wc}\, p_c = R_{wc}\, p_c + t_{wc}
$$

```cpp
Eigen::Vector3d p_c(X, Y, Z);          // 相机系
Eigen::Isometry3d T_wc = Eigen::Isometry3d::Identity();
T_wc.rotate(R_wc);
T_wc.pretranslate(t_wc);
Eigen::Vector3d p_w = T_wc * p_c;       // 世界系
```

在 SLAM 里， $T_{wc}$ 与 $T_{cw}$ 互为逆，混用会让轨迹整体反向。常见约定：

- $T_{cw}$：世界 → 相机，把世界点投到图像；
- $T_{wc}$：相机 → 世界，把相机系点云拼到地图。

### 2.7 Eigen 常见错误

| 现象 | 原因 | 解决 |
| --- | --- | --- |
| 编译报一大串模板错误 | 类型/维度不匹配 | 从第一个 `error:` 开始，检查 `float` vs `double`、`2×3` vs `3×2` |
| `YOU_MIXED_MATRICES_OF_DIFFERENT_SIZES` | 矩阵乘法维度不对 | 写清 `A.cols() == B.rows()` |
| 运行时断言 `eigen_assert` | 访问越界、求逆奇异 | Debug 下断言更严格；检查下标与可逆性 |
| 结果全是 0 / 未初始化 | 只声明没赋值 | `setZero()` / `Identity()` / 逗号初始化 |
| `q.coeffs()` 顺序记反 | 把 `(x,y,z,w)` 当成 `(w,x,y,z)` | 构造 `Quaterniond(w,x,y,z)`，读取 `coeffs()` 是 `(x,y,z,w)` |
| `adjoint()` 当伴随矩阵 | 术语混淆 | 它是共轭转置 |
| 把逐元素乘写成 `A * B` | `*` 是矩阵乘 | 用 `cwiseProduct` 或 `array()` |
| 用 `==` 比较浮点 | 浮点误差 | 用 `(a-b).norm() < 1e-6` |
| 结构体里有 Eigen 固定尺寸成员 | 对齐问题 | 加 `EIGEN_MAKE_ALIGNED_OPERATOR_NEW`，或用 `aligned_allocator` |

---

## 三、第 4 讲：Sophus 与李群 / 李代数

Eigen 能表达旋转和位姿，但**不能直接对旋转矩阵做加法**： $R+\delta R$ 不再正交。优化时需要“在群元素上叠加一个小扰动”，于是引入李群 / 李代数。Sophus 在 Eigen 之上封装了 $SO(3)$ 与 $SE(3)$ 的群结构、指数/对数映射和 hat/vee 算子。

### 3.1 头文件与版本

```cpp
#include <sophus/so3.hpp>   // SO3d
#include <sophus/se3.hpp>   // SE3d
```

| 版本 | 头文件 | 类名 | 说明 |
| --- | --- | --- | --- |
| 新版（模板） | `sophus/so3.hpp`、`sophus/se3.hpp` | `Sophus::SO3d`、`Sophus::SE3d` | 本仓库使用 1.24.6，**要求 C++17** |
| 旧版（非模板） | `sophus/so3.h`、`sophus/se3.h` | `Sophus::SO3`、`Sophus::SE3` | 网上老代码常见，和新版不兼容 |

CMake 链接用导入目标 `Sophus::Sophus`；只写 `include_directories` 在 1.22+ 上拿不到路径。

### 3.2 SO(3) 的构造

```cpp
Eigen::Matrix3d R = Eigen::AngleAxisd(M_PI / 2,
                                      Eigen::Vector3d(0, 0, 1)).toRotationMatrix();

Sophus::SO3d SO3_R(R);                                            // 旋转矩阵
Sophus::SO3d SO3_v = Sophus::SO3d::exp(Eigen::Vector3d(0,0,M_PI/2)); // 李代数 exp
Eigen::Quaterniond q(R);
Sophus::SO3d SO3_q(q);                                            // 四元数
```

三种写法得到**同一个旋转**（绕 Z 轴 90°）：

```text
2.22045e-16          -1           0
          1 2.22045e-16           0
          0           0           1
```

`2.22e-16` 是 $\cos 90^\circ$ 的浮点误差，等于 `double` 机器精度 $2^{-52}$，并非计算错误；浮点矩阵比较通常使用容差。

| 构造方式 | 数学含义 | 接口 |
| --- | --- | --- |
| 旋转矩阵 | 直接包装群元素 | `SO3d(R)` |
| 旋转向量 | 指数映射 exp(φ^) | `SO3d::exp(phi)` |
| 四元数 | 单位四元数 → 旋转 | `SO3d(q)` |

### 3.3 SO(3) 常用成员

```cpp
SO3d.matrix();              // → Matrix3d
SO3d.unit_quaternion();     // → Quaterniond
SO3d.log();                 // → Vector3d，李代数
SO3d.inverse();             // → SO3d，逆旋转
SO3d * SO3d;                // 旋转复合
SO3d * Vector3d;            // 旋转向量，等价于 R * v
SO3d.Adj();                 // → Matrix3d，伴随（SO(3) 里就是 R 本身）
```

### 3.4 `log` / `hat` / `vee`

```cpp
Eigen::Vector3d so3 = SO3_R.log();
std::cout << "so3 = " << so3.transpose() << std::endl;

std::cout << Sophus::SO3d::hat(so3) << std::endl;                  // 向量 → 反对称矩阵
std::cout << Sophus::SO3d::vee(Sophus::SO3d::hat(so3)).transpose() << std::endl; // 再变回来
```

数学定义：

$$
\phi = \begin{bmatrix}\phi_1\\\phi_2\\\phi_3\end{bmatrix},\qquad
\phi^\wedge = \begin{bmatrix}
0 & -\phi_3 & \phi_2\\
\phi_3 & 0 & -\phi_1\\
-\phi_2 & \phi_1 & 0
\end{bmatrix}
$$

性质： $\phi^\wedge v = \phi \times v$。可以用一行验证：

```cpp
Eigen::Vector3d a(1,2,3), b(4,5,6);
std::cout << (Sophus::SO3d::hat(a) * b - a.cross(b)).norm() << std::endl; // ≈ 0
```

`log()` 与 `exp()` 的关系：

$$
\exp(\phi^\wedge) = R,\qquad \log(R) = \phi
$$

其中 $\Vert \phi \Vert = \theta \in [0,\pi]$ 是转角， $\phi/\Vert \phi \Vert$ 是转轴。实现上：

$$
\theta = \arccos\!\left(\frac{\mathop{\mathrm{tr}}\nolimits(R)-1}{2}\right),\qquad
\phi = \frac{\theta}{2\sin\theta}\left(R-R^\top\right)^\vee
$$

> `log()` 返回的向量模长就是转角，方向是转轴；它和 `AngleAxisd` 的“角 + 轴”是同一信息的两种打包方式，但 `log` 把轴乘进了角里。

### 3.5 SO(3) 的扰动更新

```cpp
Eigen::Vector3d update_so3(1e-4, 0, 0);                 // 绕 X 轴的微旋转
Sophus::SO3d SO3_updated = Sophus::SO3d::exp(update_so3) * SO3_R;
```

$$
R_{\text{new}} = \exp(\delta\phi^\wedge)\, R \approx (I + \delta\phi^\wedge) R
$$

| 写法 | 名称 | 扰动所在坐标系 |
| --- | --- | --- |
| exp(δφ^) R | 左乘 / 左扰动 | 参考系（world / 父系） |
| R exp(δφ^) | 右乘 / 右扰动 | 自身系（body / 子系） |

示例用左乘。**优化器采用的左/右扰动需要与雅可比推导一致**；不一致时迭代可能发散或收敛到错误结果。

### 3.6 SE(3) 的构造

```cpp
Eigen::Vector3d t(1, 0, 0);
Sophus::SE3d SE3_Rt(R, t);    // 从 R, t
Sophus::SE3d SE3_qt(q, t);    // 从 q, t
Sophus::SE3d SE3_so3(Sophus::SO3d(R), t); // 从 SO3, t

SE3_Rt.matrix();              // → Matrix4d 齐次矩阵
SE3_Rt.rotationMatrix();      // → Matrix3d
SE3_Rt.translation();         // → Vector3d
SE3_Rt.so3();                 // → SO3d
SE3_Rt.unit_quaternion();     // → Quaterniond
SE3_Rt.inverse();             // → SE3d
SE3_Rt * Eigen::Vector3d;     // → R*p + t
SE3_Rt * SE3_Rt2;             // 位姿复合
```

$$
T = \begin{bmatrix} R & t \\ 0 & 1 \end{bmatrix}
$$

### 3.7 SE(3) 的 `log`、`hat`、`vee`

```cpp
typedef Eigen::Matrix<double, 6, 1> Vector6d;
Vector6d se3 = SE3_Rt.log();

std::cout << "se3 = " << se3.transpose() << std::endl;
std::cout << Sophus::SE3d::hat(se3) << std::endl;
std::cout << Sophus::SE3d::vee(Sophus::SE3d::hat(se3)).transpose() << std::endl;
```

**排列顺序为 (ρ, φ)，前三维平移、后三维旋转**；部分库/论文使用相反的 (φ, ρ)。

$$
\xi = \begin{bmatrix}\rho\\\phi\end{bmatrix},\qquad
\xi^\wedge = \begin{bmatrix}\phi^\wedge & \rho\\ 0 & 0\end{bmatrix}\in\mathbb{R}^{4\times4}
$$

本讲实测的数值例子（ $R$ 为绕 Z 轴 90°， $t=(1,0,0)$）：

```text
se3 =  0.785398 -0.785398         0         0         0    1.5708
```

**ρ ≠ t。** 指数/对数映射中的平移分量要经过左雅可比 $J$ 的变换：

$$
T = \exp(\xi^\wedge) = \begin{bmatrix}
\exp(\phi^\wedge) & J\rho\\
0 & 1
\end{bmatrix},\qquad
J = I + \frac{1-\cos\theta}{\theta^2}\phi^\wedge + \frac{\theta-\sin\theta}{\theta^3}(\phi^\wedge)^2
$$

$$
\log(T) = \begin{bmatrix}\rho\\\phi\end{bmatrix}
= \begin{bmatrix}J^{-1}t\\ \log(R)\end{bmatrix}
$$

所以 `se3.head<3>()` 是“李代数里的平移”，不是位姿里的 `t`。只有 $\phi \to 0$ 时 $J \to I$，二者才近似相等。这一点在第 4 讲的数值例子里专门验证过： $J^{-1}(1,0,0)^\top = (0.7854,-0.7854,0)^\top$。

### 3.8 SE(3) 的扰动更新

```cpp
Vector6d update_se3;
update_se3.setZero();
update_se3(0, 0) = 1e-4;                                  // 沿 X 的微小平移
Sophus::SE3d SE3_updated = Sophus::SE3d::exp(update_se3) * SE3_Rt;
```

$$
T_{\text{new}} = \exp(\delta\xi^\wedge)\,T
$$

当 $\phi=0$ 时 $J=I$，指数映射退化为：

$$
\exp(\delta\xi^\wedge) = \begin{bmatrix}I & \delta\rho\\0&1\end{bmatrix}
$$

左乘后的效果就是把 $\delta\rho$ 直接加到 $t$ 上：

```text
SE3 updated =
2.22045e-16          -1           0      1.0001
          1 2.22045e-16           0           0
          0           0           1           0
          0           0           0           1
```

如果 $\phi\ne 0$， $\delta\rho$ 与 $\delta\phi$ 会通过 $J$ 耦合，不能分开理解。

### 3.9 伴随与雅可比（点到为止）

`SE3d::Adj()` 返回 $6\times6$ 伴随矩阵，用于把“左扰动”和“右扰动”互相换算，也用于协方差传播：

$$
\mathop{\mathrm{Ad}}\nolimits_T = \begin{bmatrix} R & t^\wedge R\\ 0 & R\end{bmatrix}
$$

对空间点 $p$ 求扰动导数时（ $\xi=(\rho,\phi)$ 顺序）：

| 扰动方式 | 变换 | 对 ξ 的雅可比 |
| --- | --- | --- |
| 左扰动 T′ = exp(δξ^) T | p′ ≈ p + δξ^ p | [I, −p^]（p = T p₀） |
| 右扰动 T′ = T exp(δξ^) | p′ ≈ T(p₀ + δξ^ p₀) | [R, −R p₀^] |

第 4 讲里 BCH 公式的作用是给出“两个群元素相乘 ≈ 李代数相加 + 一阶修正”，从而把非线性问题局部线性化。结论是：**位姿更新通常写作 `exp(δξ) * T` 或 `T * exp(δξ)`，而不是 `T + δT`。**

### 3.10 Sophus 与 Eigen 的分工

| 需求 | 用什么 | 示例 |
| --- | --- | --- |
| 存矩阵、算逆/特征值 | Eigen | `Matrix3d`、`SelfAdjointEigenSolver` |
| 表示“旋转”并做复合 | Eigen `AngleAxisd` / `Quaterniond` / `Matrix3d` | 第 3 讲 |
| 表示“位姿” | Eigen `Isometry3d` | `T * v` |
| 需要李代数、指数/对数、扰动 | Sophus | `SO3d::exp`、`SE3d::log` |
| 需要给优化器传参数 | Sophus → Eigen | `T.matrix()`、`se3` 向量 |

互转几乎是零成本的：

```cpp
Sophus::SO3d so3(R);          // Eigen → Sophus
Eigen::Matrix3d R2 = so3.matrix();  // Sophus → Eigen

Sophus::SE3d se3(R, t);
Eigen::Matrix4d M = se3.matrix();
Eigen::Matrix3d R3 = se3.rotationMatrix();
Eigen::Vector3d t3 = se3.translation();
```

### 3.11 Sophus 常见错误

| 现象 | 原因 | 解决 |
| --- | --- | --- |
| `'Sophus/Sophus.hpp' file not found` | 新版是 `sophus/so3.hpp` | 改头文件，链接 `Sophus::Sophus` |
| `SO3` / `SE3` 未定义 | 用了旧版类名 | 新版是 `SO3d` / `SE3d` |
| `exp` 参数类型不对 | `SE3d::exp` 要 `Vector6d` | 使用 `Vector6d` |
| `se3.head<3>()` 和 `t` 对不上 | ρ = J⁻¹t ≠ t | 属于正常结果 |
| 更新后位姿异常 | 用了 `T + delta` 或左右扰动混用 | 使用 `exp(δξ) * T`，并检查雅可比 |
| `log()` 结果跳变 | 转角接近 π 时符号/分支 | 显示时用 `AngleAxis`/四元数，优化中通常避开跨 π |
| 编译报 C++ 标准错误 | Sophus 1.22+ 需要 C++17 | `set(CMAKE_CXX_STANDARD 17)` |
| `hat()` 结果维度不对 | `SO3d::hat` 返回 3×3，`SE3d::hat` 返回 4×4 | 按对象选接口 |

---
