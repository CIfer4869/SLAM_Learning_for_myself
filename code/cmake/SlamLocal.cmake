# 强制第三方库从 environment/ 查找，避免静默命中 /usr。
#
# 用法（各 CMakeLists.txt 中）：
#   if(NOT DEFINED ENV{SLAM_ENV_ROOT})
#     message(FATAL_ERROR "未激活 environment/：先执行 source environment/setup.bash")
#   endif()
#   get_filename_component(SLAM_REPO_ROOT "$ENV{SLAM_ENV_ROOT}" DIRECTORY)
#   include("${SLAM_REPO_ROOT}/code/cmake/SlamLocal.cmake")

if(NOT DEFINED ENV{SLAM_ENV_ROOT})
  message(FATAL_ERROR "未激活 environment/：先执行 source environment/setup.bash")
endif()

# 只允许在 environment/ 下查找这个包，并打印实际命中的 CMake 目录
macro(slam_find_local pkg)
  find_package(${pkg} REQUIRED PATHS "$ENV{SLAM_ENV_ROOT}" NO_DEFAULT_PATH)
  if(DEFINED ${pkg}_DIR)
    message(STATUS "${pkg}_DIR=${${pkg}_DIR}")
  endif()
endmacro()

# 安装到 environment/bin 的可执行文件用相对 RPATH 找到 ../lib
set(CMAKE_INSTALL_RPATH "$ORIGIN/../lib")

# 在完成 find_package 之后调用，生成环境诊断目标
#   cmake --build build --target envcheck
macro(slam_add_envcheck)
  set(_envcheck_cmds
    COMMAND ${CMAKE_COMMAND} -E echo "SLAM_ENV_ROOT=$ENV{SLAM_ENV_ROOT}"
    COMMAND ${CMAKE_COMMAND} -E echo "CMAKE_PREFIX_PATH=$ENV{CMAKE_PREFIX_PATH}")
  foreach(_var Eigen3_DIR Pangolin_DIR Sophus_DIR Ceres_DIR g2o_DIR OpenCV_DIR)
    if(DEFINED ${_var} AND NOT "${${_var}}" STREQUAL "")
      list(APPEND _envcheck_cmds COMMAND ${CMAKE_COMMAND} -E echo "${_var}=${${_var}}")
    endif()
  endforeach()
  add_custom_target(envcheck ${_envcheck_cmds} VERBATIM)
endmacro()
