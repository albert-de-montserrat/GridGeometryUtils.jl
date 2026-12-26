# Randomized checks of the Float64 and Float32 code against the statements proved in
# lean/GridGeometryLean. Each testset names the Lean theorem it mirrors. References are
# evaluated exactly in `Rational{BigInt}` from the floating-point inputs the code receives,
# and the inputs are kept clear of the tolerance band `1000 * eps(T)`, where the
# floating-point predicates are entitled to differ from their exact models.

# A module keeps the helpers out of the scope shared with the other test files.
module PropertyTests

using Test, StaticArrays, GridGeometryUtils, Random
using GridGeometryUtils: isequal_r, lt_r, gt_r, cross2, rotation_matrix

const NCASES = 1000
const rng = Xoshiro(20261206)

Q(x) = Rational{BigInt}(x)
exact(v) = (Q(v[1]), Q(v[2]))
xcross(a, b, c) = (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1])
vnorm(v) = hypot(v[1], v[2])
bignorm(v) = sqrt(BigFloat(v[1])^2 + BigFloat(v[2])^2)
bigdist(a, b) = bignorm((b[1] - a[1], b[2] - a[2]))

uniform(T, lo, hi) = T(lo + (hi - lo) * rand(rng))
randpoint(T, lo, hi) = Point(uniform(T, lo, hi), uniform(T, lo, hi))

# Smallest distance of `p` from the edge lines of the closed polygon `vs`, as a fraction of
# the largest edge length or coordinate magnitude involved. All arguments are exact.
function clearance(p, vs)
    n = length(vs)
    D = max(bignorm(p), maximum(bignorm, vs), maximum(i -> bigdist(vs[i], vs[i % n + 1]), 1:n))
    d = minimum(i -> abs(BigFloat(xcross(vs[i], vs[i % n + 1], p))) / bigdist(vs[i], vs[i % n + 1]), 1:n)
    return d / D
end

shoelace(vs) = sum(i -> xcross((0, 0), vs[i], vs[i % length(vs) + 1]), eachindex(vs)) / 2
polyperimeter(vs) = sum(i -> bigdist(vs[i], vs[i % length(vs) + 1]), eachindex(vs))

dot3(u, v) = sum(u .* v)
cross3(u, v) = SVector(u[2] * v[3] - u[3] * v[2], u[3] * v[1] - u[1] * v[3], u[1] * v[2] - u[2] * v[1])

# Rotation matrix of a uniformly distributed random unit quaternion.
function randrotation(T)
    q = SVector(ntuple(_ -> randn(rng), 4))
    w, x, y, z = q / sqrt(sum(abs2, q))
    return SMatrix{3, 3, T}(
        1 - 2 * (y^2 + z^2), 2 * (x * y + w * z), 2 * (x * z - w * y),
        2 * (x * y - w * z), 1 - 2 * (x^2 + z^2), 2 * (y * z + w * x),
        2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x^2 + y^2),
    )
end

# The canonical cubed-sphere frames, or a randomly rotated copy of them.
function randframes(T)
    F = CubedSphereFrames{T}()
    rand(rng) < 0.25 && return F
    R = randrotation(T)
    return CubedSphereFrames(map(v -> R * v, F.n), map(v -> R * v, F.e1), map(v -> R * v, F.e2))
end

# A direction of random length whose two largest `|n[k] ⋅ d|` differ by at least 1% of the
# largest, which keeps it clear of the panel edges of `F`.
function randinterior(T, F)
    while true
        d = SVector(ntuple(_ -> uniform(T, -1, 1), 3)) * T(10.0^rand(rng, -6:6))
        x, y, _ = sort([abs(dot3(F.n[k], d)) for k in (1, 2, 5)]; rev = true)
        x - y ≥ 0.01 * x > 0 && return d
    end
    return
end

