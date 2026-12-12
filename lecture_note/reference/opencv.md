# 相机模型与 OpenCV

> 返回 [速查索引](README.md)。对应第 5 讲。

## 四、第 5 讲：相机模型与投影

第 5 讲把“三维点 ↔ 像素”这条链路打通。后面所有重投影误差、PnP、BA 都建立在这组公式上。

### 4.1 针孔模型

相机坐标系下一点 $P=(X,Y,Z)^\top$， $Z>0$：

$$
x = \frac{X}{Z},\qquad y = \frac{Y}{Z}
$$

经内参映射到像素：

$$
u = f_x x + c_x = f_x\frac{X}{Z} + c_x,\qquad
v = f_y y + c_y = f_y\frac{Y}{Z} + c_y
$$

矩阵形式：

$$
Z\begin{bmatrix}u\\v\\1\end{bmatrix}
= \begin{bmatrix}f_x&0&c_x\\0&f_y&c_y\\0&0&1\end{bmatrix}
\begin{bmatrix}X\\Y\\Z\end{bmatrix}
= K\begin{bmatrix}X\\Y\\Z\end{bmatrix}
$$

| 参数 | 含义 | 单位 |
| --- | --- | --- |
| f_x, f_y | 以像素为单位的焦距，f_x = f / d_x | 像素 |
| c_x, c_y | 主点（光轴与像平面交点） | 像素 |
| K | 内参矩阵，相机固有属性 | — |

> 内参标定一次即可；**外参** R, t（即 SE(3)）描述相机在世界中的位姿，每帧都变。这是内参与外参的主要区别。

### 4.2 反投影：像素 + 深度 → 三维点

$$
Z = d,\qquad
X = \frac{(u-c_x)Z}{f_x},\qquad
Y = \frac{(v-c_y)Z}{f_y}
$$

代码上通常先算归一化坐标，再乘深度：

```cpp
double x = (u - cx) / fx;
double y = (v - cy) / fy;
double Z = depth;          // 米
Eigen::Vector3d P(x * Z, y * Z, Z);
```

这正是第 5 讲双目和 RGB-D 共用的核心三行。

### 4.3 畸变模型

真实镜头不是理想针孔，常用 Brown-Conrady 模型（径向 + 切向）：

$$
x_{\text{dist}} = x(1 + k_1r^2 + k_2r^4 + k_3r^6) + 2p_1xy + p_2(r^2+2x^2)
$$

$$
y_{\text{dist}} = y(1 + k_1r^2 + k_2r^4 + k_3r^6) + p_1(r^2+2y^2) + 2p_2xy
$$

其中 $r^2=x^2+y^2$。

| 系数 | 名称 | 物理来源 | 典型表现 |
| --- | --- | --- | --- |
| k_1, k_2, k_3 | 径向畸变 | 透镜形状 | 桶形（向外鼓）/ 枕形（向内缩） |
| p_1, p_2 | 切向畸变 | 透镜与像平面不平行 | 图像轻微错切 |

本讲 `undistortImage.cpp` 只用了 $k_1,k_2,p_1,p_2$ 四项，没有 $k_3$。

### 4.4 为什么去畸变要“反向查表”

畸变公式是**正向**的：给定理想归一化坐标 $(x,y)$，算出它在畸变图上的位置 $(x_{\text{dist}},y_{\text{dist}})$。

但输入是畸变图、输出是去畸变图。如果遍历输入图，算出来的目标坐标是散乱的，需要插值、补洞；工程上反过来做：

```text
遍历输出图像素 (u,v)
  → 内参反算理想归一化坐标 (x,y)
  → 畸变公式算出它在输入图中的位置 (u_dist, v_dist)
  → 采样输入图该位置的灰度
  → 越界则置 0
```

这样输出图每个像素都有唯一来源，不需要补洞。完整代码见第 5 讲 `undistortImage.cpp`，OpenCV 版见 5.9 节。

### 4.5 双目：视差 → 深度

两个相机水平放置，基线 $b$，焦距 $f$，同一物点在左右图的横坐标差为视差 $d$。由相似三角形：

$$
\frac{Z-f}{Z} = \frac{b-d}{b}
\quad\Longrightarrow\quad
Z = \frac{fb}{d}
$$

- 视差越大 → 越近； $d=0$ → 无穷远。
- $f$ 用像素焦距（如 718.856）， $b$ 用米（如 0.573），得到的 $Z$ 单位是米。
- 视差图分辨率有限， $d$ 很小时深度对噪声极敏感（远距离精度差），这是双目测距的固有限制。

### 4.6 第 5 讲的三组内参

| 程序 | 图像尺寸 | f_x | f_y | c_x | c_y | 畸变 |
| --- | --- | --- | --- | --- | --- | --- |
| `undistortImage` | 752×480 | 458.654 | 457.296 | 367.215 | 248.375 | k_1, k_2, p_1, p_2 |
| `stereoVision` | 1241×376 | 718.856 | 718.856 | 607.1928 | 185.2157 | 无 |
| `joinMap` | 640×480 | 518.0 | 519.0 | 325.5 | 253.5 | 无 |

**主点接近但不等于图像中心**：752/2 = 376，而 $c_x=367.2$；640/2 = 320，而 $c_x=325.5$。这正是需要标定的原因，也是点云整体偏移时的主要检查项。

### 4.7 坐标系约定

| 坐标系 | 原点 | 轴方向 | 用途 |
| --- | --- | --- | --- |
| 图像/像素 | 左上角 | u 向右，v 向下 | `cv::Mat` 行列 |
| 相机 | 光心 | x 向右，y 向下，z 向前 | 投影、反投影 |
| 世界 | 任意 | 右手系 | 地图、轨迹 |

