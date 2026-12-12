# SLAM 常用函数速查

> 这是一份**按库归档、按讲递进**的 SLAM 函数速查笔记。第 1~6 讲用到的库依次是：工具链（g++ / CMake）→ Eigen / Pangolin → Sophus → OpenCV → Ceres / g2o。每个条目都尽量写清三件事：**函数签名、参数含义、在 SLAM 里什么时候用**。
>
> 代码与结论对应本仓库 `code/lecture_01_02` ~ `code/lecture_06` 的实际源码与运行结果。示例默认使用 `double` 精度（类型后缀 `d`），角度单位一律为**弧度**。
>
> 使用方式：按讲顺序适合初次阅读，按库查阅适合写代码时检索。每章末尾的「常见错误」和第九节的「跨库速查」用于定位问题。

**环境基线（本机实测）**

| 组件 | 版本 | 用途 | 首次出现 |
| --- | --- | --- | --- |
| Ubuntu | 24.04.4 LTS | 操作系统 | 第 1 讲 |
| g++ | 13.3.0 | 编译器，支持 C++17 | 第 1 讲 |
| CMake | 3.28.3 | 构建系统 | 第 2 讲 |
| Eigen | 3.4.0 | 矩阵、向量、几何 | 第 3 讲 |
| Pangolin | 0.9.6 | 三维可视化 | 第 3 讲 |
| Sophus | 1.24.6 | SO(3) / SE(3) 李群 | 第 4 讲 |
| OpenCV | 4.6.0 | 图像、双目、去畸变 | 第 5 讲 |
| Boost | 1.83.0 | `boost::format` 拼路径 | 第 5 讲 |
| Ceres | 2.2.0 | 非线性最小二乘 | 第 6 讲 |
| g2o | 20230806 | 图优化 | 第 6 讲 |

**符号约定**

| 记号 | 含义 |
| --- | --- |
| R | 3×3 旋转矩阵，R ∈ SO(3) |
| t | 三维平移向量 |
| T | 4×4 齐次变换矩阵，T ∈ SE(3) |
| φ | so(3) 三维旋转向量，模长是转角、方向是转轴 |
| ξ | se(3) 六维向量，Sophus 中顺序为 (ρ, φ)，**平移在前、旋转在后** |
| hat(·) | hat 算子：向量 → 反对称矩阵 |
| K | 相机内参矩阵 |
| (u, v) | 像素坐标，原点在左上角，u 向右、v 向下 |

---

## 模块索引

| 模块 | 内容 | 文件 |
| --- | --- | --- |
| 工具链与 CMake | g++、CMake、静态库、路径与常见错误 | [cmake.md](cmake.md) |
| Eigen 与 Sophus | 矩阵、几何、SO(3)/SE(3)、扰动更新 | [eigen.md](eigen.md) |
| 相机模型与 OpenCV | 针孔、畸变、`cv::Mat`、SGBM、RGB-D | [opencv.md](opencv.md) |
| Pangolin | 窗口、相机、绘制循环、点云显示 | [pangolin.md](pangolin.md) |
| Ceres 与 g2o | 残差、雅可比、求解器、曲线拟合 | [ceres-g2o.md](ceres-g2o.md) |

> 各模块保留原章节编号（如 2.x、3.x），便于和讲次对照；跨模块问题看下面的「跨库速查」。

---

## 九、跨库速查

### 9.1 常用对象转换

