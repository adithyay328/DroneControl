# First and foremost, do any src rewrites
# you need

#Automatically add all.cpp and .cu files in the
#adifg directory, those build up the library
#component that can be included
file(GLOB_RECURSE SRC_FILES *.cpp *.cu)

# This no longer has a library, just
# make it an executable
add_executable(autodrone ${SRC_FILES})

# Add all stuff from /include to the include dirs,
# that's where our library is
target_include_directories(autodrone PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/../include)

# Link to the external libraries we need
target_link_libraries(autodrone PUBLIC ExternalLibs)

# Defining some standard PCH stuff that
# we use all the damn time. Slows down builds
# like crazy, no longer.
target_precompile_headers(autodrone PUBLIC
  # Data structures
  <vector>
  <array>

  <unordered_map>
  <unordered_set>
  <set>
  <map>

  <tuple>

  <list>
  
  <stack>
  <queue>
  <deque>
  

  # The rest of stdlib that we'd realisticaly
  # need
  <memory>
  <string>
  <iostream>
  <algorithm>
  <utility>
  <optional>
  <algorithm>
  <stdexcept>
  <random>
  <cmath>
  <filesystem>
  <limits>
  <atomic>
  <thread>
  <bit>
  <future>
  <chrono>
  <cstdint>
  <cstdlib>

  # Any third party libs you want
  <Eigen/Eigen>
  <opencv2/opencv.hpp>
  # <torch/torch.h>
)