> **图像 v 轴向下**，数学中 y 轴向上；点云上下方向或欧拉角符号异常时，通常与这一差异有关。

---

## 五、第 5 讲：OpenCV 图像基础

OpenCV 的 C++ 接口较多，类型与内存语义也容易混淆。这一节按“**数据结构 → 读写 → 遍历 → 变换 → 几何**”的顺序整理，最后附一张常见错误表。

### 5.1 头文件、命名空间与版本

```cpp
#include <opencv2/opencv.hpp>          // 一把梭：core + imgproc + highgui + calib3d ...
// 或者按需包含，编译更快：
#include <opencv2/core/core.hpp>
#include <opencv2/highgui/highgui.hpp>
#include <opencv2/imgproc/imgproc.hpp>
#include <opencv2/calib3d/calib3d.hpp>

std::cout << CV_VERSION << std::endl;  // 4.6.0
```

- 所有类型在 `cv::` 命名空间：`cv::Mat`、`cv::imread`、`cv::Vec3b`。
- 小示例可以 `using namespace cv;`，但与 `using namespace Eigen;` 同时展开时，两者都有 `Matrix` 之类的名字，可能产生歧义。
- CMake 里用 `find_package(OpenCV REQUIRED)` + `${OpenCV_LIBS}`；手工编译用 `pkg-config --cflags --libs opencv4`。

### 5.2 `cv::Mat` 的内存模型

`cv::Mat` 由两部分组成：

```text
Mat 头部（栈上）                     数据块（堆上，引用计数）
┌───────────────┐                  ┌──────────────────────────┐
│ rows, cols    │                  │ B G R B G R ...          │
│ type, channels│ ─── data ──────► │ 一行 row0（step 字节）   │
│ step, data    │                  │ 一行 row1 ...            │
│ refcount ─────┼─────────────────►│                          │
└───────────────┘                  └──────────────────────────┘
```

关键成员：

| 成员 | 含义 |
| --- | --- |
| `rows` / `cols` | 行数（高）/ 列数（宽） |
| `channels()` | 通道数，灰度 1、彩色 3、带 alpha 4 |
| `type()` | 类型标志，如 `CV_8UC3` |
| `depth()` | 单通道元素类型，如 `CV_8U`、`CV_32F` |
| `step` | **一行占多少字节**（含行末 padding），不是列数 |
| `elemSize()` | 一个像素占多少字节（含所有通道） |
| `elemSize1()` | 一个通道占多少字节 |
| `total()` | 像素总数，`rows * cols`（不含通道） |
| `data` | 指向数据块首字节的 `uchar*` |
| `empty()` | 是否为空（未分配/读取失败） |
| `isContinuous()` | 行之间是否无 padding，可扁平遍历 |

常见类型常量：

| 常量 | 值 | 含义 |
| --- | --- | --- |
| `CV_8UC1` | 0 | 8 位无符号单通道（灰度图） |
| `CV_8UC3` | 16 | 8 位无符号三通道（BGR 彩色图） |
| `CV_16UC1` | 2 | 16 位无符号单通道（深度图，毫米） |
| `CV_16SC1` | 3 | 16 位有符号单通道（SGBM 原始视差） |
| `CV_32FC1` | 5 | 32 位浮点单通道（视差/深度，米） |
| `CV_64FC1` | 6 | 64 位浮点单通道（内参矩阵常用） |

> 命名规则 `CV_<位深><有符号/无符号/浮点>C<通道数>`。`type()` 的低 3 位是通道数减一，高位是 depth；使用宏比手写数值更清晰。

### 5.3 创建与初始化

```cpp
cv::Mat image;                                      // 空矩阵
cv::Mat a(rows, cols, CV_8UC3);                     // 分配但不初始化（内容是随机垃圾）
cv::Mat b = cv::Mat::zeros(rows, cols, CV_8UC1);    // 全 0
cv::Mat c = cv::Mat::ones(rows, cols, CV_32FC1);    // 全 1
cv::Mat I = cv::Mat::eye(3, 3, CV_64FC1);           // 单位阵
cv::Mat d(rows, cols, CV_8UC1, cv::Scalar(0));      // 用 Scalar 填充

cv::Mat color(rows, cols, CV_8UC3, cv::Scalar(255, 0, 0)); // 纯蓝（B=255,G=0,R=0）
```

> `cv::Scalar` 的顺序是 **B, G, R**（三通道时），第四个分量是 alpha。写 `Scalar(0,0,255)` 得到的是红色，不是蓝色。

从已有数据构造（不拷贝）：

```cpp
std::vector<unsigned char> buffer(rows * cols);
cv::Mat wrap(rows, cols, CV_8UC1, buffer.data());  // 包装外部内存，不拥有数据
```

### 5.4 读写、显示与保存

```cpp
cv::Mat image = cv::imread("./ubuntu.png");            // 默认按彩色读，BGR
cv::Mat gray  = cv::imread("./ubuntu.png", 0);         // 灰度
cv::Mat raw   = cv::imread("./depth/1.pgm", -1);       // 原样读，保留 16 位

if (image.empty()) {                                   // 通常需要检查
    std::cerr << "读取失败" << std::endl;
    return -1;
}

cv::imshow("image", image);        // 创建/复用名为 image 的窗口
cv::waitKey(0);                    // 阻塞，直到有按键；返回键码
cv::destroyAllWindows();           // 关闭所有窗口

cv::imwrite("out.png", image);     // 扩展名决定编码格式
```

