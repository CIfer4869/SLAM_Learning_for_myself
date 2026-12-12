cmake_minimum_required(VERSION 3.10)

project(rgbd LANGUAGES CXX)

if(NOT DEFINED ENV{SLAM_ENV_ROOT})
  message(FATAL_ERROR "未激活 environment/：先执行 source environment/setup.bash")
endif()
get_filename_component(SLAM_REPO_ROOT "$ENV{SLAM_ENV_ROOT}" DIRECTORY)
include("${SLAM_REPO_ROOT}/code/cmake/SlamLocal.cmake")

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# 单独构建本目录时需要的依赖；从章级目录构建时这些 find_package 会命中缓存
slam_find_local(Eigen3)
include_directories(${EIGEN3_INCLUDE_DIR})

find_package(OpenCV REQUIRED)
message(STATUS "OpenCV_DIR=${OpenCV_DIR}")
include_directories(${OpenCV_INCLUDE_DIRS})

slam_find_local(Sophus)
slam_find_local(Pangolin)
include_directories(${Pangolin_INCLUDE_DIRS})

add_executable(joinMap joinMap.cpp)
# Sophus 1.22+ 只导出 Sophus::Sophus 导入目标，必须显式链接才会带上 sophus/ 头文件目录
target_link_libraries(joinMap ${OpenCV_LIBS} ${Pangolin_LIBRARIES} Sophus::Sophus)
