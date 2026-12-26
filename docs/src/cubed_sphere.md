```@meta
CurrentModule = GridGeometryUtils
```

# Cubed sphere

A cubed sphere splits the unit sphere into six panels, one for each face of a cube around it.
The one described here is *equiangular* and *gnomonic*:

- **Gnomonic** means that the sphere is projected from its center onto the faces of the cube,
  so a direction belongs to the face that its ray crosses.
- **Equiangular** means that the logical coordinates `(a, b) ∈ [0, 1]²` of a panel are uniform
  in the angles `α = (2a − 1) π/4` and `β = (2b − 1) π/4`, measured from the panel's center
  along its two tangents.

The **frame** of a panel is the direction `n` of its center together with its two tangent
directions `e1` and `e2`, along which `a` and `b` increase. [`CubedSphereFrames`](@ref) holds
the six frames.

## From a panel point to a direction

[`cubedsphere_direction`](@ref) gives the unit direction of a point on a panel. Panel 1 is
centered on +x and its coordinate `a` runs along +y, so `a = 1`, 45° from the center, lies
halfway between the two axes:

```jldoctest
julia> using GridGeometryUtils

julia> frames = CubedSphereFrames();

julia> round.(cubedsphere_direction(1, 1.0, 0.5, frames); digits = 6)
3-element StaticArraysCore.SVector{3, Float64} with indices SOneTo(3):
 0.707107
 0.707107
 0.0
```

The coordinates may run past `[0, 1]`, down to `−1/2` and up to `3/2`, both excluded. Such a
point lies on the extension of the panel, which is useful for the halo cells of a grid.

## From a direction to a panel point

[`cubedsphere_locate`](@ref) finds the panel that contains a direction and the coordinates on
it. The direction need not be normalized:

```jldoctest
julia> using GridGeometryUtils

julia> frames = CubedSphereFrames();

julia> cubedsphere_locate(Point(0, 0, 10), frames)
(5, 0.5, 0.5)
```

Combined, the two maps take a point on the extension of one panel to the panel that contains
it. Here a point past the edge of panel 1 lands just inside panel 2:

```jldoctest
julia> using GridGeometryUtils

julia> frames = CubedSphereFrames();

julia> p, a, b = cubedsphere_locate(cubedsphere_direction(1, 1.1, 0.5, frames), frames);

julia> p, round(a; digits = 6), round(b; digits = 6)
(2, 0.1, 0.5)
```

An edge or a corner is shared between panels, and belongs to the lowest-numbered of them.

## Use on a GPU

Both functions are `@inline`, allocation-free and generic in the element type, so they can be
called from GPU kernels. With `CubedSphereFrames{Float32}()` and `Float32` or integer arguments
they stay in `Float32` throughout.

## Reference

```@docs
CubedSphereFrames
cubedsphere_direction
cubedsphere_locate
```
