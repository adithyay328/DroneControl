#pragma once

#include "abcudab.cuh"

// OK to start out, infrastructure to define rollouts

constexpr float GRAVITY = 9.81f;
constexpr float DT = 0.01f; // 10ms time step
constexpr float MASS = 1.0f; // 1kg mass
constexpr float MAX_THRUST = 20.0f; // Max thrust in Newtons

// (0,0) is top-left, gravity is +9.81 in y direction
struct State {
  // For a double integrator, we have position and velocity
  float x, y, vx, vy;
};

// Controls are just accelerations in x and y
// One unit of control is 1N of force.
struct Control {
  float ux, uy;
};

// Now, we can define a rollout as a bunch of
// start states, and a bunch of controls. Note,
// to give CUDA the best shot of coalescing memory,
// each timestep will be placed in a row, so that
// the first row is the state at time 0, the second row is the state at time 1, etc.

// Horizon is defined in number of timesteps, so a horizon of 100 means we have 100 states and 100 controls
template<int NRollouts, int Horizon>
struct Rollout {
  std::array<State, NRollouts> startStates;

  // controls[t][i] is the control for rollout i at time t. Goal is for all
  // all of the controls for one timestep to be adjacent in memory, so that we can coalesce memory accesses in the kernel
  std::array<std::array<Control, NRollouts>, Horizon> controls; 

  // The final result gets put inside of states. Each control
  // creates one state, so same size
  std::array<std::array<State, NRollouts>, Horizon> states;
};

// Now, a kernel to actually do the rollout. Each thread handles
// one rollout, and we create a launch grid to handle all
// of them.
constexpr int ROLLOUT_BLOCK_SIZE = 256;

// The core kernel
template<int NRollouts, int Horizon>
__global__ void doubleIntegratorRolloutKernel( float* rolloutBase, float* controlBase, float* resultBase ) {
  // First, get thread index and early exit
  // if out of bounds
  int currentRollout = threadIdx.x + blockIdx.x * blockDim.x;
  if( currentRollout >= NRollouts ) {
    return;
  }

  // Ok now we get started. Keep a copy
  // of our state in here
  State* startingState = reinterpret_cast<State*>(rolloutBase) + currentRollout;
  State currentState = *startingState;

  for(int i = 0; i < Horizon; i++) {
    // First grab the control
    Control* ctrlPointer = reinterpret_cast<Control*>(controlBase) + (i * NRollouts + currentRollout);
    Control currentControl = *ctrlPointer;

    // Now, the next state as well
    State* resultPointer = reinterpret_cast<State*>(resultBase) + (i * NRollouts + currentRollout);

    // To a straight-forward Euler step
    float xDotDot = currentControl.ux / MASS;
    float yDotDot = (GRAVITY + currentControl.uy) / MASS;

    float deltaVX = xDotDot * DT;
    float deltaVY = yDotDot * DT;

    // Double integral
    float deltaX = currentState.vx * DT + 0.5f * xDotDot * DT * DT;
    float deltaY = currentState.vy * DT + 0.5f * yDotDot * DT * DT;

    resultPointer->x = currentState.x + deltaX;
    resultPointer->y = currentState.y + deltaY;
    resultPointer->vx = currentState.vx + deltaVX;
    resultPointer->vy = currentState.vy + deltaVY;

    // Also update the current state
    currentState.x += deltaX;
    currentState.y += deltaY;
    currentState.vx += deltaVX;
    currentState.vy += deltaVY;
  }
}

// Now, given a Block containing controls, we can run!
template<int NRollouts, int Horizon>
void runRollout( Block<Rollout<NRollouts, Horizon>>& rolloutBlock ) {
  // First, we need to launch the kernel. We know the number of rollouts, so we can calculate the grid size
  int numBlocks = (NRollouts + ROLLOUT_BLOCK_SIZE - 1) / ROLLOUT_BLOCK_SIZE;

  // Get it into GPU
  Rollout<NRollouts, Horizon>* deviceRolloutBase = rolloutBlock.gpu();

  using RolloutType = Rollout<NRollouts, Horizon>;
  size_t startStatesOffset = 0;
  size_t controlsOffset = offsetof(RolloutType, controls);
  size_t statesOffset = offsetof(RolloutType, states);

  // Now, launch the kernel. We can just pass in the base pointers of the states and controls, since we know how they're laid out in memory
  doubleIntegratorRolloutKernel<NRollouts, Horizon><<<numBlocks, ROLLOUT_BLOCK_SIZE>>>(
    reinterpret_cast<float*>(reinterpret_cast<char*>(deviceRolloutBase) + startStatesOffset),
    reinterpret_cast<float*>(reinterpret_cast<char*>(deviceRolloutBase) + controlsOffset),
    reinterpret_cast<float*>(reinterpret_cast<char*>(deviceRolloutBase) + statesOffset)
  );

  // Now, copy back to CPU
  rolloutBlock.cpu();
}

// Simple test: apply -9.81N in y (cancels gravity), 0 in x, starting from all zeros.
// Every state in rollout 0 should remain at (0,0,0,0).
inline void testDoubleIntegratorHover() {
  constexpr int N = 1;
  constexpr int H = 100;

  auto* rollout = new Rollout<N, H>();

  // Zero out start state
  rollout->startStates[0] = {0.0f, 0.0f, 0.0f, 0.0f};

  // Set all controls to (0, -9.81) to cancel gravity
  for (int t = 0; t < H; t++) {
    rollout->controls[t][0] = {0.0f, -GRAVITY};
  }

  Block<Rollout<N, H>> block(rollout);
  runRollout<N, H>(block);

  // Check that all states for rollout 0 are ~0
  constexpr float EPS = 1e-4f;
  for (int t = 0; t < H; t++) {
    const State& s = rollout->states[t][0];
    if (std::abs(s.x) > EPS || std::abs(s.y) > EPS ||
        std::abs(s.vx) > EPS || std::abs(s.vy) > EPS) {
      std::fprintf(stderr, "FAIL at t=%d: x=%.6f y=%.6f vx=%.6f vy=%.6f\n",
                   t, s.x, s.y, s.vx, s.vy);
      std::exit(EXIT_FAILURE);
    }
  }

  std::printf("testDoubleIntegratorHover PASSED\n");
}
