# 工具链与 CMake

> 返回 [速查索引](README.md)。对应第 1~2 讲。

## 一、第 1~2 讲：工具链与 CMake

这两讲没有“库函数”，真正要记的是一组**命令和构建规则**。它们是后面所有示例能跑起来的前提，单独列一节，避免和数学函数混在一起。

### 1.1 从源码到可执行文件

```bash
# 最小编译：不指定输出名，生成 a.out
g++ main.cpp

# 指定输出名（推荐）
g++ main.cpp -o main

# 指定 C++ 标准（Sophus 1.22+ 要求 C++17）
g++ main.cpp -o main -std=c++17 -O2

# 手动指定头文件与库（以第 3 讲 use_eigen 为例，纯头文件库，无需 -l）
g++ eigenMatrix.cpp -o eigenMatrix -std=c++17 -I/usr/include/eigen3

# 用 pkg-config 自动拿 OpenCV 的编译/链接参数
g++ imageBasics.cpp -o imageBasics -std=c++17 \
    $(pkg-config --cflags --libs opencv4)
```

| 参数 | 作用 |
| --- | --- |
| `-o name` | 指定输出文件名 |
| `-std=c++17` | 指定语言标准 |
| `-O2` / `-O3` | 优化级别，Release 常用 |
| `-g` | 生成调试信息，gdb 断点需要 |
| `-Wall -Wextra` | 打开常用警告 |
| `-I<dir>` | 追加头文件搜索目录 |
| `-L<dir>` | 追加库文件搜索目录 |
| `-l<name>` | 链接库，如 `-lopencv_core` |
| `-pthread` | 链接 pthread（多线程或某些库需要） |

> **`-I` 与 `-L` 的区别**：`-I` 找 `#include` 的头文件；`-L` 找链接阶段的 `.so` / `.a`。只写 `-I` 不写 `-l`，会出现 `undefined reference`。

**程序入口与命令行参数**

每个示例的入口都是：

```cpp
int main(int argc, char **argv)
```

- `argc`：argument count，命令行参数个数，程序名本身也算一个；
- `argv`：argument vector，参数字符串数组，`char** argv` 等价于 `char* argv[]`；
- `argv[1]` 是第一个用户参数。`imageBasics` 就是用它接收图片路径：

  ```bash
  ./build/imageBasics image_basics/ubuntu.png
  ```

  此时 `argc == 2`，`argv[1]` 指向 `image_basics/ubuntu.png`。

### 1.2 CMake 最小工程

```cmake
cmake_minimum_required(VERSION 3.10)   # 书本老写法是 2.8，已弃用
project(hello_slam)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# 可执行文件：源文件列表 → 目标名
add_executable(main main.cpp)

# 静态库：libhello.a
add_library(hello STATIC libhello.cpp)

# 链接：把 hello 链到 useHello
add_executable(useHello useHello.cpp)
target_link_libraries(useHello hello)

# 外部依赖
find_package(Eigen3 REQUIRED)
find_package(OpenCV REQUIRED)
find_package(Pangolin REQUIRED)
find_package(Sophus REQUIRED)

# 本机 OpenCV 4.6 / Pangolin 0.9.6 导出的是变量，不是带命名空间的 target
include_directories(${OpenCV_INCLUDE_DIRS})
# Pangolin 的头文件路径由 pango_* 导入目标自动携带，不需要额外 include_directories

target_link_libraries(useHello
    Eigen3::Eigen          # Eigen 提供命名空间导入目标
    ${OpenCV_LIBS}         # opencv_core、opencv_highgui ...
    ${Pangolin_LIBRARIES}  # pango_core、pango_display ...
    Sophus::Sophus)        # Sophus 提供命名空间导入目标
```

标准构建流程（外部构建，产物不污染源码目录）：

```bash
cmake -B build -DCMAKE_BUILD_TYPE=Release   # 配置：读 CMakeLists.txt，生成 build/
cmake --build build --parallel 8            # 编译
./build/main                                # 运行
```