@testset "properties mirroring the Lean proofs" begin
    @testset "$T" for T in (Float64, Float32)
        tol = 1000 * eps(T)
        rtol = sqrt(eps(T))

        @testset "comparisons: eqR_symm, trichotomy" begin
            mag() = T((rand(rng) - 0.5) * 10.0^rand(rng, -6:6))
            for _ in 1:NCASES
                a = mag()
                b = rand(rng, (
                    () -> mag(),
                    () -> a * (1 + T((rand(rng) - 0.5) * 10.0^-rand(rng, 1:9))),
                    () -> T((rand(rng) - 0.5) * 2 * tol),
                    () -> a,
                ))()
                @test isequal_r(a, b) == isequal_r(b, a)
                @test count((lt_r(a, b), isequal_r(a, b), gt_r(a, b))) == 1
            end
        end

        @testset "vectors: cross2_antisymm, cross2_rot, normSq_rot" begin
            for _ in 1:NCASES
                u = SVector(uniform(T, -1, 1), uniform(T, -1, 1))
                v = SVector(uniform(T, -1, 1), uniform(T, -1, 1))
                @test cross2(u, v) == -cross2(v, u)

                s, c = sincos(uniform(T, 0, 2π))
                R = rotation_matrix(s, c)
                # `cross2` may cancel to far below `|u| * |v|`, the scale of its round-off.
                @test isapprox(cross2(R * u, R * v), cross2(u, v); rtol, atol = rtol * vnorm(u) * vnorm(v))
                @test vnorm(R * u) ≈ vnorm(u) rtol = rtol
            end
        end

        @testset "triangle: insideConvex_tri_iff, at every scale" begin
            tested = 0
            for _ in 1:NCASES
                base = ntuple(_ -> (2rand(rng) - 1, 2rand(rng) - 1), 4)
                for k in -8:8
                    a, b, c, p = map(q -> Point(T(q[1] * 10.0^k), T(q[2] * 10.0^k)), base)
                    ea, eb, ec, ep = exact.((a, b, c, p))
                    clearance(ep, (ea, eb, ec)) ≥ 1.0e-3 || continue
                    D = xcross(ea, eb, ec)
                    λ = (xcross(eb, ec, ep) / D, xcross(ec, ea, ep) / D, xcross(ea, eb, ep) / D)
                    @test inside(p, Triangle(a, b, c)) == all(≥(-tol), λ)
                    tested += 1
                end
            end
            @test tested ≥ 0.8 * 17 * NCASES
        end

        @testset "trapezoid: insideConvex_of_mem_hull and its converse" begin
            tested = 0
            for _ in 1:NCASES
                o = randpoint(T, -10, 10)
                h, l1, l2 = uniform(T, 0.1, 2), uniform(T, 0, 2), uniform(T, 0, 2)
                t = Trapezoid(o, h, l1, l2)
                p = Point(o[1] + uniform(T, -0.5, 2.5), o[2] + uniform(T, -0.5, 2.5))
                eo, ep = exact(o), exact(p)
                vs = (
                    eo, (eo[1] + Q(l1), eo[2]),
                    (eo[1] + Q(l2), eo[2] + Q(h)), (eo[1], eo[2] + Q(h)),
                )
                # A zero-length parallel side collapses two vertices into one.
                vs = unique(vs)
                clearance(ep, vs) ≥ 1.0e-3 || continue
                # Counter-clockwise, so the hull is where every edge has `p` on its left.
                expected = all(i -> xcross(vs[i], vs[i % length(vs) + 1], ep) > 0, eachindex(vs))
                @test inside(p, t) == expected
                tested += 1
            end
            @test tested ≥ 0.8 * NCASES
        end

        @testset "hexagon: insideConvex_of_mem_hull and its converse" begin
            tested = 0
            for _ in 1:NCASES
                c = randpoint(T, -10, 10)
                radius = uniform(T, 0.1, 5)
                hex = Hexagon(c, radius; θ = uniform(T, 0, 2π))
                p = Point(c[1] + uniform(T, -1.5, 1.5) * radius, c[2] + uniform(T, -1.5, 1.5) * radius)
                vs = ntuple(i -> exact(hex.vertices[:, i]), 6)
                ep = exact(p)
                clearance(ep, vs) ≥ 1.0e-3 || continue
                signs = ntuple(i -> xcross(vs[i], vs[i % 6 + 1], ep) > 0, 6)
                @test inside(p, hex) == (all(signs) || !any(signs))
                tested += 1
            end
            @test tested ≥ 0.8 * NCASES
        end

        @testset "chord areas: chordArea_compl, chordArea_self" begin
            # The point at boundary parameter `s` of `r`, mapped from the frame of `r`.
            function world(r, s)
                (; l, h, center, sinθ, cosθ) = r
                e, f = floor(Int, s), T(s - floor(s))
                x, y = e == 0 ? (-l / 2 + f * l, -h / 2) :
                    e == 1 ? (l / 2, -h / 2 + f * h) :
                    e == 2 ? (l / 2 - f * l, h / 2) : (-l / 2, h / 2 - f * h)
                return Point(center[1] + cosθ * x - sinθ * y, center[2] + sinθ * x + cosθ * y)
            end
            randrect() = Rectangle(
                (uniform(T, -2, 2), uniform(T, -2, 2)), uniform(T, 0.5, 3), uniform(T, 0.5, 3);
                θ = rand(rng) < 0.25 ? rand(rng, (0, π / 2, π)) : uniform(T, 0, 2π),
            )
            tested = 0
            for _ in 1:NCASES
                r = randrect()
                s1, s2 = 4rand(rng), 4rand(rng)
                min(abs(s1 - s2), 4 - abs(s1 - s2)) ≥ 1.0e-2 || continue
                p1, p2 = world(r, s1), world(r, s2)
                @test intersecting_area(p1, p2, r) + intersecting_area(p2, p1, r) ≈ area(r)
                @test_throws "chord endpoints coincide" intersecting_area(p1, p1, r)
                tested += 1
            end
            @test tested ≥ 0.8 * NCASES

            r = randrect()
            for i in 0:3, j in 0:3
                p1, p2 = world(r, i), world(r, j)
                if i == j
                    @test_throws "chord endpoints coincide" intersecting_area(p1, p2, r)
                else
                    @test intersecting_area(p1, p2, r) + intersecting_area(p2, p1, r) ≈ area(r)
                end
            end
        end

        @testset "segments: dointersect_iff, crossing_meets" begin
            tested = 0
            for _ in 1:NCASES
                p1, p2, q1, q2 = ntuple(_ -> randpoint(T, -1, 1), 4)
                e1, e2, f1, f2 = exact.((p1, p2, q1, q2))
                r = (e2[1] - e1[1], e2[2] - e1[2])
                s = (f2[1] - f1[1], f2[2] - f1[2])
                denom = xcross((0, 0), r, s)
                abs(denom) ≥ 1.0e-2 * bignorm(r) * bignorm(s) || continue
                d = (f1[1] - e1[1], f1[2] - e1[2])
                t, u = xcross((0, 0), d, s) / denom, xcross((0, 0), d, r) / denom
                minimum(abs, (t, t - 1, u, u - 1)) ≥ 1.0e-3 || continue
                s1, s2 = Segment(p1, p2), Segment(q1, q2)
                @test dointersect(s1, s2) == (0 ≤ t ≤ 1 && 0 ≤ u ≤ 1)

                x = exact(intersection(s1, s2))
                D = max(bignorm(x), maximum(bignorm, (e1, e2, f1, f2)))
                @test abs(BigFloat(xcross(e1, e2, x))) / bigdist(e1, e2) ≤ rtol * D
                @test abs(BigFloat(xcross(f1, f2, x))) / bigdist(f1, f2) ≤ rtol * D
                tested += 1
            end
            @test tested ≥ 0.8 * NCASES
        end

        @testset "areas: tri_area_eq, hex_area, hex_side, trapezoid_slant, ramanujan_circle" begin
            for _ in 1:NCASES
                a, b, c = ntuple(_ -> randpoint(T, -1, 1), 3)
                ea, eb, ec = exact.((a, b, c))
                # Each `muladd` term rounds at the scale of the largest coordinate product.
                scale = maximum(v -> max(abs(v[1]), abs(v[2])), (a, b, c))^2
                @test abs(area(Triangle(a, b, c)) - abs(xcross(ea, eb, ec)) / 2) ≤ 64 * eps(T) * scale

                radius = uniform(T, 0.1, 10)
                hex = Hexagon((uniform(T, -10, 10), uniform(T, -10, 10)), radius; θ = uniform(T, 0, 2π))
                hv = ntuple(i -> exact(hex.vertices[:, i]), 6)
                @test area(hex) ≈ shoelace(hv) rtol = rtol
                @test perimeter(hex) ≈ polyperimeter(hv) rtol = rtol

                h, l1, l2 = uniform(T, 0.1, 2), uniform(T, 0, 2), uniform(T, 0, 2)
                trap = Trapezoid(randpoint(T, -10, 10), h, l1, l2)
                tv = ((0, 0), (Q(l1), 0), (Q(l2), Q(h)), (0, Q(h)))
                @test area(trap) ≈ shoelace(tv) rtol = rtol
                @test perimeter(trap) ≈ polyperimeter(tv) rtol = rtol

                @test perimeter(Ellipse(randpoint(T, -10, 10), radius, radius)) ≈ 2 * T(π) * radius rtol = 16 * eps(T)
            end
        end

        @testset "cubed-sphere frames: canonical_cubeAligned, canonical_rightHanded" begin
            C = CubedSphereFrames{T}()
            # The construction of `F` itself checks the alignment, within the tolerance.
            for F in (C, ntuple(_ -> randframes(T), NCASES)...), p in 1:6
                n, e1, e2 = F.n[p], F.e1[p], F.e2[p]
                atol = 16 * eps(T)
                for u in (n, e1, e2)
                    @test dot3(u, u) ≈ 1 atol = atol
                    @test count(m -> isapprox(m, u; atol), F.n) == 1
                    @test count(m -> isapprox(m, -u; atol), F.n) == 1
                end
                @test maximum(abs, (dot3(n, e1), dot3(n, e2), dot3(e1, e2))) ≤ atol
                @test cross3(e1, e2) ≈ n atol = atol
            end
        end

        @testset "cubed-sphere direction: direction_unit" begin
            for _ in 1:NCASES
                F, p = randframes(T), rand(rng, 1:6)
                a, b = uniform(T, -0.49, 1.49), uniform(T, -0.49, 1.49)
                d = cubedsphere_direction(p, a, b, F)
                @test dot3(d, d) ≈ 1 atol = 16 * eps(T)
            end
        end

        @testset "cubed-sphere location: locate_pos, locate_range, locate_scale" begin
            for _ in 1:NCASES
                F = randframes(T)
                d = randinterior(T, F)
                p, a, b = cubedsphere_locate(d, F)
                c = dot3(F.n[p], d)
                @test c > 0
                @test all(k -> dot3(F.n[k], d) ≤ c, 1:6)
                # The arguments of `atan` lie in [-1, 1], so `a` and `b` need no clamping.
                @test max(abs(dot3(F.e1[p], d)), abs(dot3(F.e2[p], d))) ≤ c
                @test 0 ≤ a ≤ 1
                @test 0 ≤ b ≤ 1

                q, a2, b2 = cubedsphere_locate(uniform(T, 0.1, 10) * d, F)
                @test q == p
                @test a2 ≈ a atol = 16 * eps(T)
                @test b2 ≈ b atol = 16 * eps(T)
            end
        end

        @testset "cubed-sphere round trips: locate_direction_interior, direction_locate" begin
            for _ in 1:NCASES
                F, p = randframes(T), rand(rng, 1:6)
                a, b = uniform(T, 0.01, 0.99), uniform(T, 0.01, 0.99)
                q, a2, b2 = cubedsphere_locate(cubedsphere_direction(p, a, b, F), F)
                @test q == p
                @test a2 ≈ a atol = 32 * eps(T)
                @test b2 ≈ b atol = 32 * eps(T)

                d = randinterior(T, F)
                @test cubedsphere_direction(cubedsphere_locate(d, F)..., F) ≈ d / sqrt(dot3(d, d)) atol = 32 * eps(T)
            end
        end
    end
end

end # module PropertyTests
