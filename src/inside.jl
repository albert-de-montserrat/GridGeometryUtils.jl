"""
    inside(p, object) -> Bool

Test whether the point `p` lies inside `object`, boundary included. `p` may be a
[`Point`](@ref) or an `SVector` of matching dimension.

Comparisons are made with a relative tolerance of about `1000 * eps`, so points within
round-off of the boundary count as inside.

A [`Line`](@ref) and a [`Segment`](@ref) enclose nothing, so for them the test is whether
`p` lies *on* the object.

# Examples
```jldoctest
julia> inside(Point(0.5, 0.5), Circle((0.0, 0.0), 1.0))
true

julia> inside(Point(1.0, 1.0), Circle((0.0, 0.0), 1.0))
false

julia> inside(Point(0.5, 0.5), Segment(Point(0.0, 0.0), Point(1.0, 1.0)))
true
```
"""
function inside end

@inline inside(p, object::AbstractGeometryObject) = throw(
    ArgumentError("`inside` is not defined for a $(typeof(p)) in a $(typeof(object))")
)

# A point lies within a convex polygon iff it stays on the same side of every edge, with the
# vertices taken in order around the boundary. The test is blind to the winding direction.
#
# Each side is judged by `cross2` divided first by `|e|` and then by `L`, where `e` is the edge and
# `L = max(|e|, |a|, |p|)` is the larger of the edge length and the coordinate magnitudes
# involved. The quotient is the signed distance of `p` from the edge's line as a fraction of
# `L`: uniform along the edge, free of the polygon's absolute size when it sits at the origin,
# and not smaller than the round-off of the cross product, which grows with the coordinates.
# Zero-length edges carry no side and are skipped. When every edge reads zero within the
# tolerance (the vertices and `p` are collinear, or nearly so for a sliver polygon), `p` is
# inside iff it lies within the bounding box of the vertices, which for collinear vertices is
# the segment they span.
@inline function _inside_convex(p, vertices::Tuple)
    n = length(vertices)
    𝐩 = coords(p)
    norm𝐩 = norm(𝐩)
    has_neg = false
    has_pos = false
    for i in eachindex(vertices)
        𝐚 = coords(vertices[i])
        𝐛 = coords(vertices[i % n + 1])
        len = norm(𝐛 - 𝐚)
        iszero(len) && continue
        side = (cross2(𝐚, 𝐛, 𝐩) / len) / max(len, norm(𝐚), norm𝐩)
        isquasizero(side) && continue
        has_neg |= side < zero(side)
        has_pos |= side > zero(side)
    end
    (has_neg || has_pos) && return !(has_neg && has_pos)
    return _inside_vertex_bbox(𝐩, vertices)
end

# Inclusive test of `𝐩` against the axis-aligned bounding box of `vertices`.
@inline function _inside_vertex_bbox(𝐩, vertices::Tuple)
    xmin, xmax = extrema(v -> coords(v)[1], vertices)
    ymin, ymax = extrema(v -> coords(v)[2], vertices)
    return leq_r(xmin, 𝐩[1]) && leq_r(𝐩[1], xmax) && leq_r(ymin, 𝐩[2]) && leq_r(𝐩[2], ymax)
end

# Objects carrying a bounding box are rejected cheaply before the exact test runs.
@inline function inside(p::QueryPoint{2}, object::Union{Rectangle, Hexagon, Ellipse, Circle})
    return inside(p, object.box) && _inside(p, object)
end

@inline inside(p::QueryPoint{3}, object::Sphere) = inside(p, object.box) && _inside(p, object)

@inline function inside(p::QueryPoint{2}, box::BBox{2})
    (; origin, h, l) = box
    px, py = p[1], p[2]
    ox, oy = origin[1], origin[2]
    # Each edge is tested against both scales: relative to its coordinate (`ox`, `ox + l`), and
    # in units of the extent `l`. A point is rejected only if both tests say it is outside, so
    # round-off in the coordinate (far from the origin) and an edge near zero are both
    # tolerated, while a box smaller than the tolerance near zero still has a boundary.
    _outside(px, ox, ox + l, l) && return false
    _outside(py, oy, oy + h, h) && return false
    return true
end

# `x` is outside `[lo, hi]`, an interval of length `len`, by more than round-off: relative to the
# coordinates, with no absolute band near zero, and in units of `len`.
@inline function _outside(x, lo, hi, len)
    t = (x - lo) / len
    return (_lt_rel(x, lo) && lt_r(t, zero(t))) || (_lt_rel(hi, x) && gt_r(t, one(t)))
