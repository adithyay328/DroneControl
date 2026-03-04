cmake_minimum_required(VERSION 3.16)

project(DroneControl LANGUAGES CXX CUDA)

if(NOT CMAKE_BUILD_TYPE)
  message(FATAL_ERROR "CMAKE_BUILD_TYPE is not set. Please specify -DCMAKE_BUILD_TYPE=Debug or Release.")
endif()

find_package(CUDAToolkit REQUIRED)

# Adding CPM
file(
  DOWNLOAD
  https://github.com/cpm-cmake/CPM.cmake/releases/download/v0.40.8/CPM.cmake
  ${CMAKE_CURRENT_BINARY_DIR}/cmake/CPM.cmake
  EXPECTED_HASH SHA256=78ba32abdf798bc616bab7c73aac32a17bbd7b06ad9e26a6add69de8f3ae4791
)
include(${CMAKE_CURRENT_BINARY_DIR}/cmake/CPM.cmake)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

if(CMAKE_BUILD_TYPE STREQUAL "Debug")
  set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -O3 -ggdb -march=native -mtune=native -funroll-loops -ffast-math -DEIGEN_NO_DEBUG -DEIGEN_RUNTIME_NO_MALLOC")
elseif(CMAKE_BUILD_TYPE STREQUAL "Release")
  set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -O3 -march=native -mtune=native -funroll-loops -ffast-math -DEIGEN_NO_DEBUG -DEIGEN_RUNTIME_NO_MALLOC")
endif()

# Give all executables a .app suffix. Just for
# ease
set(CMAKE_EXECUTABLE_SUFFIX ".app")

Include(FetchContent)

# Add /vendor as a CMake search path for dependencies.

# # Torch first
# find_package(Torch REQUIRED)
# set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} ${TORCH_CXX_FLAGS}")

# OpenCV
find_package(OpenCV REQUIRED)

# Eigen too
find_package(Eigen3 REQUIRED)

# Add on Catch2
FetchContent_Declare(
  Catch2
  GIT_REPOSITORY https://github.com/catchorg/Catch2.git
  GIT_TAG        v3.8.1
)

FetchContent_MakeAvailable(Catch2)

# Adding our thread-pool library
CPMAddPackage(
    NAME BS_thread_pool
    GITHUB_REPOSITORY bshoshany/thread-pool
    VERSION 5.0.0
    EXCLUDE_FROM_ALL
    SYSTEM
)

# Getting json
FetchContent_Declare(json URL https://github.com/nlohmann/json/releases/download/v3.12.0/json.tar.xz)
FetchContent_MakeAvailable(json)

add_library(BS_thread_pool INTERFACE)
target_include_directories(BS_thread_pool INTERFACE ${BS_thread_pool_SOURCE_DIR}/include)

# No longer using abseil - replaced with STL containers for C++20 compatibility

# Download nanoflann, later we'll add
# it as a needed include
set(NANOFLANN_HEADER_PATH "${CMAKE_CURRENT_BINARY_DIR}/nanoflann/nanoflann.hpp")
if(NOT EXISTS "${NANOFLANN_HEADER_PATH}")
  file(
    DOWNLOAD
    https://raw.githubusercontent.com/jlblancoc/nanoflann/refs/tags/v1.7.1/include/nanoflann.hpp
    ${NANOFLANN_HEADER_PATH}
  )
endif()

# The actual linking of test to catch2
# is handled in the /tests/CMakeLists.txt
# file, so we don't need to do it here.

# Create an interface target for all dependencies
add_library(ExternalLibs INTERFACE)
target_link_libraries(ExternalLibs INTERFACE
    # ${TORCH_LIBRARIES}
    Eigen3::Eigen
    # ${LAPACKE_LIB}
    # ${LAPACK_LIBRARIES}
    ${BLAS_LIBRARIES}
    openblas
    ${OpenCV_LIBS}
    BS_thread_pool
    CUDA::cudart
)
target_include_directories(ExternalLibs INTERFACE
    ${OpenCV_INCLUDE_DIRS}
    ${Boost_INCLUDE_DIRS}
)

# Add on the subdirectory src. Contains our lib,
# and defines all needed targets
add_subdirectory(src)

# Finally, our client code, which contains
# components that aren't part of the actual library
add_subdirectory(client)