`imread` 的 `flags`：

| 常量 | 值 | 行为 |
| --- | --- | --- |
| `cv::IMREAD_UNCHANGED` | -1 | 原样读，保留位深和 alpha；**读取 16 位深度图时使用该标志** |
| `cv::IMREAD_GRAYSCALE` | 0 | 转 8 位灰度 |
| `cv::IMREAD_COLOR` | 1 | 转 8 位 BGR 三通道（默认） |
| `cv::IMREAD_ANYDEPTH` | 2 | 保留 16/32 位深度，不降到 8 位；常与 `IMREAD_ANYCOLOR` 组合 |
| `cv::IMREAD_ANYCOLOR` | 4 | 保留通道数 |

| 函数 | 作用 | 备注 |
| --- | --- | --- |
| `imread(path, flags)` | 读图 | 失败返回空 `Mat`，不抛异常 |
| `imshow(win, mat)` | 显示 | 8 位图按原值；浮点图会映射到 [0,1] |
| `waitKey(delay)` | 等待按键 | `0` 无限等；`delay>0` 等毫秒；返回 -1 表示超时 |
| `destroyWindow(win)` / `destroyAllWindows()` | 关窗 | 不调用可能导致窗口残留 |
| `imwrite(path, mat)` | 保存 | 16 位 PNG 可存深度图 |
| `namedWindow(win, flag)` | 预创建窗口 | `WINDOW_AUTOSIZE` / `WINDOW_NORMAL` |

> **`waitKey` 负责驱动 GUI 事件循环，并非单纯的“暂停”**。没有它，`imshow` 的窗口不会刷新；调用后不按键，程序会停在该处。`imageBasics` 共有 3 次 `waitKey` 调用。

### 5.5 像素访问：三种写法

#### 5.5.1 `at<T>(y, x)`：最直观，适合随机访问

```cpp
// 单通道 8 位
uchar v = image.at<uchar>(y, x);
image.at<uchar>(y, x) = 0;

// 三通道 8 位：B, G, R
cv::Vec3b bgr = image.at<cv::Vec3b>(y, x);
uchar B = bgr[0], G = bgr[1], R = bgr[2];

// 16 位深度
unsigned short d = depth.at<unsigned short>(y, x);
```

- `at<T>` 的 `T` 需要与 `Mat::type()` 严格对应：`CV_8UC1` → `uchar`，`CV_8UC3` → `Vec3b`，`CV_16UC1` → `unsigned short`，`CV_32FC1` → `float`。
- 类型不一致时，Debug 版会触发断言，Release 版可能读到错位数据，不易发现。
- `at` 每次都要算地址，循环里比行指针慢。

#### 5.5.2 `ptr<T>(y)`：行指针，循环里最快

```cpp
for (int y = 0; y < image.rows; ++y) {
    unsigned char *row = image.ptr<unsigned char>(y);   // 第 y 行首地址
    for (int x = 0; x < image.cols; ++x) {
        unsigned char *px = &row[x * image.channels()]; // 第 x 个像素
        for (int c = 0; c < image.channels(); ++c) {
            unsigned char value = px[c];
        }
    }
}
```

第 5 讲 `imageBasics.cpp` 用的就是这种写法。三通道一行是交错的 `B G R B G R ...`，所以第 `x` 个像素第 `c` 通道在 `row[x * channels + c]`。

#### 5.5.3 `data + step`：最底层，处理连续内存

```cpp
for (int y = 0; y < image.rows; ++y) {
    uchar *row = image.data + y * image.step;   // step 是字节数
    for (int x = 0; x < image.cols; ++x) {
        uchar b = row[x * 3 + 0];
        uchar g = row[x * 3 + 1];
        uchar r = row[x * 3 + 2];
    }
}
```

连续内存时可以直接扁平遍历：

```cpp
if (image.isContinuous()) {
    for (size_t i = 0; i < image.total() * image.channels(); ++i)
        image.data[i] = 255;
}
```

| 写法 | 速度 | 安全性 | 适用 |
| --- | --- | --- | --- |
| `at<T>` | 慢 | 有类型检查（Debug） | 随机访问、少量像素 |
| `ptr<T>` | 快 | 需自己保证不越界 | 逐行遍历（推荐） |
| `data + step` | 最快 | 安全性最低 | 连续内存、性能热点 |

### 5.6 拷贝、ROI 与原地修改

```cpp
cv::Mat image_another = image;        // 浅拷贝：只复制头部，共享数据
image_another(cv::Rect(0,0,100,100)).setTo(0);   // 原图左上角也变黑

cv::Mat image_clone = image.clone();  // 深拷贝：数据独立
image_clone(cv::Rect(0,0,100,100)).setTo(255);   // 原图不受影响

cv::Mat roi = image(cv::Rect(x, y, w, h));  // ROI 是原图的“视图”，共享数据
roi.setTo(cv::Scalar(0,0,0));                // 改 ROI 就是改原图

cv::Mat dst;
image.copyTo(dst);                    // 深拷贝（会重新分配 dst）
image.convertTo(dst, CV_32F);         // 类型转换 + 可选的缩放/偏移
image.copyTo(dst, mask);              // 带掩码拷贝
```

| 操作 | 是否共享数据 | 说明 |
| --- | --- | --- |
| `Mat b = a;` | 是 | 引用计数 +1 |
| `a.clone()` | 否 | 完整深拷贝 |
| `a.copyTo(b)` | 否 | 深拷贝，可带 mask |
| `a(Rect)` | 是 | ROI 视图 |
| `a.row(i)` / `a.col(j)` | 是 | 行/列视图 |
| `a.reshape(c)` | 是 | 改通道数，不拷贝 |
| `a.convertTo(b, type)` | 否 | 逐元素转换 |

