# Equiangular gnomonic cubed sphere: the six panels of the unit sphere, each parametrised by logical coordinates
# (a, b) ∈ [0, 1]², and the maps between a panel point and its direction.

"""
    CubedSphereFrames{T}
    CubedSphereFrames(n, e1, e2)
    CubedSphereFrames(T = Float64)

The frames of the six panels of an equiangular gnomonic cubed sphere. Panel `p` is centred on the
direction `n[p]`, and its logical coordinates `(a, b) ∈ [0, 1]²` run along `e1[p]` and `e2[p]`. The
point `(a, b)` of panel `p` lies in the direction

    d ∝ n[p] + tan(α) e1[p] + tan(β) e2[p],   α = (2a − 1) π/4,  β = (2b − 1) π/4.

Each field is a 6-tuple of `SVector{3, T}`. The default frames are, in order, the panels +x, +y, −x,
−y, +z, −z:

| panel | n | e1 | e2 |
|---|---|---|---|
| 1 | +x | +y | +z |
| 2 | +y | −x | +z |
| 3 | −x | −y | +z |
| 4 | −y | +x | +z |
| 5 | +z | +x | +y |
| 6 | −z | +y | +x |

The frames are right-handed (`n = e1 × e2`). The type is `isbits`, so it can be passed to GPU kernels.

# Fields
- `n::NTuple{6, SVector{3, T}}`: panel centres.
- `e1::NTuple{6, SVector{3, T}}`: directions of the coordinate `a`.
- `e2::NTuple{6, SVector{3, T}}`: directions of the coordinate `b`.

# Examples
```jldoctest
julia> F = CubedSphereFrames(Float32);

julia> F.n[5]
3-element StaticArraysCore.SVector{3, Float32} with indices SOneTo(3):
 0.0
 0.0
 1.0
```
"""
struct CubedSphereFrames{T}
    n::NTuple{6, SVector{3, T}}
    e1::NTuple{6, SVector{3, T}}
    e2::NTuple{6, SVector{3, T}}
end

function CubedSphereFrames(::Type{T} = Float64) where {T}
    v(x, y, z) = SVector{3, T}(x, y, z)
    n = (v(1, 0, 0), v(0, 1, 0), v(-1, 0, 0), v(0, -1, 0), v(0, 0, 1), v(0, 0, -1))
    e1 = (v(0, 1, 0), v(-1, 0, 0), v(0, -1, 0), v(1, 0, 0), v(1, 0, 0), v(0, 1, 0))
    e2 = (v(0, 0, 1), v(0, 0, 1), v(0, 0, 1), v(0, 0, 1), v(0, 1, 0), v(1, 0, 0))
    return CubedSphereFrames{T}(n, e1, e2)
end

Base.convert(::Type{CubedSphereFrames{T}}, F::CubedSphereFrames{T}) where {T} = F
Base.convert(::Type{CubedSphereFrames{T}}, F::CubedSphereFrames) where {T} =
    CubedSphereFrames{T}(map(SVector{3, T}, F.n), map(SVector{3, T}, F.e1), map(SVector{3, T}, F.e2))

"""
    cubedsphere_direction(frames::CubedSphereFrames, p, a, b) -> SVector{3}

The unit direction of the point with logical coordinates `(a, b)` on panel `p`. The coordinates may
lie beyond `[0, 1]` (the panel's extension past its edges), as long as `|2a − 1|` and `|2b − 1|` stay
below 2. The result has the precision of `a` and `b`.

# Examples
```jldoctest
julia> F = CubedSphereFrames();

julia> cubedsphere_direction(F, 1, 0.5, 0.5)
3-element StaticArraysCore.SVector{3, Float64} with indices SOneTo(3):
 1.0
 0.0
 0.0
```
"""
@inline function cubedsphere_direction(F::CubedSphereFrames, p::Integer, a::T, b::T) where {T <: AbstractFloat}
    q = T(π) / 4
    t1 = tan((2 * a - 1) * q)
    t2 = tan((2 * b - 1) * q)
    d = F.n[p] + t1 * F.e1[p] + t2 * F.e2[p]
    return d / sqrt(dot(d, d))
end

@inline cubedsphere_direction(F::CubedSphereFrames, p::Integer, a::Real, b::Real) =
    cubedsphere_direction(F, p, promote(float(a), float(b))...)

"""
    cubedsphere_locate(frames::CubedSphereFrames, d) -> (p, a, b)

The panel `p` that contains the direction `d`, and the logical coordinates `(a, b) ∈ [0, 1]²` of `d`
on it. `p` is the panel with the largest `n[p] ⋅ d`, the first one on a tie, so every direction has
exactly one panel. `d` need not be normalised.

`cubedsphere_locate` inverts [`cubedsphere_direction`](@ref) on each panel.

# Examples
```jldoctest
julia> F = CubedSphereFrames();

julia> p, a, b = cubedsphere_locate(F, cubedsphere_direction(F, 2, 0.25, 0.75));

julia> p, round(a; digits = 12), round(b; digits = 12)
(2, 0.25, 0.75)

julia> first(cubedsphere_locate(F, cubedsphere_direction(F, 1, 1.1, 0.5)))  # past the edge of panel 1
2
```
"""
@inline function cubedsphere_locate(F::CubedSphereFrames, d::SVector{3, T}) where {T}
    p = 1
    c = dot(F.n[1], d)
    for k in 2:6
        ck = dot(F.n[k], d)
        if ck > c
            c = ck
            p = k
        end
    end
    q = T(π) / 2
    a = atan(dot(F.e1[p], d) / c) / q + T(1) / 2
    b = atan(dot(F.e2[p], d) / c) / q + T(1) / 2
    return p, clamp(a, zero(T), one(T)), clamp(b, zero(T), one(T))
end
