# Install script for directory: /home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres

# Set the install prefix
if(NOT DEFINED CMAKE_INSTALL_PREFIX)
  set(CMAKE_INSTALL_PREFIX "/home/cyfer/桌面/SLAM_Learning_for_myself/environment")
endif()
string(REGEX REPLACE "/$" "" CMAKE_INSTALL_PREFIX "${CMAKE_INSTALL_PREFIX}")

# Set the install configuration name.
if(NOT DEFINED CMAKE_INSTALL_CONFIG_NAME)
  if(BUILD_TYPE)
    string(REGEX REPLACE "^[^A-Za-z0-9_]+" ""
           CMAKE_INSTALL_CONFIG_NAME "${BUILD_TYPE}")
  else()
    set(CMAKE_INSTALL_CONFIG_NAME "Release")
  endif()
  message(STATUS "Install configuration: \"${CMAKE_INSTALL_CONFIG_NAME}\"")
endif()

# Set the component getting installed.
if(NOT CMAKE_INSTALL_COMPONENT)
  if(COMPONENT)
    message(STATUS "Install component: \"${COMPONENT}\"")
    set(CMAKE_INSTALL_COMPONENT "${COMPONENT}")
  else()
    set(CMAKE_INSTALL_COMPONENT)
  endif()
endif()

# Install shared libraries without execute permission?
if(NOT DEFINED CMAKE_INSTALL_SO_NO_EXE)
  set(CMAKE_INSTALL_SO_NO_EXE "1")
endif()

# Is this installation the result of a crosscompile?
if(NOT DEFINED CMAKE_CROSSCOMPILING)
  set(CMAKE_CROSSCOMPILING "FALSE")
endif()

# Set default install directory permissions.
if(NOT DEFINED CMAKE_OBJDUMP)
  set(CMAKE_OBJDUMP "/usr/bin/objdump")
endif()

if(CMAKE_INSTALL_COMPONENT STREQUAL "Unspecified" OR NOT CMAKE_INSTALL_COMPONENT)
  file(INSTALL DESTINATION "${CMAKE_INSTALL_PREFIX}/lib/cmake/Ceres" TYPE FILE FILES
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/cmake/FindSuiteSparse.cmake"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/cmake/FindMETIS.cmake"
    )
endif()

if(NOT CMAKE_INSTALL_LOCAL_ONLY)
  # Include the install script for the subdirectory.
  include("/home/cyfer/桌面/SLAM_Learning_for_myself/environment/build/ceres/internal/ceres/cmake_install.cmake")
endif()

if(CMAKE_INSTALL_COMPONENT STREQUAL "Unspecified" OR NOT CMAKE_INSTALL_COMPONENT)
  file(INSTALL DESTINATION "${CMAKE_INSTALL_PREFIX}/include/ceres" TYPE FILE FILES
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/autodiff_cost_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/autodiff_first_order_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/autodiff_manifold.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/c_api.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/ceres.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/conditioned_cost_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/constants.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/context.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/cost_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/cost_function_to_functor.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/covariance.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/crs_matrix.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/cubic_interpolation.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/dynamic_autodiff_cost_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/dynamic_cost_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/dynamic_cost_function_to_functor.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/dynamic_numeric_diff_cost_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/evaluation_callback.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/first_order_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/gradient_checker.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/gradient_problem.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/gradient_problem_solver.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/iteration_callback.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/jet.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/jet_fwd.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/line_manifold.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/loss_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/manifold.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/manifold_test_utils.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/normal_prior.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/numeric_diff_cost_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/numeric_diff_first_order_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/numeric_diff_options.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/ordered_groups.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/problem.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/product_manifold.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/rotation.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/sized_cost_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/solver.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/sphere_manifold.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/tiny_solver.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/tiny_solver_autodiff_function.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/tiny_solver_cost_function_adapter.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/types.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/version.h"
    )
endif()

if(CMAKE_INSTALL_COMPONENT STREQUAL "Unspecified" OR NOT CMAKE_INSTALL_COMPONENT)
  file(INSTALL DESTINATION "${CMAKE_INSTALL_PREFIX}/include/ceres/internal" TYPE FILE FILES
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/array_selector.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/autodiff.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/disable_warnings.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/eigen.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/euler_angles.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/fixed_array.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/householder_vector.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/integer_sequence_algorithm.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/jet_traits.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/line_parameterization.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/memory.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/numeric_diff.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/parameter_dims.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/port.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/reenable_warnings.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/sphere_manifold_functions.h"
    "/home/cyfer/桌面/SLAM_Learning_for_myself/third_party/Ceres/include/ceres/internal/variadic_evaluate.h"
    )