> 这是 OpenCV 与 `std::vector` 语义差异较大的一处。**函数传 `Mat` 默认是浅拷贝**；要让函数内的修改不影响外部，需要 `clone()`。

### 5.7 算术运算与类型转换

#### 5.7.1 `convertTo`：最常用的类型/尺度变换

```cpp
cv::Mat disparity;
disparity_sgbm.convertTo(disparity, CV_32F, 1.0 / 16.0); // dst = src * (1/16)
```

函数签名：

```cpp
void Mat::convertTo(OutputArray dst, int rtype,
                    double alpha = 1, double beta = 0) const;
```

逐元素计算：

$$
\text{dst}(i,j) = \mathop{\mathrm{saturate\_cast}}\nolimits_{rtype}\big(\alpha \cdot \text{src}(i,j) + \beta\big)
$$

- `rtype` 传 `-1` 表示保持原类型；传 `CV_32F` 表示转浮点。
- `alpha` 缩放、`beta` 偏移。
- 结果会被**饱和截断**到目标类型的范围（如 `uchar` 截到 [0,255]），不是回绕。

#### 5.7.2 逐元素运算与饱和

```cpp
cv::Mat dst;
cv::add(a, b, dst);              // dst = a + b，饱和
cv::subtract(a, b, dst);         // dst = a - b，饱和（8U 下负数变 0）
cv::multiply(a, b, dst);         // 逐元素乘
cv::divide(a, b, dst);           // 逐元素除
cv::addWeighted(a, 0.5, b, 0.5, 0, dst);  // 加权融合

double m = cv::mean(a)[0];
double n = cv::norm(a);          // 默认 L2
double minv, maxv;
cv::minMaxLoc(a, &minv, &maxv);  // 最小/最大值（单通道）
```

> `a + b`、`a * 2.0` 这类运算符返回 `MatExpr`，参与表达式模板；需要结果矩阵时赋给 `Mat` 即可。8 位运算采用饱和语义，不会溢出回绕。

#### 5.7.3 类型转换的显式写法

```cpp
float f = static_cast<float>(d);          // 普通数值转换
uchar u = cv::saturate_cast<uchar>(x);    // 四舍五入 + 截断到 [0,255]
```

### 5.8 颜色空间与几何变换

```cpp
cv::Mat gray;
cv::cvtColor(image, gray, cv::COLOR_BGR2GRAY);       // 彩色 → 灰度
cv::cvtColor(gray, image, cv::COLOR_GRAY2BGR);       // 灰度 → 三通道

cv::Mat resized;
cv::resize(image, resized, cv::Size(w, h), 0, 0, cv::INTER_LINEAR);

cv::Mat flipped;
cv::flip(image, flipped, 1);      // 1=水平翻转，0=垂直，-1=同时

cv::Mat transposed;
cv::transpose(image, transposed); // 行列互换

cv::Mat cropped = image(cv::Rect(10, 20, 200, 100)); // x=10,y=20,w=200,h=100
```

| 函数 | 常用参数 | 说明 |
| --- | --- | --- |
| `cvtColor` | `COLOR_BGR2GRAY` / `COLOR_BGR2RGB` | OpenCV 默认 BGR |
| `resize` | `Size(w,h)`、`INTER_LINEAR`/`INTER_NEAREST` | 缩小可用 `INTER_AREA` |
| `flip` | `0/1/-1` | 上下 / 左右 / 同时 |
| `warpAffine` | 2×3 变换矩阵 | 旋转、平移、缩放 |
| `getRotationMatrix2D` | `(center, angle, scale)` | 生成 2×3 旋转矩阵 |
| `Rect` | `(x, y, w, h)` | 左上角坐标 + 宽高，不是右下角 |

### 5.9 去畸变：手写版与 OpenCV 版

#### 5.9.1 手写反向映射（第 5 讲源码）

```cpp
double k1 = -0.28340811, k2 = 0.07395907;
double p1 = 0.00019359, p2 = 1.76187114e-05;
double fx = 458.654, fy = 457.296, cx = 367.215, cy = 248.375;

for (int v = 0; v < rows; ++v)
  for (int u = 0; u < cols; ++u) {
    double x = (u - cx) / fx, y = (v - cy) / fy;
    double r2 = x*x + y*y;
    double xd = x*(1 + k1*r2 + k2*r2*r2) + 2*p1*x*y + p2*(r2 + 2*x*x);
    double yd = y*(1 + k1*r2 + k2*r2*r2) + p1*(r2 + 2*y*y) + 2*p2*x*y;
    double ud = fx*xd + cx, vd = fy*yd + cy;

    if (ud >= 0 && vd >= 0 && ud < cols && vd < rows)
      undist.at<uchar>(v, u) = image.at<uchar>((int)vd, (int)ud); // 最近邻
    else
      undist.at<uchar>(v, u) = 0;                                 // 越界补黑
  }
```

细节：

- `r2*r2` 就是 $r^4$，比 `pow(r,4)` 快。
- `(int)vd` 是**截断**，即最近邻；双线性插值效果更好但代码更长。
- 图像需要是 `CV_8UC1`，否则 `at<uchar>` 类型不符。
- 越界补 0 会在图像四周留下黑边，属于预期结果。

#### 5.9.2 OpenCV 一行版

