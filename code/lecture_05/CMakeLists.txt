cmake_minimum_required(VERSION 3.16)

project(lecture_05 LANGUAGES CXX)

if(NOT DEFINED ENV{SLAM_ENV_ROOT})
  message(FATAL_ERROR "未激活 environment/：先执行 source environment/setup.bash")
endif()
get_filename_component(SLAM_REPO_ROOT "$ENV{SLAM_ENV_ROOT}" DIRECTORY)
include("${SLAM_REPO_ROOT}/code/cmake/SlamLocal.cmake")

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

# 子目录各自 find_package，单独构建子目录时也能工作
slam_find_local(Eigen3)
find_package(OpenCV REQUIRED)
message(STATUS "OpenCV_DIR=${OpenCV_DIR}")

add_subdirectory(image_basics)
add_subdirectory(stereo)
add_subdirectory(rgbd)

slam_add_envcheck()
