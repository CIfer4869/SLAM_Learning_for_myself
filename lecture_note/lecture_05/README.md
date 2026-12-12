# 第 5 讲：相机模型、双目与 RGB-D 点云

> 当前实际环境：Ubuntu 24.04.4 LTS（本机），g++ 13.3.0、CMake 3.28.3；OpenCV 4.6.0、Eigen 3.4.0、Pangolin 0.9.6、Sophus 1.24.6 均已安装。工程位于 `~/桌面/SLAM_Learning_for_myself/code/lecture_05`，源码取自高翔 `slambook2` 仓库第 5 章。
> 本讲对应《视觉 SLAM 十四讲》第五讲“相机与图像”，覆盖针孔相机模型、内参与畸变模型、图像读写与像素遍历、手写去畸变、双目 SGBM 视差与深度、RGB-D 反投影与点云拼接，以及本讲实际遇到的路径、CMake 和 snap 环境问题。
> 重点记录：内参矩阵各分量的几何含义；为什么去畸变要“反向查表”；双目 $Z = f b / d$ 的推导；`pose.txt` 里四元数的分量顺序；以及三个运行约定——**相对路径、工作目录、构造目录名**。

---

## 环境配置

本讲第一次用到**图像**和**稠密几何**，新增 OpenCV、Boost 以及一批图像编解码库；Pangolin 与 Sophus 沿用第 3、4 讲。完整清单见 [environment/requirements.txt](../../environment/requirements.txt)。

### 本讲新增

| 依赖 | 版本 | 用途 |
| --- | --- | --- |
| `libopencv-dev` | 4.6.0 | 读图、显示、SGBM 双目匹配、去畸变 |
| `libjpeg-dev` / `libpng-dev` / `libtiff-dev` | 8c / 1.6.43 / 4.5.1 | OpenCV 的图像编解码后端 |
| `libdc1394-dev` | 2.2.6 | OpenCV 的工业相机采集支持（编译期依赖） |
| `libboost-dev` | 1.83.0 | `joinMap` 里的 `boost::format` 字符串拼接；`libboost-system-dev` 可选 |

```bash
sudo apt install -y libopencv-dev libboost-dev \
    libjpeg-dev libpng-dev libtiff-dev libdc1394-dev
```

沿用前面已装好的：Eigen 3.4.0、Pangolin 0.9.6、Sophus 1.24.6。组件与安装方式见 [环境说明](../../environment/README.md)；每个新终端先激活：

```bash
source environment/setup.bash
```

### 验证

```bash
source environment/setup.bash
pkg-config --modversion opencv4       # 4.6.0
ls /usr/include/opencv4/opencv2       # opencv.hpp 等
pkg-config --modversion eigen3        # 3.4.0
ls "$SLAM_ENV_ROOT/include/sophus/so3.hpp"
```

### 本讲特有的两个环境问题

1. **snap 版 VSCode 的 `GTK_PATH` 污染**：集成终端里运行 OpenCV / Pangolin 窗口程序会报
   `symbol lookup error: /snap/core20/.../libpthread.so.0`。
   解决：`~/.bashrc` 中 `unset GTK_PATH`，或临时 `env -u GTK_PATH ./程序`。
2. **Pangolin 没有 `pkg-config` 文件**：0.9.6 只装 CMake config，用 `find_package(Pangolin REQUIRED)` 判断。

### 一键运行