```cpp
cv::Mat K = (cv::Mat_<double>(3,3) << fx, 0, cx,
                                       0, fy, cy,
                                       0,  0,  1);
cv::Mat D = (cv::Mat_<double>(1,5) << k1, k2, p1, p2, 0.0);

cv::Mat undistorted;
cv::undistort(distorted, undistorted, K, D);
```

函数签名与参数：

```cpp
void undistort(InputArray src, OutputArray dst,
               InputArray cameraMatrix, InputArray distCoeffs,
               InputArray newCameraMatrix = noArray());
```

| 参数 | 含义 |
| --- | --- |
| `cameraMatrix` | 3×3 内参 K |
| `distCoeffs` | 畸变系数，常用 1×4 / 1×5 / 1×8，顺序 (k_1, k_2, p_1, p_2[, k_3[, k_4, k_5, k_6]]) |
| `newCameraMatrix` | 去畸变后的新内参，默认等于 `K` |

#### 5.9.3 视频/批量场景：`initUndistortRectifyMap` + `remap`

`undistort` 每帧都会重新算映射表。视频或大量图像应先算一次映射，再逐帧 `remap`：

```cpp
cv::Mat map1, map2;
cv::initUndistortRectifyMap(K, D, cv::Mat(), K, image.size(),
                            CV_32FC1, map1, map2);

cv::Mat frame_undistorted;
cv::remap(frame, frame_undistorted, map1, map2, cv::INTER_LINEAR);
```

| 函数 | 作用 |
| --- | --- |
| `initUndistortRectifyMap(K, D, R, newK, size, m1type, map1, map2)` | 预计算每个输出像素的采样坐标 |
| `remap(src, dst, map1, map2, interpolation)` | 按映射表采样 |
| `getOptimalNewCameraMatrix(K, D, size, alpha)` | 自动选新内参，`alpha=0` 裁掉黑边，`alpha=1` 保留全部像素 |

> 双目做极线校正时，`initUndistortRectifyMap` 里的 `R` 就是 `stereoRectify` 输出的旋转，这一步在第 7 讲会正式用到。

### 5.10 投影、PnP 与三角化

```cpp
// 三维点投影到像素：projectPoints
std::vector<cv::Point3f> objectPoints;   // 世界/相机系三维点
std::vector<cv::Point2f> imagePoints;
cv::Mat rvec, tvec;                       // 旋转向量 + 平移
cv::projectPoints(objectPoints, rvec, tvec, K, D, imagePoints);

// PnP：已知 3D-2D 对应，求相机位姿
cv::solvePnP(objectPoints, imagePoints, K, D, rvec, tvec);
cv::solvePnPRansac(objectPoints, imagePoints, K, D, rvec, tvec);

// 旋转向量 ↔ 旋转矩阵
cv::Rodrigues(rvec, R);       // 3×1 → 3×3
cv::Rodrigues(R, rvec);       // 3×3 → 3×1

// 三角化：已知两帧投影矩阵与匹配点，恢复三维
cv::Mat points4D;
cv::triangulatePoints(P1, P2, pts1, pts2, points4D); // 齐次坐标，需除以第 4 维

// 视差图 → 三维点云
cv::Mat xyz;
cv::reprojectImageTo3D(disparity, xyz, Q, true);
```

| 函数 | 输入 | 输出 | 典型用途 |
| --- | --- | --- | --- |
| `projectPoints` | 3D 点、r, t、K, D | 2D 像素 | 重投影误差、可视化 |
| `solvePnP` | 3D-2D 对应、K, D | r, t | 位姿估计 |
| `Rodrigues` | 旋转向量/矩阵 | 矩阵/向量 | 与 Sophus、Eigen 互转 |
| `triangulatePoints` | 两个投影矩阵、匹配点 | 齐次 3D 点 | 单目初始化、地图点 |
| `reprojectImageTo3D` | 视差图、Q | 三通道 float 点图 | 双目点云 |

> `solvePnP` 输出的 `rvec` 是**旋转向量**（不是欧拉角），转成 `Matrix3d` 要经 `Rodrigues`，再交给 `Sophus::SO3d` / `SE3d`。

### 5.11 双目：SGBM 视差

#### 5.11.1 创建与计算

```cpp
cv::Ptr<cv::StereoSGBM> sgbm = cv::StereoSGBM::create(
    0,          // minDisparity
    96,         // numDisparities
    9,          // blockSize
    8 * 9 * 9,  // P1
    32 * 9 * 9, // P2
    1,          // disp12MaxDiff
    63,         // preFilterCap
    10,         // uniquenessRatio
    100,        // speckleWindowSize
    32);        // speckleRange

cv::Mat disparity_sgbm, disparity;
sgbm->compute(left, right, disparity_sgbm);
disparity_sgbm.convertTo(disparity, CV_32F, 1.0 / 16.0);
```

完整签名（第 11 个参数 `mode` 常省略，默认 `MODE_SGBM`）：

```cpp
static Ptr<StereoSGBM> create(int minDisparity = 0, int numDisparities = 16,
    int blockSize = 3, int P1 = 0, int P2 = 0, int disp12MaxDiff = 0,
    int preFilterCap = 0, int uniquenessRatio = 0,
    int speckleWindowSize = 0, int speckleRange = 0,
    int mode = StereoSGBM::MODE_SGBM);
```