end

# `a < b` by more than a tolerance relative to the larger operand. Unlike `lt_r` there is no
# absolute band near zero, which has no scale to compare against.
@inline function _lt_rel(a, b)
    a, b = promote(a, b)
    return a < b && b - a ≥ TOL_FACTOR * eps(typeof(a)) * max(abs(a), abs(b))
end

@inline function inside(p::QueryPoint{3}, box::BBox{3})
    (; origin, h, l, d) = box
    px, py, pz = p[1], p[2], p[3]
    ox, oy, oz = origin[1], origin[2], origin[3]
    _outside(px, ox, ox + l, l) && return false
    _outside(py, oy, oy + h, h) && return false
    _outside(pz, oz, oz + d, d) && return false
    return true
end

@inline inside(p::QueryPoint{2}, t::Triangle) = _inside_convex(p, (t.p1, t.p2, t.p3))

@inline function inside(p::QueryPoint{2}, t::Trapezoid)
    (; origin, h, l1, l2) = t
    ox, oy = origin[1], origin[2]
    # The right angle, then along `l1`, along `l2`, and back down the perpendicular leg.
    vertices = (
        SVector(ox, oy),
        SVector(ox + l1, oy),
        SVector(ox + l2, oy + h),
        SVector(ox, oy + h),
    )
    return _inside_convex(p, vertices)
end

@inline function inside(p::QueryPoint{N}, s::Segment{N}) where {N}
    𝐫 = coords(s.p2) - coords(s.p1)
    𝐝 = coords(p) - coords(s.p1)
    r² = sum(abs2, 𝐫)

    # Position along the segment, and the offset from its infinite line measured as a
    # fraction of its length so that the tolerance follows the scale of the geometry.
    t = dot(𝐝, 𝐫) / r²
    isquasizero(norm(𝐝 - t * 𝐫) / √r²) || return false
    return _inunitrange(t)
end

@inline inside(p::QueryPoint{2}, l::Line) = isequal_r(p[2], line(l, p[1]))

function inside(p::QueryPoint{2}, lay::Layering)
    (; center, thickness, ratio, sinθ, cosθ, perturb_amp, perturb_width) = lay

    𝐱 = coords(p) - coords(center)
    𝐑 = rotation_matrix(sinθ, cosθ)
    𝐱′ = 𝐑 * 𝐱

    # Gaussian perturbation of the layer interfaces
    δy = perturb_amp * exp(-𝐱′[1]^2 / (2 * perturb_width^2))

    # Local vertical position within one period of the layering
    y_mod = mod(𝐱′[2] - δy, thickness)

    return leq_r(y_mod, ratio * thickness)
end

@inline function _inside(p::QueryPoint{2}, rect::Rectangle)
    (; center, h, l, cosθ, sinθ) = rect

    # For an axis-aligned rectangle the bounding box is the rectangle itself, and the
    # caller has already tested it.
    iszero(sinθ) && return true

    𝐱′ = rotation_matrix(sinθ, cosθ) * (coords(p) - coords(center))
    # in units of the sides, so that the tolerance follows the rectangle's size
    half = one(eltype(𝐱′)) / 2
    return leq_r(abs(𝐱′[1]) / l, half) && leq_r(abs(𝐱′[2]) / h, half)
end

@inline function _inside(p::QueryPoint{2}, ellipse::Ellipse)
    (; center, a, b, cosθ, sinθ) = ellipse

    𝐱 = coords(p) - coords(center)
    𝐱′ = iszero(sinθ) ? 𝐱 : rotation_matrix(sinθ, cosθ) * 𝐱

    return leq_r((𝐱′[1] / a)^2 + (𝐱′[2] / b)^2, one(eltype(𝐱′)))
end

@inline function _inside(p::QueryPoint, sphere::Union{Circle, Sphere})
    (; center, radius) = sphere
    𝐱 = coords(p) - coords(center)
    # in units of the radius, so that the tolerance follows the sphere's size
    return leq_r(sum(abs2, 𝐱) / radius^2, one(eltype(𝐱)))
end

@inline function _inside(p::QueryPoint{2}, hex::Hexagon)
    (; vertices) = hex
    return _inside_convex(p, ntuple(i -> vertices[:, i], Val(6)))
end