endif()

if(CMAKE_INSTALL_COMPONENT STREQUAL "Unspecified" OR NOT CMAKE_INSTALL_COMPONENT)
  file(INSTALL DESTINATION "${CMAKE_INSTALL_PREFIX}/include" TYPE DIRECTORY FILES "/home/cyfer/桌面/SLAM_Learning_for_myself/environment/build/ceres/include/")
endif()

if(CMAKE_INSTALL_COMPONENT STREQUAL "Unspecified" OR NOT CMAKE_INSTALL_COMPONENT)
  if(EXISTS "$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/lib/cmake/Ceres/CeresTargets.cmake")
    file(DIFFERENT _cmake_export_file_changed FILES
         "$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/lib/cmake/Ceres/CeresTargets.cmake"
         "/home/cyfer/桌面/SLAM_Learning_for_myself/environment/build/ceres/CMakeFiles/Export/9a3bb6344a10c987f9c537d2a0e39364/CeresTargets.cmake")
    if(_cmake_export_file_changed)
      file(GLOB _cmake_old_config_files "$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/lib/cmake/Ceres/CeresTargets-*.cmake")
      if(_cmake_old_config_files)
        string(REPLACE ";" ", " _cmake_old_config_files_text "${_cmake_old_config_files}")
        message(STATUS "Old export file \"$ENV{DESTDIR}${CMAKE_INSTALL_PREFIX}/lib/cmake/Ceres/CeresTargets.cmake\" will be replaced.  Removing files [${_cmake_old_config_files_text}].")
        unset(_cmake_old_config_files_text)
        file(REMOVE ${_cmake_old_config_files})
      endif()
      unset(_cmake_old_config_files)
    endif()
    unset(_cmake_export_file_changed)
  endif()
  file(INSTALL DESTINATION "${CMAKE_INSTALL_PREFIX}/lib/cmake/Ceres" TYPE FILE FILES "/home/cyfer/桌面/SLAM_Learning_for_myself/environment/build/ceres/CMakeFiles/Export/9a3bb6344a10c987f9c537d2a0e39364/CeresTargets.cmake")
  if(CMAKE_INSTALL_CONFIG_NAME MATCHES "^([Rr][Ee][Ll][Ee][Aa][Ss][Ee])$")
    file(INSTALL DESTINATION "${CMAKE_INSTALL_PREFIX}/lib/cmake/Ceres" TYPE FILE FILES "/home/cyfer/桌面/SLAM_Learning_for_myself/environment/build/ceres/CMakeFiles/Export/9a3bb6344a10c987f9c537d2a0e39364/CeresTargets-release.cmake")
  endif()
endif()

if(CMAKE_INSTALL_COMPONENT STREQUAL "Unspecified" OR NOT CMAKE_INSTALL_COMPONENT)
  file(INSTALL DESTINATION "${CMAKE_INSTALL_PREFIX}/lib/cmake/Ceres" TYPE FILE RENAME "CeresConfig.cmake" FILES "/home/cyfer/桌面/SLAM_Learning_for_myself/environment/build/ceres/CeresConfig-install.cmake")
endif()

if(CMAKE_INSTALL_COMPONENT STREQUAL "Unspecified" OR NOT CMAKE_INSTALL_COMPONENT)
  file(INSTALL DESTINATION "${CMAKE_INSTALL_PREFIX}/lib/cmake/Ceres" TYPE FILE FILES "/home/cyfer/桌面/SLAM_Learning_for_myself/environment/build/ceres/CeresConfigVersion.cmake")
endif()

if(CMAKE_INSTALL_COMPONENT)
  set(CMAKE_INSTALL_MANIFEST "install_manifest_${CMAKE_INSTALL_COMPONENT}.txt")
else()
  set(CMAKE_INSTALL_MANIFEST "install_manifest.txt")
endif()

string(REPLACE ";" "\n" CMAKE_INSTALL_MANIFEST_CONTENT
       "${CMAKE_INSTALL_MANIFEST_FILES}")
file(WRITE "/home/cyfer/桌面/SLAM_Learning_for_myself/environment/build/ceres/${CMAKE_INSTALL_MANIFEST}"
     "${CMAKE_INSTALL_MANIFEST_CONTENT}")