| 参数 | 本讲取值 | 含义 | 约束/经验 |
| --- | --- | --- | --- |
| `minDisparity` | 0 | 最小视差 | 校正后通常为 0 |
| `numDisparities` | 96 | 搜索范围 | 为 16 的倍数 |
| `blockSize` | 9 | 匹配块边长 | 为奇数，越大越平滑但越慢 |
| `P1` | 8·9² | 视差变化 ±1 的惩罚 | 经验 `8 * channels * blockSize²` |
| `P2` | 32·9² | 视差变化 >1 的惩罚 | 经验 `32 * channels * blockSize²`，越大越平滑 |
| `disp12MaxDiff` | 1 | 左右一致性检查阈值 | 小于 0 关闭；用于剔除遮挡点 |
| `preFilterCap` | 63 | 预处理 Sobel 截断 | 越大保留更多边缘 |
| `uniquenessRatio` | 10 | 唯一性检验 | 越大越严格，剔除歧义匹配 |
| `speckleWindowSize` | 100 | 斑点过滤窗口 | 0 关闭 |
| `speckleRange` | 32 | 斑点过滤阈值 | 与窗口配合 |
| `mode` | 默认 | `MODE_SGBM` / `MODE_HH` / `MODE_SGBM_3WAY` | `HH` 质量更高、更慢 |

#### 5.11.2 定点数：视差要除以 16

SGBM 输出 `CV_16S`，真实视差被放大了 **16 倍**（低 4 位是小数，OpenCV 用定点数提速）。不除 16 的后果：

- 深度整体缩小 16 倍；
- 点云看起来“贴脸”；
- 视差图显示几乎全白。

```cpp
disparity_sgbm.convertTo(disparity, CV_32F, 1.0 / 16.0f);
```

#### 5.11.3 无效视差

```cpp
if (disparity.at<float>(v, u) <= 0.0f ||
    disparity.at<float>(v, u) >= 96.0f) continue;
```

- `<= 0`：匹配失败/遮挡/纹理缺失；
- `>= numDisparities`：超出搜索范围；
- 有些实现还会剔除 `disp12MaxDiff` 不通过的点。

#### 5.11.4 显示视差图

```cpp
cv::imshow("disparity", disparity / 96.0);  // 归一到 [0,1]，浮点显示
cv::waitKey(0);
```

更好的做法是 `cv::normalize(disparity, vis, 0, 255, NORM_MINMAX, CV_8U)`，再用伪彩色 `applyColorMap`。

### 5.12 绘图与结果可视化

调试特征点、匹配、去畸变时常用：

```cpp
cv::circle(image, cv::Point(x, y), 3, cv::Scalar(0, 0, 255), -1);  // 红点，-1 实心
cv::line(image, p1, p2, cv::Scalar(0, 255, 0), 2);
cv::rectangle(image, cv::Rect(x, y, w, h), cv::Scalar(255, 0, 0), 2);
cv::putText(image, "hello", cv::Point(10, 30),
            cv::FONT_HERSHEY_SIMPLEX, 0.8, cv::Scalar(255,255,255), 2);

cv::drawKeypoints(image, keypoints, out, cv::Scalar::all(-1),
                  cv::DrawMatchesFlags::DEFAULT);
cv::drawMatches(img1, kp1, img2, kp2, matches, out);
```

> 颜色仍是 **BGR**：`Scalar(0,0,255)` 是红色，`Scalar(255,0,0)` 是蓝色。

### 5.13 OpenCV 常见错误

| 现象 | 原因 | 解决 |
| --- | --- | --- |
| `imread` 返回空，`image.data == nullptr` | 工作目录不对/路径错 | `pwd && ls`，用绝对路径或 `run.sh` |
| `at<uchar>` 崩溃或结果乱 | `Mat` 不是 `CV_8UC1` | 先 `image.type()`，灰度用 `imread(...,0)` |
| 深度图全是 0/255 | 没用 `-1` 读，16 位被截成 8 位 | `imread(path, cv::IMREAD_UNCHANGED)` |
| 改副本原图也变 | `Mat` 浅拷贝 | 用 `clone()` 或 `copyTo()` |
| 颜色红蓝反了 | OpenCV 是 BGR | 显示/保存前 `cvtColor(BGR2RGB)`，或按 BGR 读 |
| 程序停在 `waitKey` | 在等按键 | 到窗口按键；无头环境不能显示 |
| 视差/深度差 16 倍 | 定点数没除 16 | `convertTo(..., 1.0/16.0)` |
| 深度差 1000 倍 | 深度图单位是毫米 | 除以 `depthScale = 1000` |
| 窗口一闪而过 | 没写 `waitKey(0)` | 加等待 |
| `symbol lookup error ... snap ...` | snap 版 VSCode 的 `GTK_PATH` 污染 | `unset GTK_PATH` 或 `env -u GTK_PATH ./prog` |

---

## 六、第 5 讲：RGB-D 反投影与点云拼接

`rgbd/joinMap.cpp` 把“深度图 + 位姿”变成一张世界系彩色点云。它同时用到了 OpenCV、Eigen、Sophus、Boost 四个库，是前五讲知识的汇合点。

### 6.1 数据格式

| 文件 | 内容 | 说明 |
| --- | --- | --- |
| `color/1.png` … `5.png` | 640×480 彩色图（BGR） | `cv::imread(path)` 默认读法 |
| `depth/1.pgm` … `5.pgm` | 640×480 深度图，16 位无符号 | 单位**毫米**，`imread(path, -1)` |
| `pose.txt` | 每行 7 个数：t_x t_y t_z q_x q_y q_z q_w | TUM RGB-D 格式 |

`pose.txt` 的列顺序容易出错：

```text
data[0] data[1] data[2]   data[3] data[4] data[5] data[6]
   tx      ty      tz        qx      qy      qz      qw
```

