module MapTests

using EVTractionDriveDemo.Examples
using Test
using DyadInterface: symbolic_container

include("../scripts/drive_map.jl")

@testset "Efficiency map" begin
    map = drive_map()
    efficiency = [
        T <= 0 || isnan(map.motor[i, j]) ? 0.0 : T * w / (T * w + map.motor[i, j])
            for (i, T) in enumerate(map.torques), (j, w) in enumerate(map.speeds)
    ]
    @test 0.97 < maximum(efficiency) < 0.99
    # The losses at one point, by hand: least-current point for 100 N·m at 432 rad/s
    j, i = findfirst(==(432.0), map.speeds), findfirst(==(100.0), map.torques)
    iron = 60 * 432 / 440 + 120 * (432 / 440)^2
    torque = 100 + iron / 432
    current = minimum(hypot(d, torque / (6 * (0.08 - 0.4e-3 * d))) for d in -355:0.1:0)
    @test map.motor[i, j] ≈ 1.5 * 0.012 * current^2 + iron rtol = 0.01
    device = 0.85 + 5000 * 1.0e-4 * 375 / 400
    by_hand = 6 / pi * device * current + 1.5 * 1.6e-3 * current^2
    @test map.inverter[i, j] ≈ by_hand rtol = 0.01
    # The cycle energy from the map agrees with the direct simulation
    r = HighwayCycleTransient()
    direct = r.sol(765.0, idxs = symbolic_container(r).car.battery.E)
    @test cycle_energy(map) ≈ direct rtol = 0.01
end

end