| 从 | 到 | 写法 |
| --- | --- | --- |
| `Eigen::Matrix3d` | `Sophus::SO3d` | `Sophus::SO3d so3(R);` |
| `Sophus::SO3d` | `Eigen::Matrix3d` | `so3.matrix();` |
| `Eigen::Quaterniond` | `Sophus::SO3d` | `Sophus::SO3d so3(q);` |
| `Eigen::AngleAxisd` | `Eigen::Matrix3d` | `aa.toRotationMatrix();` |
| `Eigen::Matrix3d` | `Eigen::Quaterniond` | `Eigen::Quaterniond q(R);` |
| `Eigen::Quaterniond` | `Eigen::Matrix3d` | `q.toRotationMatrix();` |
| `Sophus::SE3d` | `Eigen::Matrix4d` | `T.matrix();` |
| `Sophus::SE3d` | `Eigen::Matrix3d` + `Vector3d` | `T.rotationMatrix()`, `T.translation()` |
| `Eigen::Matrix3d` + `Vector3d` | `Sophus::SE3d` | `Sophus::SE3d(R, t);` |
| `Sophus::SO3d` | `Eigen::Vector3d`（李代数） | `so3.log();` |
| `Eigen::Vector3d`（李代数） | `Sophus::SO3d` | `Sophus::SO3d::exp(phi);` |
| `Eigen::Matrix3d`（旋转） | `cv::Mat`（3×3 内参/旋转） | 逐元素赋值，或 `cv::Mat(3,3,CV_64F)` 后拷贝 |
| `cv::Mat` `rvec` | `Eigen::Matrix3d` | `cv::Rodrigues(rvec, R);` |
| `Eigen::Matrix3d` | `cv::Mat` `rvec` | `cv::Rodrigues(R, rvec);` |
| `Eigen::Vector3d` | `cv::Point3f` | `cv::Point3f(p.x(), p.y(), p.z());` |
| `cv::Point3f` | `Eigen::Vector3d` | `Eigen::Vector3d(p.x, p.y, p.z);` |
| `pangolin::OpenGlMatrix` | `Eigen::Matrix4d` | 按 `m[j*4+i]` 逐元素展开（列主序） |

Eigen ↔ `cv::Mat` 的一个常用写法：

```cpp
cv::Mat eigenToCv(const Eigen::Matrix3d &R) {
    cv::Mat m(3, 3, CV_64F);
    for (int i = 0; i < 3; ++i)
        for (int j = 0; j < 3; ++j)
            m.at<double>(i, j) = R(i, j);
    return m;
}
```

> `cv::Mat(R.data())` 不能可靠地包装 Eigen 内存：Eigen 默认列主序，OpenCV 行主序，两者的对齐与生命周期也不一致。

### 9.2 常数、单位与顺序

| 量 | 值 / 规则 | 说明 |
| --- | --- | --- |
| 角度单位 | 弧度 | `M_PI` 来自 `<cmath>`，POSIX 扩展 |
| 弧度 ↔ 角度 | `deg = rad * 180 / M_PI` | 显示用 |
| 视差定点因子 | 16 | SGBM 输出除以 16 |
| 深度单位 | 毫米（TUM） | 除以 1000 变米 |
| 双目基线 b | 0.573 m | 第 5 讲数据 |
| `numDisparities` | 16 的倍数 | SGBM 约束 |
| `blockSize` | 奇数 | SGBM 约束 |
| `Quaterniond` 构造 | `(w, x, y, z)` | 实部在前 |
| `coeffs()` | `(x, y, z, w)` | 实部在后 |
| TUM `pose.txt` | `tx ty tz qx qy qz qw` | 读入时 `qw=data[6]` |
| OpenCV 颜色 | BGR | `Scalar(B,G,R)` |
| 像素坐标 | 原点左上，u 右，v 下 | 与数学 y 向上相反 |
| `se(3)` 顺序 | (ρ, φ) | Sophus 平移在前 |
| 图像索引 | `mat(y, x)` | 先行后列，从 0 开始 |

### 9.3 API 总索引

#### 9.3.1 Eigen