| 命令 / 变量 | 作用 |
| --- | --- |
| `cmake -B build` | 指定构建目录，等价于 `mkdir build && cd build && cmake ..` |
| `-DCMAKE_BUILD_TYPE=Release` | 优化版；`Debug` 带 `-g`，`RelWithDebInfo` 两者兼有 |
| `cmake --build build -j8` | 并行编译，`-j` 后是核数 |
| `cmake --install build` | 安装（需要写 `/usr/local` 时加 `sudo`） |
| `rm -rf build` | 彻底重来，解决“缓存里还是旧配置”的问题 |
| `${CMAKE_CXX_STANDARD}` | 语言标准 |
| `target_include_directories(t PRIVATE dir)` | 给目标加头文件目录（比全局 `include_directories` 干净） |
| `target_link_libraries(t PRIVATE lib)` | 给目标加链接库 |

### 1.3 静态库与动态库

| 类型 | 产物 | 链接时机 | 特点 |
| --- | --- | --- | --- |
| 静态库 | `libhello.a`（`add_library(hello STATIC ...)`） | 编译期打包进可执行文件 | 体积大、部署简单、改库要重编 |
| 动态库 | `libhello.so`（`SHARED`） | 运行时加载 | 体积小、可共享、需保证运行环境有该 `.so` |

排查动态库是否找得到：

```bash
ldd ./main                 # 看程序依赖哪些 .so，有没有 not found
sudo ldconfig              # 装完新库后刷新缓存
```

### 1.4 路径与运行的三个约定

1. **相对路径是相对“当前工作目录”，不是相对源码或可执行文件**。`./distorted.png` 解析到执行命令时的目录。
2. **`build/` 是目录名，不是程序名**。`./build/imageBasics` 里的 `imageBasics` 需要真实存在。
3. **章级构建与子目录构建，产物位置不同**。`code/lecture_05/build/rgbd/joinMap` 与 `code/lecture_05/rgbd/build/joinMap` 是两个文件。

```bash
pwd && ls          # 路径异常时，pwd 与 ls 给出当前目录和文件列表
```

### 1.5 常见错误

- `undefined reference to std::cout`：用了 `gcc` 而不是 `g++`，C++ 标准库没链上。
- `'xxx' was not declared in this scope`：缺 `#include` 或拼错命名空间。
- 改了 `CMakeLists.txt` 仍报旧错：`CMakeCache.txt` 过期，`rm -rf build` 重配。
- CMake 报 `No SOURCES given to target`：`add_executable` 里源文件名为空或拼错。
- `CMake Deprecation Warning`：`cmake_minimum_required(VERSION 2.8)` 太老，改 `3.10` 以上。
- 找不到 Pangolin 的 `pkg-config`：0.9.6 只装 CMake config，`find_package(Pangolin REQUIRED)` 可用，`pkg-config pangolin` 不可用。

---

### 1.6 `.cpp`、`.o`、`.a`、CMake、Makefile、build 的关系

先给结论：

```text
.cpp / .h / CMakeLists.txt        源码与构建描述
        │  cmake -S . -B build
        ▼
build/Makefile                    生成的构建规则（不要手改）
        │  make / cmake --build
        ▼
g++ -c                            编译
        │
        ▼
.o                                目标文件（机器码，未链接）
        │  ar rcs
        ▼
.a                                静态库（多个 .o 的归档）
        │  g++（链接）
        ▼
可执行文件                        运行时加载 .so（如果有）
```

完整目录关系：

```text
code/lecture_01_02/
├── main.cpp
├── libhello.cpp
├── hello.h
├── useHello.cpp
├── CMakeLists.txt
└── build/                  # 由 cmake 生成，不是源码
    ├── CMakeCache.txt      # 配置缓存
    ├── CMakeFiles/         # CMake 内部文件
    ├── Makefile            # 生成的构建规则
    ├── main.o
    ├── libhello.a
    ├── helloslam
    └── useHello
```

#### 1.6.1 每一类文件是什么

| 文件/目录 | 谁生成 | 作用 | 是否提交 |
| --- | --- | --- | --- |
| `.cpp` / `.cc` | 人写 | C++ 源文件，一个编译单元 | 是 |
| `.h` / `.hpp` | 人写 | 声明、类型、inline 函数 | 是 |
| `CMakeLists.txt` | 人写 | 描述目标、源文件、依赖、编译选项 | 是 |
| `Makefile` | CMake | 调用编译器/链接器的规则 | 否 |
| `build/` | CMake + make | 构建目录，放缓存、`.o`、库、可执行文件 | 否 |
| `.o` | 编译器 | 目标文件，包含机器码和符号，尚未解析外部符号 | 否 |
| `.a` | `ar` / CMake | 静态库，多个 `.o` 的归档 | 否 |
| `.so` | 链接器 | 共享库，运行时加载 | 否 |
| 可执行文件 | 链接器 | 最终程序 | 否 |
| `CMakeCache.txt` | CMake | 缓存变量；配置异常时先删它 | 否 |

