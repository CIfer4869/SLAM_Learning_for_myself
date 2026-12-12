cmake_minimum_required(VERSION 3.16)

project(useGeometry LANGUAGES CXX)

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

# Eigen 由 environment/ 提供，不再硬编码 /usr/include/eigen3
slam_find_local(Eigen3)

add_executable(eigenGeometry eigenGeometry.cpp)
target_link_libraries(eigenGeometry PRIVATE Eigen3::Eigen)

slam_add_envcheck()