| API | 作用 | 讲 |
| --- | --- | --- |
| `Matrix<Scalar,R,C>` | 矩阵模板 | 3 |
| `Vector3d` / `Matrix3d` / `MatrixXd` | 常用别名 | 3 |
| `<<` | 逗号初始化 | 3 |
| `Zero()` / `Identity()` / `Random()` / `Constant()` | 特殊矩阵 | 3 |
| `()` / `[]` / `.x()` `.y()` `.z()` | 元素访问 | 3 |
| `cast<T>()` | 标量类型转换 | 3 |
| `transpose()` | 转置 | 3 |
| `sum()` / `trace()` / `mean()` | 归约 | 3 |
| `inverse()` / `determinant()` / `adjoint()` | 逆/行列式/共轭转置 | 3 |
| `cwiseProduct()` / `array()` | 逐元素运算 | 3 |
| `norm()` / `normalized()` / `normalize()` | 范数与单位化 | 3 |
| `head<n>()` / `tail<n>()` / `segment<n>(i)` | 块操作 | 3 |
| `block<p,q>(i,j)` / `row()` / `col()` | 子块/行列 | 3 |
| `SelfAdjointEigenSolver` | 对称矩阵特征分解 | 3 |
| `EigenSolver` | 一般矩阵特征分解 | 3 |
| `colPivHouseholderQr().solve()` | QR 解方程 | 3 |
| `llt()` / `ldlt()` | Cholesky 解方程 | 3 |
| `bdcSvd().solve()` | SVD 解方程 | 3 |
| `AngleAxisd(angle, axis)` | 角轴 | 3 |
| `toRotationMatrix()` / `matrix()` | 角轴 → 矩阵 | 3 |
| `eulerAngles(a0,a1,a2)` | 矩阵 → 欧拉角 | 3 |
| `Quaterniond(...)` / `coeffs()` | 四元数 | 3 |
| `slerp()` / `conjugate()` / `inverse()` | 四元数运算 | 3 |
| `Isometry3d` / `rotate()` / `pretranslate()` | 刚体变换 | 3 |
| `T.rotation()` / `T.translation()` / `T.matrix()` | 位姿读写 | 3 |

#### 9.3.2 Sophus

| API | 作用 | 讲 |
| --- | --- | --- |
| `Sophus::SO3d(R)` / `(q)` | 构造旋转群元素 | 4 |
| `SO3d::exp(phi)` | 李代数 → 旋转 | 4 |
| `SO3d.log()` | 旋转 → 李代数 | 4 |
| `SO3d::hat(v)` / `SO3d::vee(M)` | 向量 ↔ 反对称矩阵 | 4 |
| `SO3d.matrix()` / `unit_quaternion()` | 导出矩阵/四元数 | 4 |
| `SO3d * SO3d` / `SO3d * Vector3d` | 复合/旋转向量 | 4 |
| `SE3d(R,t)` / `SE3d(q,t)` | 构造刚体位姿 | 4 |
| `SE3d::exp(xi)` / `SE3d.log()` | se(3) 指数/对数 | 4 |
| `SE3d::hat(xi)` / `SE3d::vee(M)` | se(3) 矩阵 ↔ 向量 | 4 |
| `SE3d.matrix()` / `rotationMatrix()` / `translation()` | 导出 | 4 |
| `SE3d * Vector3d` / `SE3d * SE3d` | 变换/复合 | 4 |
| `SE3d.inverse()` / `SE3d::Adj()` | 逆/伴随 | 4 |

#### 9.3.3 OpenCV

