One thing that’s immediately a good idea, is to break this down into sub-pieces that are doable, and go from there. At its core, I think that we need:

A CUDA based MPPI solver, basically solves for best trajectory given some configuration details

A sampler that can find nodes in space to go to while avoiding obstacles. Lowk might be a good idea to just throw this one off to a library, not very interesting to learn. For now, assume square obstacles, but can generalize with an octomap that avoids space that is obstructed

Once you have a proposed route to the goal, run MPPI on pairs of nods, i.e. using 2 different points to solve. The objective is based on a) control limits b) attitude limits c) getting to the midpoint and d) getting to the endpoint and stopping. The intuition is basically that we’re using MPPI to solve a short-horizon problem with 2 nodes, and then we are stopping it at the next node. At each node, we only use the first half of the sequence

Online, we use MPPI again, starting at the hot-started trajectory from RRT ( each edge has a control sequence ). Then, we use an online MPPI that is also 2 nodes head, and use that for online control

At the end, we have a control vector to get the drone to the target.



To start, let’s do this simply on a double integrator with a box object model. Later, we can do this with the full drone!
