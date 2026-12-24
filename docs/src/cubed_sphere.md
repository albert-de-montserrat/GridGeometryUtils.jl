```@meta
CurrentModule = GridGeometryUtils
```

# Cubed sphere

An equiangular gnomonic cubed sphere splits the unit sphere into six panels. Each panel is
parametrised by logical coordinates `(a, b) ∈ [0, 1]²`, uniform in angle. [`CubedSphereFrames`](@ref)
holds the panel frames. [`cubedsphere_direction`](@ref) maps a panel point to its direction, and
[`cubedsphere_locate`](@ref) finds the panel that contains a direction and the coordinates on it.

The functions are `@inline`, allocation-free and generic in the element type, so they can be called
from GPU kernels with `Float32` frames.

```@docs
CubedSphereFrames
cubedsphere_direction
cubedsphere_locate
```
