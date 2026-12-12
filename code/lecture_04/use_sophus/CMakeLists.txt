cmake_minimum_required(VERSION 3.16)

project(useSophus LANGUAGES CXX)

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

slam_find_local(Eigen3)
slam_find_local(Sophus)

add_executable(useSophus useSophus.cpp)
# Sophus::Sophus 会带上自己的头文件目录和 Eigen 依赖
target_link_libraries(useSophus PRIVATE Sophus::Sophus Eigen3::Eigen)

slam_add_envcheck()
