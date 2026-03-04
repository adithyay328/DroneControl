#include <iostream>
#include <array>

#include "abcudab.cuh"
#include "doubleIntegrator.cuh"

using namespace std;

// Defining our base kernel
__global__ void myKernel(float* x, int N) {
  for(int i = 0; i < N; i++) {    
    x[i] += 1;
  }
}

int main() {
  // Run the double integrator hover test
  testDoubleIntegratorHover();

  std::array<float, 4> myArray;
  for(int i = 0; i < 4; i++) {
    myArray[i] = (float)i / 4;
  }

  // Now, wrap in a block and push to GPU
  Block<std::array<float, 4>> asBlock(&myArray, false);

  auto onGPU = asBlock.gpu();

  // Now, pass that into the kernel
  myKernel<<<1, 1>>>(onGPU->data(), 4);

  // Now, get it back to me
  asBlock.cpu();

  // Now, go print it out
  for(int i = 0; i < 4; i++) {
    cout << myArray[i] << endl;
  }
}