Eigen 的构造函数是 `Quaterniond(w, x, y, z)`，因此 `data[6]` 对应第一个参数：

```cpp
Eigen::Quaterniond q(data[6], data[3], data[4], data[5]);
//                       w        x        y        z
Eigen::Vector3d t(data[0], data[1], data[2]);
Sophus::SE3d pose(q, t);
```

> 顺序写反时**不会报错**，因为四个数都是 `double`，但生成的点云会明显错位。这一行在第 5 讲中容易出现错误。

### 6.2 读取图像与位姿

```cpp
std::vector<cv::Mat> colorImgs, depthImgs;
std::vector<Sophus::SE3d, Eigen::aligned_allocator<Sophus::SE3d>> poses;

std::ifstream fin("./pose.txt");
if (!fin) {
    std::cerr << "请在有 pose.txt 的目录下运行此程序" << std::endl;
    return 1;
}

for (int i = 0; i < 5; ++i) {
    boost::format fmt("./%s/%d.%s");               // 拼路径
    colorImgs.push_back(cv::imread((fmt % "color" % (i + 1) % "png").str()));
    depthImgs.push_back(cv::imread((fmt % "depth" % (i + 1) % "pgm").str(), -1));

    double data[7] = {0};
    for (double &d : data) fin >> d;

    Eigen::Quaterniond q(data[6], data[3], data[4], data[5]);
    Eigen::Vector3d    t(data[0], data[1], data[2]);
    poses.emplace_back(q, t);
}
```

| 写法 | 作用 |
| --- | --- |
| `boost::format fmt("./%s/%d.%s")` | 占位符 `%s` / `%d`，后面用 `%` 依次填 |
| `(fmt % "color" % (i+1) % "png").str()` | 生成 `./color/1.png` |
| `cv::imread(path, -1)` | 保留 16 位深度 |
| `for (double &d : data) fin >> d` | 按空白读 7 个数，换行/空格都行 |

### 6.3 反投影 + 位姿变换 + 颜色打包

```cpp
const double fx = 518.0, fy = 519.0, cx = 325.5, cy = 253.5;
const double depthScale = 1000.0;   // mm → m

for (int i = 0; i < 5; ++i) {
    cv::Mat color = colorImgs[i];
    cv::Mat depth = depthImgs[i];
    Sophus::SE3d T = poses[i];

    for (int v = 0; v < color.rows; ++v)
        for (int u = 0; u < color.cols; ++u) {
            unsigned int d = depth.ptr<unsigned short>(v)[u];  // 毫米
            if (d == 0) continue;                              // 无效深度

            Eigen::Vector3d point;
            point[2] = double(d) / depthScale;                 // Z，米
            point[0] = (u - cx) * point[2] / fx;               // X
            point[1] = (v - cy) * point[2] / fy;               // Y

            Eigen::Vector3d pointWorld = T * point;            // 相机系 → 世界系

            Vector6d p;
            p.head<3>() = pointWorld;                          // xyz
            p[5] = color.data[v * color.step + u * color.channels()];      // B
            p[4] = color.data[v * color.step + u * color.channels() + 1];  // G
            p[3] = color.data[v * color.step + u * color.channels() + 2];  // R
            pointcloud.push_back(p);
        }
}
```

逐行拆解：

| 步骤 | 代码 | 说明 |
| --- | --- | --- |
| 取深度 | `depth.ptr<unsigned short>(v)[u]` | 16 位无符号，单位毫米 |
| 跳无效 | `if (d == 0) continue` | 0 表示没测到（遮挡/反光/超量程） |
| 归一化 | `(u-cx)/fx`、`(v-cy)/fy` | 与内参反算 |
| 反投影 | `X = x*Z`、`Y = y*Z`、`Z = d/1000` | 得到相机系三维点 |
| 变世界 | `T * point` | Sophus `SE3d` 重载，等价于 Rp + t |
| 打包颜色 | `p[3]=R, p[4]=G, p[5]=B` | 与 OpenCV 的 BGR 顺序相反 |

**颜色打包顺序**：OpenCV 的 `color.data` 是 BGR，代码把 `+2` 读到 `p[3]`（红）、`+1` 读到 `p[4]`（绿）、`+0` 读到 `p[5]`（蓝），于是 `Vector6d` 的后三维变成 **RGB**。显示时：

```cpp
glColor3d(p[3] / 255.0, p[4] / 255.0, p[5] / 255.0);  // R, G, B
```

### 6.4 点云容器与对齐

```cpp
std::vector<Vector6d, Eigen::aligned_allocator<Vector6d>> pointcloud;
pointcloud.reserve(1000000);   // 预留，避免反复扩容
```

- `Vector6d` 是固定尺寸、可向量化的 Eigen 类型，标准 `std::allocator` 不保证 16 字节对齐；**需要**使用 `Eigen::aligned_allocator`，否则在部分编译选项（如 AVX）下可能段错误。
- 第 5 讲双目点云用 `Vector4d`（xyz + 灰度），RGB-D 用 `Vector6d`（xyz + RGB）。
- `reserve` 只是预分配容量，`size()` 仍是实际点数。

### 6.5 结果与健康检查

```text
转换图像中: 1
...
点云共有1081843个点.
```

5 帧共 $5\times640\times480=1{,}536{,}000$ 像素，有效点约 108 万，占 **70%**。剩下 30% 是 `d == 0` 的无效深度。

