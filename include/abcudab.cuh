#pragma once

#include <cuda_runtime.h>
#include <cstdio>
#include <cstdlib>

// Basically the opening and closing
// bits of CUDA boilerplate

// Some way to run a CUDA bit,
// and get errors I guess
#define CUDA_CHECK(call)                                                        \
  do {                                                                          \
    cudaError_t err = (call);                                                   \
    if (err != cudaSuccess) {                                                   \
      std::fprintf(stderr, "CUDA error %s:%d: %s\n", __FILE__, __LINE__,        \
                   cudaGetErrorString(err));                                    \
      std::exit(EXIT_FAILURE);                                                  \
    }                                                                           \
  } while (0)

// CUDA mallocs via ChatGPT ref's look positively
// barbaric, just gonna write one for the most common
// types and call it a day
template <typename T>
T* gpuAlloc( size_t bytes ) {
  T* ptr;
  CUDA_CHECK( cudaMalloc( &ptr, bytes ) );
  return ptr;
}

// Now, a mv instruction, one for CPU
// to GPU, one for GPU to CPU
template<typename T>
void cpuToGpu( T* hostBase, size_t bytes, T* deviceBase ) {
  CUDA_CHECK(
    cudaMemcpy(
      deviceBase, hostBase, bytes, cudaMemcpyHostToDevice
    )
  );
}

template<typename T>
void gpuToCpu( T* hostBase, size_t bytes, T* deviceBase ) {
  CUDA_CHECK(
    cudaMemcpy(
      hostBase, deviceBase, bytes, cudaMemcpyDeviceToHost
    )
  );
}

template<typename T>
void gpuFree( T* ptr ) {
  CUDA_CHECK(
    cudaFree(ptr)
  );
}

// Actually let's make this even better. Make a "Block"
// object that can either directly own a type, auto-storing
// it on either GPU or CPU, and then a DBlock that is just a piece of memory

// Assumes size is known for T.
template<typename T>
struct Block {
  T* hostPtr;
  T* devicePtr;

  Block(T* ptr, bool onGPU = false) {
    if(onGPU) {
      devicePtr = ptr;
      hostPtr = nullptr;
    } else {
      hostPtr = ptr;
      devicePtr = nullptr;
    }
  }

  ~Block() {
    if(devicePtr) gpuFree( devicePtr );
    if(hostPtr) free( hostPtr );
  }

  // Returns a pointer to the GPU version of the data, copying if necessary
  T* gpu() {
    if(hostPtr == nullptr) {
      throw std::runtime_error("No host pointer available for GPU access");
    }

    if(devicePtr == nullptr) {
       devicePtr = gpuAlloc<T>( sizeof(T) );
    }

    cpuToGpu<T>( hostPtr, sizeof(T), devicePtr );
    return devicePtr;
  }

  T* cpu() {
    if(devicePtr == nullptr) {
      throw std::runtime_error("No device pointer available for CPU access");
    }

    if (hostPtr == nullptr) {
      hostPtr = (T*)malloc( sizeof(T) );
    }

    gpuToCpu<T>( hostPtr, sizeof(T), devicePtr );
    return hostPtr;
  }
};

struct DBlock {
  void* hostPtr;
  void* devicePtr;
  size_t bytes;

  DBlock(size_t bytes) : bytes(bytes) {
    hostPtr = malloc( bytes );
  }

  ~DBlock() {
    if(hostPtr) free( hostPtr );
    if(devicePtr) gpuFree( devicePtr );
  }

  void* gpu() {
    if (!devicePtr) {
      devicePtr = gpuAlloc<char>( bytes );
    }

    cpuToGpu<char>( (char*)hostPtr, bytes, (char*)devicePtr );
    return devicePtr;
  }

  void* cpu() {
    if (!devicePtr) {
      throw std::runtime_error("No device pointer available for CPU access");
    }

    if (!hostPtr) {
      hostPtr = malloc( bytes );
    }

    gpuToCpu<char>( (char*)hostPtr, bytes, (char*)devicePtr );
    return hostPtr;
  }
};