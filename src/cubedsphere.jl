# Equiangular gnomonic cubed sphere: the six panels of the unit sphere, each parametrized by
# logical coordinates (a, b) ∈ [0, 1]², and the maps between a panel point and its direction.

"""
    CubedSphereFrames{T} <: AbstractGeometryObject{T}
    CubedSphereFrames{T}()
    CubedSphereFrames()
    CubedSphereFrames(n, e1, e2)

The frames of the six panels of an equiangular gnomonic cubed sphere. Panel `p ∈ 1:6` is
centered on the direction `n[p]`, and its logical coordinates `(a, b) ∈ [0, 1]²` run along
`e1[p]` and `e2[p]`. The point `(a, b)` of panel `p` lies in the direction

    d ∝ n[p] + tan(α) e1[p] + tan(β) e2[p],   α = (2a − 1) π/4,  β = (2b − 1) π/4.

`CubedSphereFrames{T}()` gives the canonical frames, and `CubedSphereFrames()` gives them in
`Float64`. They are right-handed (`n = e1 × e2`), and their panels are, in order:

| panel | n | e1 | e2 |
|---|---|---|---|
| 1 | +x | +y | +z |
| 2 | +y | −x | +z |
| 3 | −x | −y | +z |
| 4 | −y | +x | +z |
| 5 | +z | +x | +y |
| 6 | −z | +y | +x |

`CubedSphereFrames(n, e1, e2)` takes custom frames, such as a rotated copy of the canonical
ones, and promotes their element types. The frames must be cube-aligned:

- `(n[p], e1[p], e2[p])` is orthonormal for every panel `p`;
- the six directions `n` are distinct;
- `−n[p]`, `±e1[p]` and `±e2[p]` are themselves panel centers `n[q]`, for every panel `p`.

The constructor throws an `ArgumentError` otherwise. The check allows an error of about
`1000 * eps(T)`. Either handedness is accepted.

`CubedSphereFrames{T}(frames)` and `convert(CubedSphereFrames{T}, frames)` change the element
type of existing frames. They do not repeat the check, so `Float32` frames widen to `Float64`
with their `Float32` round-off.

The type is `isbits` whenever `T` is, so it can be passed to GPU kernels.

# Fields
- `n::NTuple{6, SVector{3, T}}`: directions of the panel centers.
- `e1::NTuple{6, SVector{3, T}}`: directions of the coordinate `a`.
- `e2::NTuple{6, SVector{3, T}}`: directions of the coordinate `b`.

# Examples
```jldoctest
julia> frames = CubedSphereFrames{Float32}();

julia> frames.n[5]
3-element StaticArraysCore.SVector{3, Float32} with indices SOneTo(3):
 0.0
 0.0
 1.0

julia> CubedSphereFrames(2 .* frames.n, frames.e1, frames.e2)
ERROR: ArgumentError: cubed-sphere frames must be cube-aligned
[...]
```

See also [`cubedsphere_direction`](@ref), [`cubedsphere_locate`](@ref).
"""
struct CubedSphereFrames{T} <: AbstractGeometryObject{T}
    n::NTuple{6, SVector{3, T}}
    e1::NTuple{6, SVector{3, T}}
    e2::NTuple{6, SVector{3, T}}

    function CubedSphereFrames{T}(n, e1, e2) where {T}
        frames = new{T}(n, e1, e2)
        # `cubedsphere_locate` relies on this: it bounds the tangents of `α` and `β` by 1 on
        # the panel with the largest `n[p] ⋅ d`.
        _iscubealigned(frames) || throw(
            ArgumentError("cubed-sphere frames must be cube-aligned")
        )
        return frames
    end

    # `frames` satisfies the invariant at its own precision, which a wider `T` would reject.
    CubedSphereFrames{T}(frames::CubedSphereFrames) where {T} = new{T}(frames.n, frames.e1, frames.e2)
end

function CubedSphereFrames(n, e1, e2)
    T = promote_type(map(eltype, (n..., e1..., e2...))...)
    return CubedSphereFrames{T}(n, e1, e2)
end

function CubedSphereFrames{T}() where {T}
    x, y, z = SVector(1, 0, 0), SVector(0, 1, 0), SVector(0, 0, 1)
    n = (x, y, -x, -y, z, -z)
    e1 = (y, -x, -y, x, x, y)
    e2 = (z, z, z, z, y, x)
    return CubedSphereFrames{T}(n, e1, e2)
end

CubedSphereFrames() = CubedSphereFrames{Float64}()

Adapt.@adapt_structure CubedSphereFrames

Base.convert(::Type{CubedSphereFrames{T}}, F::CubedSphereFrames) where {T} = CubedSphereFrames{T}(F)
Base.convert(::Type{CubedSphereFrames{T}}, F::CubedSphereFrames{T}) where {T} = F

# The tolerance is absolute in each component, since the vectors compared have unit length: a
# component far below 1 carries round-off at the scale of the vector, not at its own.
@inline _samedirection(u, v) = all(isquasizero, u - v)

@inline function _isorthonormal(u, v, w)
    unit = isequal_r(dot(u, u), 1) && isequal_r(dot(v, v), 1) && isequal_r(dot(w, w), 1)
    return unit && isquasizero(dot(u, v)) && isquasizero(dot(u, w)) && isquasizero(dot(v, w))
end