| API | 作用 | 讲 |
| --- | --- | --- |
| `cv::Mat(rows, cols, type)` | 创建图像 | 5 |
| `Mat::zeros` / `ones` / `eye` | 特殊矩阵 | 5 |
| `rows` / `cols` / `channels()` / `type()` / `step` | 元信息 | 5 |
| `imread(path, flags)` | 读图 | 5 |
| `imshow` / `waitKey` / `destroyAllWindows` | 显示与交互 | 5 |
| `imwrite(path, mat)` | 保存 | 5 |
| `at<T>(y,x)` | 像素访问（安全） | 5 |
| `ptr<T>(y)` | 行指针（快） | 5 |
| `data + step` | 裸指针访问 | 5 |
| `Rect(x,y,w,h)` | ROI | 5 |
| `clone()` / `copyTo()` | 深拷贝 | 5 |
| `setTo(value)` | 区域赋值 | 5 |
| `convertTo(dst,type,alpha,beta)` | 类型/尺度转换 | 5 |
| `cvtColor` | 颜色空间转换 | 5 |
| `resize` / `flip` / `transpose` | 几何变换 | 5 |
| `undistort` | 一行去畸变 | 5 |
| `initUndistortRectifyMap` + `remap` | 批量去畸变 | 5 |
| `getOptimalNewCameraMatrix` | 去畸变后新内参 | 5 |
| `projectPoints` | 3D → 像素 | 5 |
| `solvePnP` / `solvePnPRansac` | 2D-3D 位姿 | 5 |
| `Rodrigues` | 旋转向量 ↔ 矩阵 | 5 |
| `triangulatePoints` | 三角化 | 5 |
| `reprojectImageTo3D` | 视差 → 点云 | 5 |
| `StereoSGBM::create` / `compute` | 双目视差 | 5 |
| `circle` / `line` / `rectangle` / `putText` | 绘图 | 5 |

#### 9.3.4 Pangolin

| API | 作用 | 讲 |
| --- | --- | --- |
| `CreateWindowAndBind(name,w,h)` | 建窗口 | 3/5 |
| `ProjectionMatrix(w,h,fu,fv,u0,v0,zn,zf)` | 投影矩阵 | 3/5 |
| `ModelViewLookAt(...)` | 观察矩阵 | 3/5 |
| `OpenGlRenderState` | 相机状态 | 3/5 |
| `CreateDisplay().SetBounds(...).SetHandler(...)` | 视图与交互 | 3/5 |
| `Handler3D` | 鼠标旋转/缩放 | 3/5 |
| `ShouldQuit()` / `FinishFrame()` | 主循环 | 3/5 |
| `CreatePanel` / `Var<T>` | UI 面板 | 3 |
| `OpenGlMatrix` / `.m[16]` | 4×4 矩阵（列主序） | 3 |
| `glDrawColouredCube` / `glDrawAxis` | 内置绘制 | 3 |
| `glEnable` / `glClear` / `glBegin` / `glEnd` | OpenGL 状态与绘制 | 3/5 |

### 9.4 报错速查

| 报错/现象 | 阶段 | 根因 | 解决 |
| --- | --- | --- | --- |
| `opencv2/core/core.hpp: 没有那个文件` | 编译 | 没 `find_package(OpenCV)` 或缓存过期 | 补 `find_package`，`rm -rf build` |
| `Could NOT find OpenCV` | 配置 | 没装 `libopencv-dev` | `sudo apt install libopencv-dev` |
| `Could NOT find Pangolin` | 配置 | Pangolin 未装/未装到 `/usr/local` | 源码编译安装 |
| `Sophus/Sophus.hpp not found` | 编译 | 头文件名错/没链接 Sophus | 用 `sophus/so3.hpp`，链 `Sophus::Sophus` |
| `undefined reference to ...` | 链接 | 只加了 `-I` 没加 `-l` | 补链接库 |
| `YOU_MIXED_MATRICES_OF_DIFFERENT_SIZES` | 编译 | Eigen 维度不匹配 | 检查乘法两侧行列 |
| `eigen_assert` 失败 | 运行 | 越界/奇异矩阵 | 检查下标、可逆性，用分解替代求逆 |
| `imread` 返回空 | 运行 | 路径/工作目录错 | `pwd && ls`，用绝对路径 |
| 窗口“卡住” | 运行 | 等 `waitKey` | 到窗口按键 |
| `symbol lookup error ... snap` | 运行 | `GTK_PATH` 污染 | `unset GTK_PATH` |
| 点云深度差 16 倍 | 逻辑 | 视差没除 16 | `convertTo(...,1/16.0)` |
| 点云深度差 1000 倍 | 逻辑 | 深度毫米没换米 | 除以 `depthScale` |
| 点云颜色红蓝反 | 逻辑 | BGR/RGB | 打包时倒序，显示按 RGB |
| 点云多帧错位 | 逻辑 | 四元数顺序错 | `Quaterniond(qw,qx,qy,qz)` |
| 点云尺度对但形状怪 | 逻辑 | 内参错/深度对齐问题 | 核对 f_x, f_y, c_x, c_y 与数据集 |
| `请在有pose.txt的目录下运行` | 运行 | 工作目录不对 | `cd rgbd` 或用 `run.sh` |
| `Failed to load module canberra` | 运行 | 缺音频模块 | 无害，可忽略 |

