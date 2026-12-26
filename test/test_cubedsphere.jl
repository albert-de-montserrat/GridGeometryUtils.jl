# Dot product, norm and cross product of 3-vectors, written out because `LinearAlgebra` is not
# a dependency of the test environment.
cs_dot(x, y) = sum(x .* y)
cs_norm(x) = sqrt(cs_dot(x, x))
cs_cross(x, y) = SVector(x[2] * y[3] - x[3] * y[2], x[3] * y[1] - x[1] * y[3], x[1] * y[2] - x[2] * y[1])

# `frames` with the matrix `R` applied to every vector, in the element type of `R`.
cs_transform(R, frames) = CubedSphereFrames(
    map(v -> R * v, frames.n), map(v -> R * v, frames.e1), map(v -> R * v, frames.e2)
)

# Rotation by 0.3 about z, then by 1.1 about x.
function cs_rotation(T)
    s1, c1 = sincos(0.3)
    s2, c2 = sincos(1.1)
    return SMatrix{3, 3, T}([1 0 0; 0 c2 -s2; 0 s2 c2] * [c1 -s1 0; s1 c1 0; 0 0 1])
end

cs_direction_allocs(p, a, b, frames) = @allocated cubedsphere_direction(p, a, b, frames)
cs_locate_allocs(d, frames) = @allocated cubedsphere_locate(d, frames)

