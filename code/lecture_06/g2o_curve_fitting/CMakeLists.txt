cmake_minimum_required(VERSION 3.16)

project(g2oCurveFitting LANGUAGES CXX)

if(NOT DEFINED ENV{SLAM_ENV_ROOT})
  message(FATAL_ERROR "未激活 environment/：先执行 source environment/setup.bash")
endif()
get_filename_component(SLAM_REPO_ROOT "$ENV{SLAM_ENV_ROOT}" DIRECTORY)
include("${SLAM_REPO_ROOT}/code/cmake/SlamLocal.cmake")

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type" FORCE)
endif()

# 书中原版用 FindG2O.cmake 和 G2O_CORE_LIBRARY / G2O_STUFF_LIBRARY；
# 这里 g2o 20230806 由 environment/ 提供，改用导出的 imported target。
find_package(OpenCV REQUIRED)
message(STATUS "OpenCV_DIR=${OpenCV_DIR}")
slam_find_local(g2o)

add_executable(g2oCurveFitting g2oCurveFitting.cpp)
target_link_libraries(g2oCurveFitting
  g2o::core
  g2o::stuff
  g2o::solver_dense
  ${OpenCV_LIBS}
)
target_include_directories(g2oCurveFitting PRIVATE ${OpenCV_INCLUDE_DIRS})

slam_add_envcheck()