| 现象 | 可能原因 |
| --- | --- |
| 点数远少于预期 | 深度图没按 16 位读（`-1` 漏了）；大量 `d==0` |
| 点云“贴脸”/尺度不对 | 视差没除 16，或深度没除 1000 |
| 点云整体偏移 | c_x, c_y 写错，或用了错误数据集的内参 |
| 点云红蓝反了 | BGR/RGB 打包顺序错 |
| 点云上下颠倒 | 图像 v 轴向下 vs 数学 y 轴向上 |
| 多帧点云错位 | `pose.txt` 四元数顺序反了，或 T 的左右乘搞反 |
| 程序直接退出 | 当前目录没有 `pose.txt`（相对路径） |

> `joinMap` 使用的是 TUM 提供的 ground truth 位姿；实际系统中的相机位姿由前端估计得到，对应的内容在第 7、8 讲。

---


## 八、第 5 讲四个程序的数据流

这一节把前面零散的函数串成“一个程序从读到显示”的完整路径。写新程序时，照着数据流填函数即可。

### 8.1 总览

| 程序 | 输入 | 核心步骤 | 输出 |
| --- | --- | --- | --- |
| `imageBasics` | `argv[1]` 图像 | `imread` → `imshow`/`waitKey` → `ptr` 遍历 → 浅拷贝/深拷贝演示 | 窗口 + 耗时 |
| `undistortImage` | `./distorted.png` | 内参反算 → 畸变公式 → 反向采样 | 去畸变窗口 |
| `stereoVision` | `./left.png`、`./right.png` | SGBM 视差 → 除 16 → Z = fb/d → 反投影 | 视差图 + 点云 |
| `joinMap` | `pose.txt`、`color/`、`depth/` | 读位姿 → 深度反投影 → `T * p` → 拼点云 | 彩色点云 |

### 8.2 `imageBasics`：读图与遍历

```cpp
cv::Mat image = cv::imread(argv[1]);
if (image.empty()) { std::cerr << "读取失败\n"; return 0; }

std::cout << image.cols << " " << image.rows << " "
          << image.channels() << std::endl;

cv::imshow("image", image);
cv::waitKey(0);

auto t1 = std::chrono::steady_clock::now();
for (int y = 0; y < image.rows; ++y) {
    unsigned char *row = image.ptr<unsigned char>(y);
    for (int x = 0; x < image.cols; ++x)
        for (int c = 0; c < image.channels(); ++c)
            (void)row[x * image.channels() + c];
}
auto t2 = std::chrono::steady_clock::now();
std::cout << "遍历用时 " << std::chrono::duration<double>(t2 - t1).count()
          << " 秒" << std::endl;
```

随后两次 `waitKey` 分别演示浅拷贝与 `clone` 深拷贝。**一共按 3 次键**。

### 8.3 `undistortImage`：去畸变

```cpp
cv::Mat image = cv::imread("./distorted.png", 0);
cv::Mat undist = cv::Mat(image.rows, image.cols, CV_8UC1);

for (int v = 0; v < image.rows; ++v)
  for (int u = 0; u < image.cols; ++u) {
    /* 内参反算 → 畸变公式 → 回投到畸变图 → 采样 */
  }

cv::imshow("distorted", image);
cv::imshow("undistorted", undist);
cv::waitKey();
```

程序**只显示不保存**，想存图自己加：

```cpp
cv::imwrite("undistorted.png", undist);
```

### 8.4 `stereoVision`：视差 → 深度 → 点云

```cpp
// 0. 内参与基线
const double fx = 718.856, fy = 718.856, cx = 607.1928, cy = 185.2157, b = 0.573;

// 1. 读灰度图
cv::Mat left  = cv::imread("./left.png", 0);
cv::Mat right = cv::imread("./right.png", 0);

// 2. SGBM 视差
cv::Ptr<cv::StereoSGBM> sgbm = cv::StereoSGBM::create(
    0, 96, 9, 8*9*9, 32*9*9, 1, 63, 10, 100, 32);
cv::Mat disp16, disp;
sgbm->compute(left, right, disp16);
disp16.convertTo(disp, CV_32F, 1.0 / 16.0f);

// 3. 视差 → 深度 → 点
for (int v = 0; v < left.rows; ++v)
  for (int u = 0; u < left.cols; ++u) {
    float d = disp.at<float>(v, u);
    if (d <= 0.0f || d >= 96.0f) continue;

    double Z = fx * b / d;
    double X = (u - cx) / fx * Z;
    double Y = (v - cy) / fy * Z;

    Eigen::Vector4d p(X, Y, Z, left.at<uchar>(v, u) / 255.0);
    pointcloud.push_back(p);
  }

// 4. 显示视差图，按键后显示点云
cv::imshow("disparity", disp / 96.0);
cv::waitKey(0);
showPointCloud(pointcloud);
```

### 8.5 `joinMap`：RGB-D 点云

见第六节。核心只有一行几何：

```cpp
Eigen::Vector3d pointWorld = T * point;   // T 是 Sophus::SE3d
```

### 8.6 构建与运行

```bash
# 章级构建
cd code/lecture_05
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 10

# 运行（需要在各自目录，或使用 run.sh）
./run.sh imageBasics
./run.sh undistort
./run.sh stereo
./run.sh rgbd
```

| 程序 | 运行目录 | 原因 |
| --- | --- | --- |
| `imageBasics` | 任意（相对路径以当前目录为准） | 路径来自 `argv[1]` |
| `undistortImage` | `image_basics/` | 写死 `./distorted.png` |
| `stereoVision` | `stereo/` | 写死 `./left.png`、`./right.png` |
| `joinMap` | `rgbd/` | 写死 `./pose.txt`、`./color/`、`./depth/` |

---