function _iscubealigned(F::CubedSphereFrames)
    (; n, e1, e2) = F
    iscenter(u) = any(v -> _samedirection(u, v), n)
    for p in 1:6
        _isorthonormal(n[p], e1[p], e2[p]) || return false
        for q in 1:(p - 1)
            _samedirection(n[p], n[q]) && return false
        end
        # The opposite of every center is a center, so `-e1` and `-e2` need no check.
        iscenter(-n[p]) && iscenter(e1[p]) && iscenter(e2[p]) || return false
    end
    return true
end

"""
    cubedsphere_direction(p, a, b, frames::CubedSphereFrames) -> SVector{3}

The unit direction of the point with logical coordinates `(a, b)` on panel `p ∈ 1:6`.

The coordinates may lie beyond `[0, 1]`, on the extension of the panel past its edges, as
long as `−1/2 < a, b < 3/2`. Throws an `ArgumentError` outside that range, where the panel's
plane has no such point, and a `BoundsError` for any other `p`.

The element type is `float(promote_type(T, typeof(a), typeof(b)))` for frames of element type
`T`, so `Float32` frames with `Float32` or integer coordinates give a `Float32` direction.

# Examples
```jldoctest
julia> frames = CubedSphereFrames();

julia> cubedsphere_direction(1, 0.5, 0.5, frames)
3-element StaticArraysCore.SVector{3, Float64} with indices SOneTo(3):
 1.0
 0.0
 0.0

julia> round.(cubedsphere_direction(1, 0.75, 0.5, frames); digits = 6)   # 22.5° from the center
3-element StaticArraysCore.SVector{3, Float64} with indices SOneTo(3):
 0.92388
 0.382683
 0.0

julia> eltype(cubedsphere_direction(1, 0.75f0, 0, CubedSphereFrames{Float32}()))
Float32
```

See also [`cubedsphere_locate`](@ref).
"""
@inline function cubedsphere_direction(p::Integer, a::Real, b::Real, frames::CubedSphereFrames{F}) where {F}
    T = float(promote_type(F, typeof(a), typeof(b)))
    u, v = 2 * T(a) - 1, 2 * T(b) - 1
    # Written so that `NaN` fails too.
    (abs(u) < 2 && abs(v) < 2) || throw(
        ArgumentError("cubed-sphere coordinates must lie strictly between -1/2 and 3/2")
    )
    q = T(π) / 4
    d = frames.n[p] + tan(u * q) * frames.e1[p] + tan(v * q) * frames.e2[p]
    return d / norm(d)
end

"""
    cubedsphere_locate(d, frames::CubedSphereFrames) -> (p, a, b)

The panel `p` that contains the direction `d`, and the logical coordinates `(a, b) ∈ [0, 1]²`
of `d` on it. `d` may be a [`Point`](@ref) or an `SVector`, and need not be normalized.

`p` is the panel with the largest `n[p] ⋅ d`. A direction on an edge or a corner belongs to
the lowest-numbered panel that contains it. This comparison is exact, not tolerant, so a
direction within round-off of an edge may be assigned to either side. `a` and `b` may be
exactly 0 or 1.

Up to round-off, `cubedsphere_locate` inverts [`cubedsphere_direction`](@ref) for points in
the interior of a panel, and `cubedsphere_direction(cubedsphere_locate(d, frames)..., frames)`
is `d` normalized for every direction `d`.

Throws an `ArgumentError` if `d` is zero or not finite.

The coordinates have type `float(promote_type(T, eltype(d)))` for frames of element type `T`,
so `Float32` frames with a `Float32` or integer direction give `Float32` coordinates.

# Examples
```jldoctest
julia> using StaticArrays

julia> frames = CubedSphereFrames();

julia> cubedsphere_locate(SVector(0, 3, 0), frames)   # not normalized
(2, 0.5, 0.5)

julia> p, a, b = cubedsphere_locate(cubedsphere_direction(2, 0.25, 0.75, frames), frames);

julia> p, round(a; digits = 12), round(b; digits = 12)
(2, 0.25, 0.75)

julia> first(cubedsphere_locate(cubedsphere_direction(1, 1.1, 0.5, frames), frames))   # past the edge of panel 1
2

julia> cubedsphere_locate(Point(0.0f0, 0.0f0, -2.0f0), CubedSphereFrames{Float32}())
(6, 0.5f0, 0.5f0)
```

See also [`cubedsphere_direction`](@ref).
"""
@inline function cubedsphere_locate(d::QueryPoint{3}, frames::CubedSphereFrames{F}) where {F}
    T = float(promote_type(F, eltype(coords(d))))
    v = SVector{3, T}(coords(d))
    p = 1
    c = dot(frames.n[1], v)
    for k in 2:6
        ck = dot(frames.n[k], v)
        if ck > c
            c = ck
            p = k
        end
    end
    # Every `n[k] ⋅ d` is non-finite when a component of `d` is, whichever panel is selected.
    (c > 0 && isfinite(c)) || throw(
        ArgumentError("a cubed-sphere direction must be nonzero and finite")
    )
    q = T(π) / 2
    a = atan(dot(frames.e1[p], v) / c) / q + one(T) / 2
    b = atan(dot(frames.e2[p], v) / c) / q + one(T) / 2
    # The clamp only absorbs round-off: for cube-aligned frames `a` and `b` lie in [0, 1].
    return p, clamp(a, zero(T), one(T)), clamp(b, zero(T), one(T))
end