#### 1.6.2 手工命令与 CMake 的对应

手工分步编译：

```bash
# 1. 编译：.cpp → .o
g++ -std=c++17 -c main.cpp -o main.o
g++ -std=c++17 -c libhello.cpp -o libhello.o
g++ -std=c++17 -c useHello.cpp -o useHello.o

# 2. 打包静态库：.o → .a
ar rcs libhello.a libhello.o

# 3. 链接：.o + .a → 可执行文件
g++ main.o -o main
g++ useHello.o libhello.a -o useHello
```

也可以写成：

```bash
g++ useHello.o -L. -lhello -o useHello
```

`-L.` 告诉链接器在当前目录找库，`-lhello` 找 `libhello.a` 或 `libhello.so`。

对应的 CMake 写法：

```cmake
add_executable(helloslam main.cpp)          # 编译 + 链接成可执行文件
add_library(hello STATIC libhello.cpp)      # 编译 libhello.o + 打包 libhello.a
add_executable(useHello useHello.cpp)       # 编译 + 链接
target_link_libraries(useHello PRIVATE hello)  # 链接 libhello.a
```

CMake 实际执行的仍然是 `g++ -c`、`ar`、`g++`，只是把命令和依赖关系写进了 `CMakeLists.txt`。

#### 1.6.3 `gcc` 与 `g++`

- `gcc` 是 C 编译器驱动；`g++` 是 C++ 编译器驱动。
- 编译 `.cpp` 时两者都能调用 C++ 前端，但**链接 C++ 程序时优先用 `g++`**，否则可能缺少 `libstdc++`，出现 `undefined reference to std::...`。
- 本仓库统一用 `g++`，CMake 中通过 `project(... LANGUAGES CXX)` 让 CMake 选择 C++ 编译器。

#### 1.6.4 `-I`、`-L`、`-l` 的区别

| 参数 | 阶段 | 作用 | 典型错误 |
| --- | --- | --- | --- |
| `-I<dir>` | 编译 | 找 `#include` 的头文件 | `fatal error: xxx.h: No such file` |
| `-L<dir>` | 链接 | 找 `.a` / `.so` | `cannot find -lxxx` |
| `-l<name>` | 链接 | 链接 `lib<name>.a` / `lib<name>.so` | `undefined reference to ...` |

头文件只提供**声明**，库提供**定义**。只写 `-I` 不写 `-l`，编译能过，链接会失败。

#### 1.6.5 静态库与共享库

| 类型 | 产物 | 链接后 | 运行时 |
| --- | --- | --- | --- |
| 静态库 | `libhello.a` | 代码被复制进可执行文件 | 不需要 `.a` |
| 共享库 | `libg2o_core.so` | 可执行文件只记录依赖 | 需要 `.so` 在 RUNPATH / `LD_LIBRARY_PATH` 中 |

本仓库中：

- `libhello.a` 是静态库，链接进 `useHello`；
- Pangolin、g2o 是共享库，运行时通过 RUNPATH 找 `environment/lib`；
- Ceres 是静态库 `libceres.a`。

#### 1.6.6 编译错误与链接错误

| 阶段 | 典型信息 | 常见原因 |
| --- | --- | --- |
| 预处理/编译 | `xxx.h: No such file` | 缺 `-I`、没 `find_package` |
| 编译 | `expected ';'`、`no matching function` | 语法/类型/标准不对 |
| 链接 | `undefined reference to ...` | 缺 `.o`、缺 `-l`、链接顺序不对 |
| 运行 | `error while loading shared libraries` | 找不到 `.so`，检查 RUNPATH |

#### 1.6.7 一句话记忆

```text
CMakeLists.txt 是“怎么构建”的说明；
build/Makefile 是 CMake 生成的“施工单”；
g++ 把 .cpp 变成 .o；
ar 把 .o 打成 .a；
g++ 再把 .o/.a/.so 链接成可执行文件。
```