### 9.5 讲次与内容对照

| 讲次 | 主要内容 | 对应工具 / 库 |
| --- | --- | --- |
| 第 1~2 讲 | 编译、CMake、静态库与路径约定 | g++、CMake |
| 第 3 讲 | 矩阵运算、旋转表示、刚体变换、三维显示 | Eigen、Pangolin |
| 第 4 讲 | SO(3)/SE(3)、指数/对数映射、扰动模型 | Sophus |
| 第 5 讲 | 相机模型、图像读写、去畸变、双目、RGB-D、点云显示 | OpenCV、Eigen、Sophus、Pangolin |
| 第 6 讲 | 状态估计、最小二乘、GN / LM、Ceres / g2o | Ceres、g2o |

---

## 十、总结

前六讲的主线可以压缩成一张图：

```text
第 1~2 讲  工具链        g++ / CMake           → 让代码能编译、能运行
第 3 讲    Eigen         矩阵 / 旋转 / 位姿     → 把几何量存下来、算出来
第 4 讲    Sophus        SO(3) / SE(3) / exp    → 让位姿能“加一个小量”并被优化
第 5 讲    OpenCV        图像 / 相机 / 双目     → 把三维世界压成二维，再还原回去
           Pangolin      点云 / 轨迹可视化      → 把结果看见
第 6 讲    Ceres / g2o   残差 / 雅可比 / 优化   → 让位姿和地图从数据里解出来
```

几个要点：

- **Eigen 负责“表示”，Sophus 负责“群结构”，OpenCV 负责“像素”，Pangolin 负责“显示”**。混用时通过 `matrix()` / `Rodrigues` / 逐元素拷贝转换。
- **旋转矩阵不能直接相加**，位姿更新通常写作 `exp(δξ) * T`；左/右扰动需要与雅可比一致。
- **相机模型的两组公式**：投影 $u=f_xX/Z+c_x$，反投影 $X=(u-c_x)Z/f_x$。畸变、双目、RGB-D 都围绕这两组公式展开。
- **单位与顺序差异**主要集中在：弧度、毫米/米、视差除以 16、四元数 `(w,x,y,z)` 与 `(x,y,z,w)`、BGR/RGB、`se(3)` 的 $(\rho,\phi)$。
- **相对路径相对当前工作目录**，`build/` 是目录名而非程序名。

**后续内容**：第 7 讲特征点法与视觉里程计，第 8 讲光流与直接法，第 9 讲后端与 BA。这些章节会继续使用本手册中的三部分内容：Eigen 的矩阵块操作、Sophus 的 `exp/log` 扰动更新，以及第 5 讲的投影/反投影公式；优化部分从第 6 讲的 Ceres / g2o 模块继续扩展。

> 参考源码：`code/lecture_01_02`、`code/lecture_03/{use_eigen,use_geometry,visualize_geometry}`、`code/lecture_04/use_sophus`、`code/lecture_05/{image_basics,stereo,rgbd}`、`code/lecture_06/{ceres_curve_fitting,g2o_curve_fitting}`。各讲的完整实践记录与问题处理过程见同级目录 `lecture_note/lecture_01_02` ~ `lecture_note/lecture_06`。
