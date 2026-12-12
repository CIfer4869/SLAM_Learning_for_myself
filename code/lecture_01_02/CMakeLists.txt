cmake_minimum_required(VERSION 3.16)

project(helloSLAM LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Debug CACHE STRING "Build type" FORCE)
endif()

# 可执行目标 1：直接编译 main.cpp
add_executable(helloslam main.cpp)

# 静态库目标：生成 libhello.a
add_library(hello STATIC libhello.cpp)

# 可执行目标 2：编译 useHello.cpp 并链接静态库
add_executable(useHello useHello.cpp)
target_link_libraries(useHello PRIVATE hello)
