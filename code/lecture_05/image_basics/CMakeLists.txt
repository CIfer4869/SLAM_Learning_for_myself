cmake_minimum_required(VERSION 3.10)

project(imageBasics LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# 从章级目录构建时父目录已经找过 OpenCV；单独在本目录构建时必须自己找，
# 否则会报 fatal error: opencv2/core/core.hpp: 没有那个文件或目录
find_package(OpenCV REQUIRED)
include_directories(${OpenCV_INCLUDE_DIRS})

add_executable(imageBasics imageBasics.cpp)
# 链接 OpenCV 库
target_link_libraries(imageBasics ${OpenCV_LIBS})

add_executable(undistortImage undistortImage.cpp)
# 链接 OpenCV 库
target_link_libraries(undistortImage ${OpenCV_LIBS})
