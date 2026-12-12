# Pangolin 可视化

> 返回 [速查索引](README.md)。对应第 3、5 讲。

## 七、第 3 / 5 讲：Pangolin 三维可视化

Pangolin 负责“把点云、坐标系、轨迹画出来”。它的接口不多，结构比较固定：**建窗口 → 建相机 → 建视图 → 循环绘制**。

### 7.1 最小窗口

```cpp
#include <pangolin/pangolin.h>

pangolin::CreateWindowAndBind("Point Cloud Viewer", 1024, 768);
glEnable(GL_DEPTH_TEST);                         // 开启深度测试，否则前后遮挡错乱
glEnable(GL_BLEND);
glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
```

| 函数 | 参数 | 作用 |
| --- | --- | --- |
| `CreateWindowAndBind(name, w, h)` | 窗口名、宽、高 | 创建 OpenGL 窗口并绑定上下文 |
| `glEnable(GL_DEPTH_TEST)` | — | 深度测试，3D 显示必开 |
| `glBlendFunc(src, dst)` | — | 混合模式，半透明/抗锯齿时用 |

### 7.2 相机：投影矩阵 + 观察矩阵

```cpp
pangolin::OpenGlRenderState s_cam(
    pangolin::ProjectionMatrix(1024, 768, 500, 500, 512, 389, 0.1, 1000),
    pangolin::ModelViewLookAt(0, -0.1, -1.8, 0, 0, 0, 0.0, -1.0, 0.0)
);
```

`ProjectionMatrix(w, h, fu, fv, u0, v0, zNear, zFar)` 的 8 个参数：

| 参数 | 含义 | 本讲值 |
| --- | --- | --- |
| `w, h` | 视口宽高（像素） | 1024, 768 |
| `fu, fv` | 焦距（像素） | 500, 500 |
| `u0, v0` | 主点 | 512, 389 |
| `zNear, zFar` | 近/远裁剪面 | 0.1, 1000 |

`ModelViewLookAt(ex, ey, ez, cx, cy, cz, ux, uy, uz)`：

- 前三个：相机位置；
- 中三个：看向的目标点；
- 后三个：上方向。也可以传常量 `pangolin::AxisY` / `AxisZ`。

> 这里的 `ProjectionMatrix` 和真实相机内参不是一回事：它只决定**显示**的透视效果，不参与几何计算。点云坐标本身已经由 K 算好。

### 7.3 视图、布局与交互

```cpp
pangolin::View &d_cam = pangolin::CreateDisplay()
    .SetBounds(0.0, 1.0, pangolin::Attach::Pix(175), 1.0, -1024.0f / 768.0f)
    .SetHandler(new pangolin::Handler3D(s_cam));
```

| 调用 | 含义 |
| --- | --- |
| `CreateDisplay()` | 创建一个视图 |
| `SetBounds(bottom, top, left, right, aspect)` | 归一化坐标布局；`Attach::Pix(175)` 表示左边留 175 像素给面板 |
| `aspect` | 宽高比，负值表示“保持比例” |
| `SetHandler(new Handler3D(s_cam))` | 绑定鼠标交互：拖动旋转、滚轮缩放、中键平移 |

`Attach` 的两种常用写法：

```cpp
pangolin::Attach::Pix(175);    // 固定 175 像素
pangolin::Attach::Frac(0.2);   // 占 20%
```

### 7.4 绘制循环

```cpp
glClearColor(1.0f, 1.0f, 1.0f, 1.0f);      // 白色背景，循环外设一次即可

while (!pangolin::ShouldQuit()) {
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);

    d_cam.Activate(s_cam);                 // 切到该视图的相机

    glPointSize(2);
    glBegin(GL_POINTS);
    for (const auto &p : pointcloud) {
        // 4 维点云：p[3] 是 0~1 灰度；6 维点云：改为 p[3]/255, p[4]/255, p[5]/255
        glColor3f(p[3], p[3], p[3]);
        glVertex3d(p[0], p[1], p[2]);
    }
    glEnd();

    pangolin::FinishFrame();               // 提交绘制、处理事件
    usleep(5000);                           // 5 ms，避免空转占满 CPU
}
```

| 函数 | 作用 |
| --- | --- |
| `ShouldQuit()` | 窗口关闭/按 Esc 时返回 true |
| `d_cam.Activate(s_cam)` | 激活视图并应用相机矩阵 |
| `glClear` | 清颜色/深度缓冲 |
| `glClearColor(r,g,b,a)` | 设背景色，应在 `glClear` 前调用 |
| `glPointSize(n)` | 点大小 |
| `glBegin(GL_POINTS)` / `glEnd()` | 立即模式绘制点 |
| `glColor3f/glColor3d` | 设置当前颜色 |
| `glVertex3d(x,y,z)` | 提交一个顶点 |
| `FinishFrame()` | 交换缓冲、处理交互事件 |
| `usleep(us)` | 微秒级休眠，需 `<unistd.h>` |

> 立即模式（`glBegin/glEnd`）在点数上百万时很慢，但教学够用。工程里会用 VBO/VAO 或 Pangolin 的 `glDraw` 系列。本讲 RGB-D 约 108 万点，能拖动但不算流畅。

