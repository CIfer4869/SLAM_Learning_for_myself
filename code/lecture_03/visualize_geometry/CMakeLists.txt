cmake_minimum_required(VERSION 3.16)

project(visualizeGeometry LANGUAGES CXX)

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
slam_find_local(Pangolin)

add_executable(visualizeGeometry visualizeGeometry.cpp)
target_include_directories(visualizeGeometry PRIVATE ${Pangolin_INCLUDE_DIRS})

# Pangolin 0.9.6 依赖 TIFF；显式关闭 --as-needed，避免链接器丢弃 tiff
target_link_libraries(visualizeGeometry PRIVATE
  Eigen3::Eigen
  -Wl,--no-as-needed
  tiff
  -Wl,--as-needed
  ${Pangolin_LIBRARIES}
)

slam_add_envcheck()
