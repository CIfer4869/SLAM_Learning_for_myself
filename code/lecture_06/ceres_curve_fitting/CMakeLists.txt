# ====================================================================
# CMakeLists.txt - Ceres 曲线拟合示例
# 本配置适配 Ceres Solver 2.x (>=2.0) 与现代 CMake (>=3.16)。
# 与原书（基于Ceres 1.x）的主要区别在于使用导入目标 Ceres::ceres，
# 而非已弃用的 ${CERES_INCLUDE_DIRS} 变量。
# ====================================================================

cmake_minimum_required(VERSION 3.16) # 使用3.16+以更好地支持导入目标等现代特性

project(ceresCurveFitting LANGUAGES CXX) # 项目名称清晰表明用途

if(NOT DEFINED ENV{SLAM_ENV_ROOT})
  message(FATAL_ERROR "未激活 environment/：先执行 source environment/setup.bash")
endif()
get_filename_component(SLAM_REPO_ROOT "$ENV{SLAM_ENV_ROOT}" DIRECTORY)
include("${SLAM_REPO_ROOT}/code/cmake/SlamLocal.cmake")

# --- C++ 标准设置 ---
set(CMAKE_CXX_STANDARD 17)          # 使用C++17，兼容Ceres 2.x
set(CMAKE_CXX_STANDARD_REQUIRED ON) # 强制要求使用指定标准
set(CMAKE_CXX_EXTENSIONS OFF)       # 禁用编译器扩展，保证可移植性

# --- 查找依赖包 ---
# OpenCV 仍使用传统变量方式，这在多数发行版中是标准做法
find_package(OpenCV REQUIRED)
message(STATUS "OpenCV_DIR=${OpenCV_DIR}")
# Ceres 2.x 官方推荐方式：查找后直接使用导入目标 Ceres::ceres
slam_find_local(Ceres)

# --- 定义可执行目标 ---
add_executable(ceresCurveFitting ceresCurveFitting.cpp)

# --- 链接库与包含目录 ---
# 关键：链接导入目标 Ceres::ceres。它会自动传递Ceres及其所有依赖
# （如Eigen, glog, gflags等）的头文件路径和链接库，无需再手动设置
# CERES_INCLUDE_DIRS（该变量在Ceres 2.x中已不再提供）。
target_link_libraries(ceresCurveFitting
    Ceres::ceres
    ${OpenCV_LIBS}
)

# OpenCV的头文件路径仍需手动指定给目标（使用PRIVATE限定作用域）
target_include_directories(ceresCurveFitting PRIVATE ${OpenCV_INCLUDE_DIRS})

slam_add_envcheck()