### 7.5 点云绘制函数模板

双目（`Vector4d`，第四维是灰度）：

```cpp
void showPointCloud(
    const std::vector<Eigen::Vector4d,
                      Eigen::aligned_allocator<Eigen::Vector4d>> &pointcloud) {

    if (pointcloud.empty()) {
        std::cerr << "Point cloud is empty!" << std::endl;
        return;
    }

    pangolin::CreateWindowAndBind("Point Cloud Viewer", 1024, 768);
    glEnable(GL_DEPTH_TEST);
    glEnable(GL_BLEND);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

    pangolin::OpenGlRenderState s_cam(
        pangolin::ProjectionMatrix(1024, 768, 500, 500, 512, 389, 0.1, 1000),
        pangolin::ModelViewLookAt(0, -0.1, -1.8, 0, 0, 0, 0.0, -1.0, 0.0));

    pangolin::View &d_cam = pangolin::CreateDisplay()
        .SetBounds(0.0, 1.0, pangolin::Attach::Pix(175), 1.0, -1024.0f / 768.0f)
        .SetHandler(new pangolin::Handler3D(s_cam));

    glClearColor(1.0f, 1.0f, 1.0f, 1.0f);

    while (!pangolin::ShouldQuit()) {
        glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
        d_cam.Activate(s_cam);

        glPointSize(2);
        glBegin(GL_POINTS);
        for (const auto &p : pointcloud) {
            glColor3f(p[3], p[3], p[3]);   // 灰度
            glVertex3d(p[0], p[1], p[2]);
        }
        glEnd();

        pangolin::FinishFrame();
        usleep(5000);
    }
}
```

RGB-D（`Vector6d`，后三维是 RGB）：

```cpp
for (const auto &p : pointcloud) {
    glColor3d(p[3] / 255.0, p[4] / 255.0, p[5] / 255.0);
    glVertex3d(p[0], p[1], p[2]);
}
```

### 7.6 面板与 OpenGL 矩阵（第 3 讲 `visualizeGeometry`）

```cpp
const int UI_WIDTH = 500;

pangolin::Var<RotationMatrix> rotation_matrix("ui.R", RotationMatrix());
pangolin::Var<TranslationVector> translation_vector("ui.t", TranslationVector());
pangolin::Var<TranslationVector> euler_angles("ui.rpy", TranslationVector());
pangolin::Var<QuaternionDraw> quaternion("ui.q", QuaternionDraw());

pangolin::CreatePanel("ui")
    .SetBounds(0.0, 1.0, 0.0, pangolin::Attach::Pix(UI_WIDTH));
```

| 接口 | 作用 |
| --- | --- |
| `pangolin::Var<T>("panel.name", initial)` | 在面板里创建一个可显示的变量 |
| `CreatePanel("ui")` | 创建面板，名字要和 `Var` 前缀一致 |
| `SetBounds(...)` | 面板布局 |

读取 Pangolin 的 4×4 矩阵：

```cpp
pangolin::OpenGlMatrix matrix = s_cam.GetModelViewMatrix();

Eigen::Matrix4d m;
for (int i = 0; i < 4; ++i)
    for (int j = 0; j < 4; ++j)
        m(i, j) = matrix.m[j * 4 + i];   // OpenGL 列主序：array[col*4 + row]
```

`OpenGlMatrix::m` 是**列主序**（OpenGL 约定）：第 `j` 列第 `i` 行的元素在 `m[j*4+i]`。按上面的写法直接得到 Eigen 行主序矩阵，不需要再转置。

其他常用绘制：

```cpp
pangolin::glDrawColouredCube();          // 彩色立方体
pangolin::glDrawAxis(1.0);               // 坐标轴
pangolin::glDrawFrustum(Kinv, w, h, T_cw, scale); // 相机视锥，Kinv = K.inverse()
glLineWidth(3);
glBegin(GL_LINES);
glVertex3f(0, 0, 0); glVertex3f(10, 0, 0);
glEnd();
```

### 7.7 Pangolin 常见错误

| 现象 | 原因 | 解决 |
| --- | --- | --- |
| 窗口一片黑/看不到点 | 没开深度测试、相机位置不对、点坐标量级不对 | `glEnable(GL_DEPTH_TEST)`，调 `ModelViewLookAt` |
| 点云上下颠倒 | 图像 v 向下，点云 y 也可能向下 | 检查反投影符号，或显示时翻转 |
| 拖不动/不能缩放 | 没 `SetHandler(new Handler3D(s_cam))` | 添加 `SetHandler` |
| 程序卡在窗口 | 没按 Esc/关闭窗口 | `ShouldQuit()` 才会退出 |
| 编译报 TIFF 未定义引用 | Pangolin 链接依赖缺失 | 链接时保留 `-ltiff` 或修 CMake |
| `pkg-config --modversion pangolin` 找不到 | 0.9.6 不装 `.pc` | 用 `find_package(Pangolin REQUIRED)` |
| `symbol lookup error ... snap ...` | `GTK_PATH` 污染 | `unset GTK_PATH` / `env -u GTK_PATH` |
| 中文注释乱码 | 字体不支持中文 | 用英文标签，或配置字体 |

---