工程根目录提供了 `run.sh`，自动切换到正确的工作目录。首次运行前需要先完成构建（见[第七节](#七cmake-与构建)），脚本本身只负责切换目录和查找可执行文件：

```bash
# 从仓库根目录执行；每个新终端先激活环境
source environment/setup.bash
cd code/lecture_05
./run.sh imageBasics
./run.sh undistort
./run.sh stereo
./run.sh rgbd
```

### 截至本讲的累计依赖

| 类别 | 内容 |
| --- | --- |
| 工具链 | g++、make、cmake、gdb |
| 数学库 | Eigen 3.4.0 |
| 位姿库 | Sophus 1.24.6 |
| 视觉库 | OpenCV 4.6.0 |
| 可视化 | Pangolin 0.9.6、OpenGL / X11 / Wayland |
| 其他 | Boost 1.83、libjpeg / libpng / libtiff |

---

## 一、工程结构与源码来源

### 1. 目录结构

```text
code/lecture_05/
├── CMakeLists.txt          # 章级构建：add_subdirectory(image_basics/stereo/rgbd)
├── run.sh                  # 一键运行脚本（自动切换工作目录）
├── image_basics/
│   ├── CMakeLists.txt
│   ├── imageBasics.cpp     # 读图、遍历像素、计时（书 5.1）
│   ├── undistortImage.cpp  # 手写去畸变（书 5.2）
│   ├── ubuntu.png          # 1200×674
│   └── distorted.png       # 752×480，带畸变
├── stereo/
│   ├── CMakeLists.txt
│   ├── stereoVision.cpp    # SGBM 视差 → 深度 → 点云（书 5.4）
│   ├── left.png            # 1241×376
│   └── right.png           # 1241×376
└── rgbd/
    ├── CMakeLists.txt
    ├── joinMap.cpp         # RGB-D 点云拼接（书 5.5）
    ├── pose.txt            # 5 帧位姿
    ├── color/1.png … 5.png # 640×480
    └── depth/1.pgm … 5.pgm # 640×480，16 位无符号
```

| 子工程 | 源文件行数 | 可执行文件 | 依赖 |
| --- | --- | --- | --- |
| `image_basics` | 69 + 45 | `imageBasics`、`undistortImage` | OpenCV |
| `stereo` | 100 | `stereoVision` | OpenCV、Pangolin、Eigen |
| `rgbd` | 117 | `joinMap` | OpenCV、Pangolin、Sophus、Boost |

### 2. 源码来源

| 项目 | 内容 |
| --- | --- |
| 仓库 | `https://github.com/gaoxiang12/slambook2` |
| 提交 | `e62d9cd1f95bab337fb4251608543b71d004c420` |
| 路径 | `ch5/`（稀疏检出，只取这一章） |

- C++ 源码**未做任何修改**；只调整了 CMake 配置（见第七节）。
- 依赖版本见 1.4 节的表格，完整安装命令见第十一节。

### 3. 一键运行

三个程序都把图片路径**写死成相对路径**（`./left.png`、`./pose.txt` 等），所以必须在特定目录下运行。为避免来回 `cd` 出错，工程根目录提供了一个脚本：

```bash
# 从仓库根目录执行；每个新终端先激活环境
source environment/setup.bash
cd code/lecture_05
./run.sh imageBasics     # 读图 + 计时
./run.sh undistort       # 去畸变
./run.sh stereo           # 双目点云
./run.sh rgbd            # RGB-D 点云
```

脚本会自动切到对应子目录，并在章级 `build/<子目录>/` 或子目录 `build/` 里找可执行文件，因此在任何目录调用都可以。

### 4. 当前环境

> 本讲新增依赖与安装命令见文首「环境配置」，这里只记录版本快照。

| 项目 | 版本 | 说明 |
| --- | --- | --- |
| 系统 | Ubuntu 24.04.4 LTS | 原生 Linux |
| 编译器 | g++ 13.3.0 | 支持 C++17 |
| CMake | 3.28.3 | 需要 ≥ 3.10 才能避免 `2.8` 弃用问题 |
| OpenCV | 4.6.0 | 头文件在 `/usr/include/opencv4` |
| Eigen | 3.4.0 | `/usr/include/eigen3` |
| Pangolin | 0.9.6 | 源码编译，装在 `environment/` |
| Sophus | 1.24.6 | 源码安装，装在 `environment/` |
| Boost | 1.83.0 | `joinMap` 只用头文件里的 `boost::format` |

完整的 apt 包清单（含精确版本号）在 [environment/requirements.txt](../../environment/requirements.txt)，可以用一行命令批量安装：

```bash
bash environment/install-apt-deps.sh base
```

---

## 二、相机模型：三维点到像素

### 1. 针孔模型

> 手写推导见[附录 C](#附录-c手写推导整理)：C.1–C.2 给出针孔模型、像素坐标、内参与畸变的推导。

设相机坐标系下一点 $P = (X, Y, Z)^\top$，它落在归一化成像平面上的坐标是：

$$
x = \frac{X}{Z}, \qquad y = \frac{Y}{Z}
$$

再经内参映射到像素坐标：

$$
u = f_x x + c_x = f_x \frac{X}{Z} + c_x, \qquad
v = f_y y + c_y = f_y \frac{Y}{Z} + c_y
$$

矩阵形式：

$$
Z \begin{bmatrix} u \\ v \\ 1 \end{bmatrix}
= \begin{bmatrix} f_x & 0 & c_x \\ 0 & f_y & c_y \\ 0 & 0 & 1 \end{bmatrix}
\begin{bmatrix} X \\ Y \\ Z \end{bmatrix}
= K \begin{bmatrix} X \\ Y \\ Z \end{bmatrix}
$$

$K$ 就是**内参矩阵**。四个分量各自的作用：

| 分量 | 含义 |
| --- | --- |
| f_x, f_y | 以像素为单位的焦距，通常 f_x ≈ f_y，但不严格相等 |
| c_x, c_y | 主点（光心在图像上的投影），一般接近图像中心但不正好是中点 |

反过来，已知像素和深度，可以恢复三维点（**反投影**，第 5.5 节的 RGB-D 就用这个）：

$$
Z = d, \qquad X = \frac{(u - c_x) Z}{f_x}, \qquad Y = \frac{(v - c_y) Z}{f_y}
$$

内参是相机的固有属性，标定一次即可；**外参**（ $R, t$，即第 4 讲的 $SE(3)$）描述相机在世界中的位姿，每帧都不同。

### 2. 本讲出现的三组内参

| 用途 | f_x | f_y | c_x | c_y | 畸变系数 |
| --- | --- | --- | --- | --- | --- |
| `undistortImage` | 458.654 | 457.296 | 367.215 | 248.375 | k_1=-0.28340811， k_2=0.07395907， p_1=0.00019359， p_2=1.76187114×10^-5 |
| `stereoVision` | 718.856 | 718.856 | 607.1928 | 185.2157 | 未使用 |
| `joinMap` | 518.0 | 519.0 | 325.5 | 253.5 | 未使用 |

对比图像尺寸就能看出主点的位置：`undistortImage` 的图是 752×480， $c_x = 367$ 正好接近 376（=752/2）， $c_y = 248$ 接近 240；`joinMap` 的图是 640×480， $c_x = 325.5$ 接近 320， $c_y = 253.5$ 略偏下。**主点接近但不等于图像中心**，这正是需要标定的原因。

### 3. 畸变模型

真实镜头不是理想针孔，成像会有畸变。SLAM 里最常用的是“径向 + 切向”五项模型（书上也叫 Brown-Conrady 模型）：

$$
x_{\text{dist}} = x(1 + k_1 r^2 + k_2 r^4 + k_3 r^6) + 2p_1 xy + p_2(r^2 + 2x^2)
$$

$$
y_{\text{dist}} = y(1 + k_1 r^2 + k_2 r^4 + k_3 r^6) + p_1(r^2 + 2y^2) + 2p_2 xy
$$

其中 $r^2 = x^2 + y^2$。

| 系数 | 名称 | 物理来源 |
| --- | --- | --- |
| k_1, k_2, k_3 | 径向畸变 | 透镜形状，使直线向外（桶形）或向内（枕形）弯 |
| p_1, p_2 | 切向畸变 | 透镜与成像平面不完全平行 |

本讲的示例只用了 $k_1, k_2, p_1, p_2$ 四项，没有 $k_3$——因为这幅测试图的畸变主要来自前两项，代码里也就只写了前四项。

### 4. 去畸变为什么是“反向查表”

畸变模型是**正向**的：给定理想的归一化坐标 $(x, y)$，算出它实际落在畸变图上的位置 $(x_{\text{dist}}, y_{\text{dist}})$。

但我们手上只有**畸变图**，想要的是**去畸变图**。如果按正向公式遍历畸变图，得到的坐标是散乱的，还要做插值、补洞，很麻烦。

工程上的做法是**反向**：遍历**输出图**的每个像素 $(u, v)$ → 通过内参得到理想归一化坐标 $(x, y)$ → 用畸变公式算出它在畸变图中的位置 $(u_{\text{dist}}, v_{\text{dist}})$ → 直接采样那个位置的灰度。

这样输出图的每个像素都有唯一确定的值，不需要补洞，只需处理“算出来的坐标越界”（置 0 或置黑）。`undistortImage.cpp` 用的就是这种逻辑。

---

## 三、`image_basics`：读图、遍历像素与计时

### 1. 程序流程

```cpp
cv::Mat image = cv::imread(argv[1]);              // 1. 读图
if (image.data == nullptr) { ... return 0; }      // 2. 检查是否读成功
cout << "图像宽为" << image.cols << ",高为" << image.rows
     << ",通道数为" << image.channels() << endl;   // 3. 打印基本信息
cv::imshow("image", image); cv::waitKey(0);        // 4. 显示原图，等按键
// 5. 遍历所有像素（用 chrono 计时）
cout << "遍历图像用时：" << ... << " 秒。" << endl;
// 6. 演示 Mat 浅拷贝：左上角 100×100 置黑，原图一起变
// 7. 演示 clone 深拷贝：左上角 100×100 置白，原图不变
```

实测输出：

```text
$ ./run.sh imageBasics
图像宽为1200,高为674,通道数为3
遍历图像用时：0.00x 秒。      # 具体数值随机器而定，量级在毫秒
```

### 2. 三次 `waitKey` —— 别以为程序卡死

这个示例一共调用了 **3 次** `cv::waitKey(0)`，对应三段演示：

| 顺序 | 屏幕 | 按键后发生什么 |
| --- | --- | --- |
| 第 1 次 | 显示原图 | 关闭窗口，开始遍历像素并打印耗时 |
| 第 2 次 | 原图左上角 100×100 变黑 | 演示 `Mat image_another = image;` 是浅拷贝，改副本等于改原图 |
| 第 3 次 | 多出一个 `image_clone` 窗口，左上角变白 | 演示 `clone()` 是深拷贝，改副本不影响原图 |

如果只按一次键就以为结束了，会误以为程序"没反应"。这也是第一次运行时最容易困惑的地方。

### 3. `cv::Mat` 的浅拷贝与深拷贝

```cpp
cv::Mat image_another = image;                        // 浅拷贝：共享同一块数据
image_another(cv::Rect(0, 0, 100, 100)).setTo(0);     // 原图也变黑

cv::Mat image_clone = image.clone();                  // 深拷贝：独立数据
image_clone(cv::Rect(0, 0, 100, 100)).setTo(255);     // 原图不受影响
```

`cv::Mat` 内部是“引用计数 + 数据指针”，赋值只拷贝头部（尺寸、步长、数据指针），不拷贝像素。这一点和 `std::vector` 的拷贝语义完全不同，是使用 OpenCV 时最容易出错的地方之一。

### 4. 这里涉及的 C++ 语法

#### （1）`cv::Mat::ptr<T>(y)`

```cpp
unsigned char *row_ptr = image.ptr<unsigned char>(y);
```

`ptr<T>(y)` 返回第 $y$ 行的首地址，模板参数指定元素类型。用行指针再按下标偏移，比 `image.at<uchar>(y, x)` 快得多，因为后者每次都要重新计算地址。

#### （2）按通道遍历

```cpp
for (int c = 0; c != image.channels(); c++) {
    unsigned char data = data_ptr[c];
}
```

三通道图像的每一行是交错的 `B G R B G R ...`，所以第 $x$ 个像素的第 $c$ 个通道在 `row_ptr[x * channels + c]`。

#### （3）`std::chrono` 计时

```cpp
auto t1 = chrono::steady_clock::now();
// ... 被测代码 ...
auto t2 = chrono::steady_clock::now();
chrono::duration<double> time_used = chrono::duration_cast<chrono::duration<double>>(t2 - t1);
```

`steady_clock` 是单调时钟，不受系统时间调整影响，适合测耗时；`system_clock` 会被 NTP 校时干扰。

---

## 四、`undistortImage`：手写去畸变

### 1. 参数与主循环

```cpp
double k1 = -0.28340811, k2 = 0.07395907, p1 = 0.00019359, p2 = 1.76187114e-05;
double fx = 458.654, fy = 457.296, cx = 367.215, cy = 248.375;

for (int v = 0; v < rows; v++)
  for (int u = 0; u < cols; u++) {
    double x = (u - cx) / fx, y = (v - cy) / fy;          // 理想归一化坐标
    double r = sqrt(x * x + y * y);
    double x_distorted = x * (1 + k1*r*r + k2*r*r*r*r) + 2*p1*x*y + p2*(r*r + 2*x*x);
    double y_distorted = y * (1 + k1*r*r + k2*r*r*r*r) + p1*(r*r + 2*y*y) + 2*p2*x*y;
    double u_distorted = fx * x_distorted + cx;           // 回到畸变图坐标
    double v_distorted = fy * y_distorted + cy;
    if (u_distorted >= 0 && v_distorted >= 0 && u_distorted < cols && v_distorted < rows)
      image_undistort.at<uchar>(v, u) = image.at<uchar>((int)v_distorted, (int)u_distorted);
    else
      image_undistort.at<uchar>(v, u) = 0;                // 越界补黑
  }
```

几个细节：

- `r*r*r*r` 就是 $r^4$，没有用 `pow`，因为乘法更快。
- `(int)v_distorted` 是**截断取整**，即最近邻插值；更好的做法是双线性插值，但示例为了突出公式只用了最近邻。
- 越界像素置 0（黑边），所以去畸变后的图像四周会有黑框。
- 图像必须是单通道 `CV_8UC1`（`imread(image_file, 0)` 已转灰度），否则 `at<uchar>` 会越界。

### 2. 与 `cv::undistort` 的关系

OpenCV 提供了一行版本：

```cpp
cv::undistort(distorted, undistorted, K, D);   // K 内参，D 畸变系数
```

书上强调“自己实现一遍有助于理解”，因为 `cv::undistort` 内部也是这种反向映射，只是插值更精细、支持鱼眼等更多模型。**先手写一遍，再用 OpenCV 的成熟实现**，是理解这类几何变换的标准路径。

### 3. 运行注意

```cpp
string image_file = "./distorted.png";   // 写死成当前目录
```

所以必须在 `image_basics/` 下运行。程序**只显示、不保存**，想存图要自己加：

```cpp
cv::imwrite("undistorted.png", image_undistort);
```

---

## 五、双目视觉：视差到深度

### 1. 双目模型

> 手写推导见[附录 C](#附录-c手写推导整理)：C.3 给出 $Z=fb/d$ 的相似三角形推导。

两个相机水平放置，基线为 $b$，焦距 $f$。同一物点在左右图中横坐标相差 $d$（视差）。由相似三角形：

$$
\frac{Z - f}{Z} = \frac{b - d}{b}
\quad\Longrightarrow\quad
Z = \frac{f b}{d}
$$

**视差越大，物体越近**；视差为 0 表示无穷远。这就是双目测距的全部原理。

### 2. SGBM 参数

```cpp
cv::Ptr<cv::StereoSGBM> sgbm = cv::StereoSGBM::create(
    0, 96, 9, 8 * 9 * 9, 32 * 9 * 9, 1, 63, 10, 100, 32);
```

| 位置 | 参数名 | 值 | 含义 |
| --- | --- | --- | --- |
| 1 | `minDisparity` | 0 | 最小视差 |
| 2 | `numDisparities` | 96 | 视差搜索范围（必须是 16 的倍数） |
| 3 | `blockSize` | 9 | 匹配块大小（奇数） |
| 4 | `P1` | 648 = 8·9·9 | 视差变化 ±1 的惩罚 |
| 5 | `P2` | 2592 = 32·9·9 | 视差变化 >1 的惩罚，越大越平滑 |
| 6 | `disp12MaxDiff` | 1 | 左右一致性检查阈值 |
| 7 | `preFilterCap` | 63 | 预处理滤波截断值 |
| 8 | `uniquenessRatio` | 10 | 唯一性检验，滤掉歧义匹配 |
| 9 | `speckleWindowSize` | 100 | 斑点过滤窗口 |
| 10 | `speckleRange` | 32 | 斑点过滤阈值 |

`P1`、`P2` 写成 `8*9*9`、`32*9*9` 不是随手写的：SGBM 的常规经验值是 `P1 = 8 * channels * blockSize²`、`P2 = 32 * channels * blockSize²`，代码里灰度图 `channels = 1`，所以就是 8·81 和 32·81。

### 2.1 三种获取深度的方式

本讲涉及双目和 RGB-D 两种，加上单目估计，构成了 SLAM 里获取深度信息的三种主要途径：

| 方式 | 原理 | 优点 | 局限 |
| --- | --- | --- | --- |
| 双目 | 左右图像匹配得到视差， Z = fb/d | 纯被动、成本低、室外可用 | 弱纹理和重复纹理区域匹配失败，计算量大 |
| RGB-D | 主动投射红外结构光或 ToF，直接输出深度 | 稠密、实时、弱纹理也有效 | 受阳光干扰，量程有限，多为室内 |
| 单目 | 靠运动中的三角化恢复尺度 | 硬件最简单 | 尺度不可观，需要足够的平移 |

双目和 RGB-D 得到的是**度量深度**（单位米），单目只能得到**相对尺度**，这也是单目 SLAM 里尺度漂移和 Sim(3) 回环校正的由来。

### 3. 定点数陷阱：除以 16

```cpp
disparity_sgbm.convertTo(disparity, CV_32F, 1.0 / 16.0f);
```

SGBM 输出的视差是**定点数**，真实值被放大了 16 倍（OpenCV 为了用整数运算提速）。不除 16，深度会整体缩小 16 倍，点云看起来"贴脸"。

### 4. 生成点云

```cpp
double x = (u - cx) / fx;
double y = (v - cy) / fy;
double depth = fx * b / disparity.at<float>(v, u);
point[0] = x * depth;
point[1] = y * depth;
point[2] = depth;
```

- 先用归一化坐标 + 深度还原 $X, Y$，等价于反投影；
- `Vector4d` 的第 4 维存灰度颜色（`left.at<uchar>(v,u) / 255.0`），显示时用作亮度；
- 跳过 `disparity <= 0` 或 `>= 96` 的无效点，这两类分别是"匹配失败"和"超出搜索范围"。

### 5. Pangolin 显示

```cpp
pangolin::CreateWindowAndBind("Point Cloud Viewer", 1024, 768);
glEnable(GL_DEPTH_TEST);
pangolin::OpenGlRenderState s_cam(
    pangolin::ProjectionMatrix(1024, 768, 500, 500, 512, 389, 0.1, 1000),
    pangolin::ModelViewLookAt(0, -0.1, -1.8, 0, 0, 0, 0.0, -1.0, 0.0));
```

`ProjectionMatrix` 的六个参数是（宽, 高, fx, fy, cx, cy, near, far）；`ModelViewLookAt` 是（相机位置, 看向的点, 上方向）。这几行在第 3 讲已经出现过，本讲只是把点云喂进去。

窗口里可以拖动旋转、滚轮缩放；视差图会先在 OpenCV 窗口里显示，按一次键后才弹出点云窗口。

---

## 六、RGB-D：深度图 + 位姿拼点云

### 1. 数据格式

| 文件 | 内容 |
| --- | --- |
| `color/1.png` … `5.png` | 640×480 彩色图（BGR 三通道） |
| `depth/1.pgm` … `5.pgm` | 640×480 深度图，16 位无符号，单位毫米 |
| `pose.txt` | 每行 7 个数： t_x t_y t_z q_x q_y q_z q_w |

`pose.txt` 的格式是 TUM RGB-D 数据集的标准格式，**四元数在最后，且虚部在前、实部在后**：

```cpp
Eigen::Quaterniond(data[6], data[3], data[4], data[5]);
//                    w         x        y        z
```

这里非常容易写错。Eigen 的构造函数是 `Quaterniond(w, x, y, z)`，而文件里是 $q_x, q_y, q_z, q_w$ 的顺序，所以要把 `data[6]`（第 7 个数）放在第一参数。写反了不会报错，但点云会变成一团乱麻。

### 2. 反投影与拼接

```cpp
unsigned int d = depth.ptr<unsigned short>(v)[u];   // 深度，单位 mm
if (d == 0) continue;                               // 0 表示无有效测量

point[2] = double(d) / depthScale;                  // depthScale = 1000，mm → m
point[0] = (u - cx) * point[2] / fx;
point[1] = (v - cy) * point[2] / fy;
Eigen::Vector3d pointWorld = T * point;             // 相机系 → 世界系
```

注意 `depthScale = 1000.0`：TUM 的深度图单位是毫米，而内参是按米标定的，不除 1000 深度会大 1000 倍。

`T * point` 用的是 Sophus 的 `SE3d` 与 `Eigen::Vector3d` 的重载（等价于 $Rp + t$），这正是第 4 讲的内容在真实数据上的应用。

### 3. 颜色打包

```cpp
Vector6d p;                       // 6 维：xyz + rgb
p.head<3>() = pointWorld;
p[5] = color.data[v * color.step + u * color.channels()];       // B
p[4] = color.data[v * color.step + u * color.channels() + 1];   // G
p[3] = color.data[v * color.step + u * color.channels() + 2];   // R
```

`Vector6d` 的前三维是坐标，后三维是颜色。显示时：

```cpp
glColor3d(p[3] / 255.0, p[4] / 255.0, p[5] / 255.0);   // R, G, B
```

`p[3]` 存的是红、`p[5]` 存的是蓝，和 OpenCV 的 BGR 顺序正好相反——打包时已经倒过来了，所以显示时直接按 RGB 用即可。

### 4. 实测结果

```text
$ ./run.sh rgbd
转换图像中: 1
转换图像中: 2
转换图像中: 3
转换图像中: 4
转换图像中: 5
点云共有1081843个点.
```

5 帧共 $5 \times 640 \times 480 = 1{,}536{,}000$ 个像素，有效点 1,081,843，约 **70%**。剩下的 30% 是 `d == 0` 的无效深度（遮挡、反光、超出量程）。

Pangolin 窗口里能看到完整的房间重建：餐桌、几把椅子、窗帘和地板都在正确的位置上——这就是 RGB-D SLAM 里"稠密建图"的雏形。

![RGB-D 点云拼接结果](pointcloud.png)

> 截图由 `./run.sh rgbd` 实际运行后抓取，不是示意图。

---

## 七、CMake 与构建

### 1. 章级构建（一次编三个）

```bash
cd ~/桌面/SLAM_Learning_for_myself/code/lecture_05
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 10
```

产物在：

```text
build/image_basics/imageBasics
build/image_basics/undistortImage
build/stereo/stereoVision
build/rgbd/joinMap
```

### 2. 子目录单独构建

```bash
cd ~/桌面/SLAM_Learning_for_myself/code/lecture_05/image_basics
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
./build/imageBasics ubuntu.png
```

产物在 `image_basics/build/imageBasics`。可执行文件**就在源码目录的下一级**，所以工作目录很容易搞混（见第八节）。

### 3. 对上游 CMake 的修改

原书的子目录 `CMakeLists.txt` 依赖父目录做 `find_package(OpenCV)`，一旦在子目录里单独 `cmake` 就会报 `fatal error: opencv2/core/core.hpp: 没有那个文件或目录`。现在的做法是让三个子目录**各自自包含**：

| 文件 | 修改 |
| --- | --- |
| 章级 `CMakeLists.txt` | `3.16`；C++17；`slam_find_local(Eigen3)` + `find_package(OpenCV)`，子目录 `add_subdirectory` |
| `image_basics/CMakeLists.txt` | 自己 `find_package(OpenCV)` + `include_directories` |
| `stereo/CMakeLists.txt` | 自己找 Eigen3、OpenCV、Pangolin |
| `rgbd/CMakeLists.txt` | 自己找 Eigen3、OpenCV、Sophus、Pangolin，并链接 `Sophus::Sophus` |

**为什么必须 C++17**：Sophus 1.22+ 的头文件用了 C++17 特性，`-std=c++11` 下 `rgbd` 会直接编译失败。

**为什么链接 `Sophus::Sophus`**：新版 Sophus 是 header-only，只导出导入目标，不再提供 `${Sophus_INCLUDE_DIRS}` 变量；只写 `include_directories` 拿不到路径。

### 4. 新旧 CMake 写法对照

```cmake
# 老式：全局变量，会污染所有目标
find_package(OpenCV REQUIRED)
include_directories(${OpenCV_INCLUDE_DIRS})
target_link_libraries(joinMap ${OpenCV_LIBS})

# 现代：目标级，依赖关系清晰
target_link_libraries(joinMap PRIVATE OpenCV::opencv_core Sophus::Sophus)
```

本工程为了贴近书本保留了老式写法，但在子目录里补齐了 `find_package`，保证"章级构建"和"子目录构建"都能通过。

---

## 八、运行与路径约定

### 1. 每个程序的工作目录

| 程序 | 读取的文件 | 必须在哪运行 |
| --- | --- | --- |
| `imageBasics` | `argv[1]` | 任意（传相对路径时以当前目录为准） |
| `undistortImage` | `./distorted.png` | `image_basics/` |
| `stereoVision` | `./left.png`、`./right.png` | `stereo/` |
| `joinMap` | `./pose.txt`、`./color/`、`./depth/` | `rgbd/` |

### 2. 三种构建方式下的执行路径

| 当前目录 | 章级构建 | 子目录构建 |
| --- | --- | --- |
| `code/lecture_05/` | `./build/image_basics/imageBasics image_basics/ubuntu.png` | — |
| `code/lecture_05/image_basics/` | `../build/image_basics/imageBasics ubuntu.png` | `./build/imageBasics ubuntu.png` |
| `code/lecture_05/image_basics/build/` | — | `./imageBasics ../ubuntu.png` |

**规律**：`build/` 是目录名，不是可执行文件名；`./` 后面必须跟当前目录里真实存在的名字。

### 3. 最省心的做法

```bash
./run.sh rgbd
```

脚本内部会 `cd` 到 `rgbd/` 再执行章级的 `build/rgbd/joinMap`（或子目录的 `build/joinMap`），所以不用记任何相对路径。

---

## 九、本讲遇到的问题与处理

### 1. `fatal error: opencv2/core/core.hpp: 没有那个文件或目录`

- **现象**：在 `image_basics/` 里单独 `cmake ..` + `make`，编译到 `#include <opencv2/core/core.hpp>` 就失败。
- **原因**：子目录的 `CMakeLists.txt` 没有 `find_package(OpenCV)`，它依赖父目录，而单独构建时父目录根本没参与。
- **关键点**：`make` 只是照着已有的 Makefile 编译，**不会重新找包**。之前那份 `CMakeCache.txt` 是在旧配置下生成的，里面没有 OpenCV 路径。
- **解决**：`rm -rf build` 后重新 `cmake -B build`（配合已修好的子目录 `find_package`）。

### 2. `builds` 和 `build` 是两个目录

- **现象**：`-bash: ./build/imageBasics: 未找到命令`，或者 `imread` 报 `can't open/read file`。
- **原因**：手滑多打一个 `s`，建成了 `builds/`；或者终端还停在**已经被删除**的目录里（提示符照常显示，但 `ls` 会报错）。
- **解决**：统一用 `build`；删掉 `builds`（`.gitignore` 已补上 `**/builds/`）；怀疑时先 `pwd && ls`。

### 3. `请在有pose.txt的目录下运行此程序`

- **现象**：`joinMap` 直接返回 1。
- **原因**：`./pose.txt` 是相对当前目录的，而当前目录是 `rgbd/builds`，`pose.txt` 在上一级。
- **解决**：`cd rgbd` 再跑，或用 `./run.sh rgbd`。

### 4. `symbol lookup error: /snap/core20/.../libpthread.so.0: undefined symbol: __libc_pthread_init`

这是本讲最隐蔽的一个，**和代码完全无关**。

- **现象**：程序能打印"图像宽为…"，但 `imshow` 一初始化就崩。
- **原因**：VSCode 是 snap 安装的（`/snap/bin/code`），它的集成终端会带上

  ```text
  GTK_PATH=/snap/code/260/usr/lib/x86_64-linux-gnu/gtk-3.0
  ```

  GTK 按 `GTK_PATH` 加载模块，而 snap 里的 GTK 模块是用它自带的 **glibc 2.31** 编的；系统程序用的是 **glibc 2.39**，两者一混，加载器就找不到 `__libc_pthread_init`。

- **定位**：`env | grep -i gtk_path`；再逐个变量二分测试。
- **解决**：在 `~/.bashrc` 里加

  ```bash
  unset GTK_PATH
  unset LD_LIBRARY_PATH
  ```

  或临时 `env -u GTK_PATH ./build/imageBasics ubuntu.png`。

- **教训**：错误里出现 `snap`、`GLIBC`、`symbol lookup`，先怀疑环境，别改代码。

### 5. `pkg-config --modversion pangolin` 找不到

- **原因**：Pangolin 0.9.6 不安装 `pangolin.pc`。
- **解决**：判断是否装好用 `ls "$SLAM_ENV_ROOT/lib/cmake/Pangolin/PangolinConfig.cmake"`，CMake 里用 `find_package(Pangolin REQUIRED)`；先执行 `source environment/setup.bash`。

### 6. `Gtk-Message: Failed to load module "canberra-gtk-module"`

- 缺的是音频事件模块，不影响图像和点云显示。
- 想消掉：`sudo apt install libcanberra-gtk3-module`，否则忽略即可。

### 7. `undistortImage` 没有生成图片

- 原书代码只 `imshow` + `waitKey()`，**不写文件**。想保存得自己加 `cv::imwrite`。

---

## 十、常见错误速查表

| 错误现象 | 阶段 | 根因 | 解决方案 |
| --- | --- | --- | --- |
| `opencv2/core/core.hpp: 没有那个文件或目录` | 编译期 | 子目录没 `find_package(OpenCV)`，或构建缓存过期 | 补 `find_package` + `rm -rf build` 重配 |
| `Could NOT find OpenCV` | 配置期 | 没装 `libopencv-dev` | `sudo apt install libopencv-dev` |
| `Could NOT find Pangolin` | 配置期 | Pangolin 未安装或未激活环境 | 执行 `bash environment/bootstrap.sh` 与 `source environment/setup.bash` |
| `'Sophus/Sophus.hpp' file not found` 或找不到 `sophus/` | 编译期 | 没链接 `Sophus::Sophus` | `target_link_libraries(... Sophus::Sophus)` |
| `imread` 返回空、程序打印"文件xxx不存在" | 运行期 | 工作目录不对 | `cd` 到图片所在目录，或用 `run.sh` |
| `请在有pose.txt的目录下运行此程序` | 运行期 | 当前目录没有 `pose.txt` | 在 `rgbd/` 下运行 |
| `symbol lookup error ... /snap/core20/...` | 运行期 | snap VSCode 的 `GTK_PATH` 污染 | `unset GTK_PATH` / `env -u GTK_PATH` |
| 程序打印完一行就"卡住" | 运行期 | 在等 `waitKey()` | 到窗口里按键，`imageBasics` 要按 3 次 |
| 点云深度整体不对 | 逻辑 | 视差没除 16，或深度没除 1000 | 检查 `convertTo(..., 1/16.0)` 与 `depthScale` |
| 点云颜色偏色 | 逻辑 | BGR/RGB 顺序 | 打包时按 `B,G,R` 写入、显示时按 `R,G,B` 读取 |
| `Failed to load module "canberra-gtk-module"` | 运行期 | 缺音频模块 | 无害，可忽略或装 `libcanberra-gtk3-module` |

---

## 十一、构建与运行

### 1. 环境

```bash
cd ~/桌面/SLAM_Learning_for_myself

bash environment/install-apt-deps.sh base
bash environment/bootstrap.sh
source environment/setup.bash
```

### 2. 章级构建

```bash
cd code/lecture_05

cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
```

产物：

```text
build/image_basics/imageBasics
build/image_basics/undistortImage
build/stereo/stereoVision
build/rgbd/joinMap
```

### 3. CMake 过程

- 章级 `CMakeLists.txt`：`project(lecture_05)`，`find_package(Eigen3)`、`find_package(OpenCV)`，然后 `add_subdirectory(image_basics/stereo/rgbd)`。
- 三个子目录各自 `find_package` 自己的依赖，所以既能从章级构建，也能单独进入子目录构建。
- 配置阶段会打印 `Eigen3_DIR`、`Pangolin_DIR`、`Sophus_DIR`、`OpenCV_DIR`；前三个应指向 `environment/`，OpenCV 指向 `/usr`。

检查依赖来源：

```bash
cmake --build build --target envcheck
```

### 4. 运行

`run.sh` 会自动切到对应子目录，并从章级或子目录 `build/` 查找可执行文件：

```bash
./run.sh imageBasics
./run.sh undistort
./run.sh stereo
./run.sh rgbd
```

`imageBasics` / `undistort` / `stereo` / `rgbd` 都是 GUI 程序，需要图形会话。

### 5. 子目录单独构建

```bash
cd code/lecture_05/image_basics
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
./build/imageBasics ubuntu.png
```

### 6. 清理

```bash
rm -rf build
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build --parallel 8
```

## 十二、学习与调试建议

- **先理解内参的四个数**。遇到"点云形状对但尺度不对"，九成是 $f_x, f_y$ 或深度单位错了；"点云整体偏移"，先检查 $c_x, c_y$。
- **手写一遍去畸变**。理解“反向查表 + 最近邻”之后，再看 `cv::undistort` 会更清楚。
- **注意 OpenCV 的坐标系**：图像坐标原点在左上角， $u$ 向右、 $v$ 向下，与数学上的 $y$ 轴向上相反。点云看起来上下颠倒时，先怀疑这里。
- **双目点云的质量取决于视差图**。`blockSize`、`P1/P2`、`uniquenessRatio` 都会显著影响结果，可以改参数多跑几次对比。
- **RGB-D 的位姿来自外部**（这里是 TUM 提供的 ground truth），真实 SLAM 里位姿要靠前端估计——这正是第 7、8 讲的内容。
- **调试时善用 `run.sh`**。路径问题占了本讲问题的一半，脚本能直接消掉这一类。
- **机器慢就把循环步长改成 2**。`stereoVision.cpp` 第 38 行的注释已经给了提示：`v += 2, u += 2`。
- **点云点数可以作为健康检查**。`joinMap` 正常输出约 108 万点；数量骤降说明深度图没读对（例如没有用 `imread(..., -1)` 读 16 位原始数据）。

---

## 附录 C：手写推导整理

这一组手写页对应第 5 讲的相机部分：针孔模型、像素坐标与内参、外参与畸变、双目与 RGB-D。第 16 页开头还有一小段第 4 讲的左扰动复习，第 19 页末尾则已经开始第 6 讲的状态估计。

### C.1 针孔模型与内参

针孔模型用相似三角形把相机系下的点投到成像平面：

$$
\frac{x'}{f} = \frac{X}{Z},
\qquad
\frac{y'}{f} = \frac{Y}{Z}.
$$

手写页先区分了像素坐标 $(u,v)$、物理成像平面坐标 $(x',y')$ 和相机坐标 $(X,Y,Z)$，再把物理坐标按“每厘米多少像素”换算成像素坐标，得到

$$
u = f_x\frac{X}{Z} + c_x,
\qquad
v = f_y\frac{Y}{Z} + c_y,
$$

其中 $f_x=\alpha f$、 $f_y=\beta f$， $\alpha,\beta$ 是 $x,y$ 方向上的像素/物理单位比例。写成齐次形式就是 $Z [u,v,1]^\top = K [X,Y,Z]^\top$。

![针孔模型与相机坐标](images/handwritten/lec5-01-pinhole.jpg)

图 C-1　针孔模型的相似三角形关系与相机坐标系

![像素坐标、比例因子与内参矩阵](images/handwritten/lec5-02-pixel-intrinsics.jpg)

图 C-2　像素坐标与物理坐标的换算，以及 fx、fy、cx、cy 与 K

### C.2 外参与畸变

世界系点 $P_w$ 先经外参变到相机系：

$$
P = R P_w + t,
$$

再投影：

$$
Z\,P_{uv} = K P = K T P_w.
$$

手写页还给出了径向畸变与切向畸变的多项式，以及“先归一化、再畸变、最后乘内参”的顺序。

![外参、投影与畸变模型](images/handwritten/lec5-03-extrinsics-distortion.jpg)

图 C-3　世界系到相机系的变换、KTPw 与径向/切向畸变

### C.3 双目与 RGB-D

双目部分由左右相机的相似三角形得到

$$
Z = \frac{fb}{d},
$$

其中 $d=u_L-u_R$ 是视差。RGB-D 部分则直接给出每个像素的深度，再用反投影恢复相机系点。页面底部开始出现第 6 讲的状态估计符号。

![双目模型、RGB-D 与第 6 讲开头](images/handwritten/lec5-04-stereo-rgbd.jpg)

图 C-4　双目视差 Z = fb/d、RGB-D 模型，以及第 6 讲状态估计的开头

> 手写页中的公式与正文的推导顺序一致；图片只做了裁切、白平衡和对比度调整。

---

## 十三、总结与补充

- **针孔模型是 SLAM 的入口**：内参 $K$ 把三维点投到像素，反投影把像素还原成三维点，双目和 RGB-D 都是在这种模型上加了"怎么得到深度"。
- **畸变是镜头属性，去畸变是反向映射**：遍历输出图像、按畸变公式回查输入图像，越界补黑。
- **双目靠视差**： $Z = fb/d$，视差除以 16、深度单位换算，是两个最容易忘的常数。
- **RGB-D 靠深度图 + 位姿**：反投影得到相机系点，再乘 $SE(3)$ 变到世界系；`pose.txt` 的四元数顺序是 $q_x q_y q_z q_w$。
- **三个运行约定**：图片路径是相对当前目录的、`build/` 是目录不是程序名、章级构建和子目录构建的产物位置不同。
- **两个环境问题**：snap 版 VSCode 的 `GTK_PATH` 会让 GUI 程序崩溃；Pangolin 0.9.6 没有 `pkg-config` 文件。
- **与后续章节的衔接**：第 6 讲非线性优化、第 7 讲特征点法与视觉里程计都会直接用到本讲的内参模型和反投影公式；第 8 讲的光流、第 9 讲的 BA 里，重投影误差就是"三维点 → 像素"这条计算路径。

本讲要点可以概括为：**相机把三维世界压成二维图像，SLAM 要做的就是从二维图像里把三维结构还原出来**——内参负责"压"的规则，双目和 RGB-D 提供"还原"所需的深度，而位姿负责把不同时刻的局部重建拼到同一个世界里。