@testset "Cubed sphere" begin
    @testset "canonical frames" begin
        x, y, z = SVector(1, 0, 0), SVector(0, 1, 0), SVector(0, 0, 1)
        for T in (Float64, Float32)
            F = CubedSphereFrames{T}()
            @test F isa CubedSphereFrames{T}
            @test isbits(F)
            @test (F.n[1], F.e1[1], F.e2[1]) == (x, y, z)
            @test (F.n[2], F.e1[2], F.e2[2]) == (y, -x, z)
            @test (F.n[3], F.e1[3], F.e2[3]) == (-x, -y, z)
            @test (F.n[4], F.e1[4], F.e2[4]) == (-y, x, z)
            @test (F.n[5], F.e1[5], F.e2[5]) == (z, x, y)
            @test (F.n[6], F.e1[6], F.e2[6]) == (-z, y, x)
            for p in 1:6
                @test cs_cross(F.e1[p], F.e2[p]) == F.n[p]
            end
        end
        @test CubedSphereFrames() === CubedSphereFrames{Float64}()
    end

    @testset "constructors and conversion" begin
        F, F32 = CubedSphereFrames(), CubedSphereFrames{Float32}()
        @test (@inferred CubedSphereFrames(F.n, F.e1, F.e2)) === F
        @test (@inferred CubedSphereFrames(F32.n, F32.e1, F32.e2)) === F32
        # element types are promoted across the fields, and coerced by an explicit `T`
        @test CubedSphereFrames(F32.n, F.e1, F32.e2) === F
        @test CubedSphereFrames{Float32}(F.n, F.e1, F.e2) === F32
        @test CubedSphereFrames{Int}(F.n, F.e1, F.e2) isa CubedSphereFrames{Int}

        @test convert(CubedSphereFrames{Float32}, F) === F32
        @test convert(CubedSphereFrames{Float64}, F32) === F
        @test convert(CubedSphereFrames{Float64}, F) === F
        @test CubedSphereFrames{Float32}(F) === F32
        # rotated frames keep their Float32 round-off when widened
        s, c = sincos(0.3f0)
        R = SMatrix{3, 3, Float32}(c, s, 0, -s, c, 0, 0, 0, 1)
        G32 = CubedSphereFrames(map(x -> R * x, F32.n), map(x -> R * x, F32.e1), map(x -> R * x, F32.e2))
        G = convert(CubedSphereFrames{Float64}, G32)
        @test G isa CubedSphereFrames{Float64}
        @test G.n == G32.n
        @test_throws "cube-aligned" CubedSphereFrames(G.n, G.e1, G.e2)
    end

    @testset "validation" begin
        for T in (Float64, Float32)
            F = CubedSphereFrames{T}()
            R = cs_rotation(T)
            @test cs_transform(R, F) isa CubedSphereFrames{T}
            # a mirror image is cube-aligned too, with left-handed frames
            @test CubedSphereFrames(F.n, F.e2, F.e1) isa CubedSphereFrames{T}

            for G in (F, cs_transform(R, F))
                (; n, e1, e2) = G
                message = "cubed-sphere frames must be cube-aligned"
                @test_throws ArgumentError CubedSphereFrames(2 .* n, e1, e2)
                @test_throws message CubedSphereFrames(2 .* n, e1, e2)
                # tangents turned by 45° about each center: orthonormal, but not aligned
                r = sqrt(T(1) / 2)
                @test_throws message CubedSphereFrames(n, r .* (e1 .+ e2), r .* (e2 .- e1))
                # panel 2 repeats the frame of panel 1
                repeated(v) = (v[1], v[1], v[3], v[4], v[5], v[6])
                @test_throws message CubedSphereFrames(repeated(n), repeated(e1), repeated(e2))
                @test_throws message CubedSphereFrames(n, e1, e1)
                @test_throws message CubedSphereFrames(T(NaN) .* n, e1, e2)
            end
        end
    end

    @testset "direction and locate" begin
        F = CubedSphereFrames()
        for p in 1:6, a in (0.0, 0.1, 0.5, 0.77, 1.0), b in (0.0, 0.3, 0.5, 1.0)
            d = cubedsphere_direction(p, a, b, F)
            @test cs_norm(d) ≈ 1
            q, a2, b2 = cubedsphere_locate(d, F)
            # an edge is shared between panels, so only interior points determine theirs
            if 0 < a < 1 && 0 < b < 1
                @test q == p
                @test a2 ≈ a atol = 1.0e-14
                @test b2 ≈ b atol = 1.0e-14
            end
            @test cubedsphere_direction(q, a2, b2, F) ≈ d
        end

        # panel center, equiangular spacing along a panel axis, and panel edge
        @test cubedsphere_direction(5, 0.5, 0.5, F) == [0.0, 0.0, 1.0]
        @test cubedsphere_direction(1, 0.75, 0.5, F) ≈ [cosd(22.5), sind(22.5), 0]
        @test cubedsphere_direction(1, 0.5, 0.25, F) ≈ [cosd(22.5), 0, -sind(22.5)]
        @test cubedsphere_direction(1, 1.0, 0.5, F) ≈ [1, 1, 0] / sqrt(2)

        # past an edge lies the panel centered on the tangent that points across it
        for p in 1:6
            for (a, b, center) in (
                    (1.05, 0.5, F.e1[p]), (-0.05, 0.3, -F.e1[p]),
                    (0.4, 1.05, F.e2[p]), (0.6, -0.05, -F.e2[p]), (1.1, 1.05, F.e1[p]),
                )
                d = cubedsphere_direction(p, a, b, F)
                q, a2, b2 = cubedsphere_locate(d, F)
                @test F.n[q] == center
                @test cubedsphere_direction(q, a2, b2, F) ≈ d
            end
        end
    end

    @testset "Float32 round trip" begin
        F = CubedSphereFrames{Float32}()
        for p in 1:6, a in (0.1f0, 0.3f0, 0.9f0), b in (0.2f0, 0.6f0)
            q, a2, b2 = cubedsphere_locate(cubedsphere_direction(p, a, b, F), F)
            @test q == p
            @test a2 ≈ a atol = 10 * eps(Float32)
            @test b2 ≈ b atol = 10 * eps(Float32)
        end
    end

    @testset "directions in either point form, of any length" begin
        F = CubedSphereFrames()
        @test cubedsphere_locate(SVector(0, 3, 0), F) == (2, 0.5, 0.5)
        @test cubedsphere_locate(Point(0, 0, -2), F) == (6, 0.5, 0.5)
        d = cubedsphere_direction(4, 0.2, 0.9, F)
        @test cubedsphere_locate(Point(d), F) == cubedsphere_locate(d, F)
        q, a, b = cubedsphere_locate(3 * d, F)
        @test q == 4
        @test a ≈ 0.2
        @test b ≈ 0.9
    end

    @testset "ties go to the lowest-numbered panel" begin
        F = CubedSphereFrames()
        @test cubedsphere_locate(SVector(1.0, 1.0, 1.0), F) == (1, 1.0, 1.0)
        @test cubedsphere_locate(SVector(0.0, 1.0, 1.0), F) == (2, 0.5, 1.0)
        @test cubedsphere_locate(SVector(-1.0, 0.0, 1.0), F) == (3, 0.5, 1.0)
        @test cubedsphere_locate(SVector(0.0, -1.0, -1.0), F) == (4, 0.5, 0.0)
    end

    @testset "element types" begin
        F, F32 = CubedSphereFrames(), CubedSphereFrames{Float32}()
        for (frames, a, b, T) in (
                (F, 0.25f0, 0.5f0, Float64), (F, 0, 1, Float64),
                (F32, 0.25f0, 0.5f0, Float32), (F32, 0, 1, Float32), (F32, 0.25f0, 1, Float32),
                (F32, 0.25, 0.5, Float64), (F32, 0.25f0, 0.5, Float64),
            )
            d = @inferred cubedsphere_direction(2, a, b, frames)
            @test d isa SVector{3, T}
            @test d ≈ cubedsphere_direction(2, Float64(a), Float64(b), F)
        end
        for (frames, d, T) in (
                (F, SVector(0.125f0, 0.75f0, 0.25f0), Float64), (F, SVector(1, 6, 2), Float64),
                (F32, SVector(0.125f0, 0.75f0, 0.25f0), Float32), (F32, SVector(1, 6, 2), Float32),
                (F32, SVector(0.125, 0.75, 0.25), Float64),
            )
            for query in (d, Point(d))
                p, a, b = @inferred cubedsphere_locate(query, frames)
                @test (p, typeof(a), typeof(b)) == (2, T, T)
                @test a ≈ 0.5 - atan(1 / 6) / (π / 2)
                @test b ≈ 0.5 + atan(1 / 3) / (π / 2)
            end
        end
    end

    @testset "no allocations" begin
        for T in (Float64, Float32)
            F = CubedSphereFrames{T}()
            a, b = T(0.3), T(0.6)
            d = cubedsphere_direction(6, a, b, F)
            cs_direction_allocs(6, a, b, F)
            cs_locate_allocs(d, F)
            @test cs_direction_allocs(6, a, b, F) == 0
            @test cs_locate_allocs(d, F) == 0
        end
    end

    @testset "invalid input" begin
        for T in (Float64, Float32)
            F = CubedSphereFrames{T}()
            h = T(0.5)
            message = "cubed-sphere coordinates must lie strictly between -1/2 and 3/2"
            for x in T.((-0.5, 1.5, -2, 3, NaN, Inf, -Inf))
                @test_throws ArgumentError cubedsphere_direction(1, x, h, F)
                @test_throws message cubedsphere_direction(1, x, h, F)
                @test_throws message cubedsphere_direction(1, h, x, F)
            end
            @test_throws BoundsError cubedsphere_direction(0, h, h, F)
            @test_throws BoundsError cubedsphere_direction(7, h, h, F)

            message = "a cubed-sphere direction must be nonzero and finite"
            @test_throws ArgumentError cubedsphere_locate(zero(SVector{3, T}), F)
            @test_throws message cubedsphere_locate(zero(SVector{3, T}), F)
            for x in T.((NaN, Inf, -Inf)), i in 1:3
                d = SVector(ntuple(j -> j == i ? x : one(T), 3))
                @test_throws message cubedsphere_locate(d, F)
                @test_throws message cubedsphere_locate(Point(d), F)
            end
        end
    end
end
