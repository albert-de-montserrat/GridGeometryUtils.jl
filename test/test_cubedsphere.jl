# local helpers: the test environment has no LinearAlgebra
cs_dot(x, y) = sum(x .* y)
cs_norm(x) = sqrt(cs_dot(x, x))
cs_cross(x, y) = SVector(x[2] * y[3] - x[3] * y[2], x[3] * y[1] - x[1] * y[3], x[1] * y[2] - x[2] * y[1])

@testset "Cubed sphere" begin
    @testset "frames" begin
        for T in (Float64, Float32)
            F = CubedSphereFrames(T)
            @test isbits(F)
            @test eltype(F.n[1]) === T
            for p in 1:6
                @test cs_cross(F.e1[p], F.e2[p]) == F.n[p]          # right-handed
                @test cs_dot(F.n[p], F.e1[p]) == cs_dot(F.n[p], F.e2[p]) == cs_dot(F.e1[p], F.e2[p]) == 0
            end
            # each axis direction is the centre of exactly one panel
            @test sort([findfirst(!iszero, F.n[p]) * Int(sign(sum(F.n[p]))) for p in 1:6]) == [-3, -2, -1, 1, 2, 3]
        end
        @test convert(CubedSphereFrames{Float32}, CubedSphereFrames()) == CubedSphereFrames(Float32)
    end

    @testset "direction and locate" begin
        F = CubedSphereFrames()
        for p in 1:6, a in (0.0, 0.1, 0.5, 0.77, 1.0), b in (0.0, 0.3, 0.5, 1.0)
            d = cubedsphere_direction(F, p, a, b)
            @test cs_norm(d) ≈ 1
            q, a2, b2 = cubedsphere_locate(F, d)
            # interior points come back to their panel; points on an edge may go to the neighbour
            if 0 < a < 1 && 0 < b < 1
                @test q == p
                @test a2 ≈ a atol = 1.0e-14
                @test b2 ≈ b atol = 1.0e-14
            end
            @test cubedsphere_direction(F, q, a2, b2) ≈ d
        end
        # the panel centre and the equiangular spacing along a panel axis
        @test cubedsphere_direction(F, 5, 0.5, 0.5) == [0.0, 0.0, 1.0]
        @test cubedsphere_direction(F, 1, 1.0, 0.5) ≈ [1, 1, 0] / sqrt(2)
        # past a panel edge: the neighbouring panel, near its edge
        for p in 1:6, (a, b) in ((1.05, 0.5), (-0.05, 0.3), (0.4, 1.05), (0.6, -0.05), (1.05, 1.05))
            d = cubedsphere_direction(F, p, a, b)
            q, a2, b2 = cubedsphere_locate(F, d)
            @test q != p
            @test q == argmax([cs_dot(F.n[k], d) for k in 1:6])
            @test cubedsphere_direction(F, q, a2, b2) ≈ d
        end
        # unnormalised input, integer coordinates, Float32
        @test cubedsphere_locate(F, 3 * cubedsphere_direction(F, 4, 0.2, 0.9))[1] == 4
        @test cubedsphere_direction(F, 2, 0, 1) == cubedsphere_direction(F, 2, 0.0, 1.0)
        F32 = CubedSphereFrames(Float32)
        d32 = cubedsphere_direction(F32, 6, 0.3f0, 0.6f0)
        @test eltype(d32) === Float32
        q, a, b = cubedsphere_locate(F32, d32)
        @test (q, typeof(a)) == (6, Float32)
        @test a ≈ 0.3f0 atol = 10 * eps(Float32)
    end
end
