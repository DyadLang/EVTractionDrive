module CycleTests

using EVTractionDriveDemo.Examples
using Test
using DyadInterface: symbolic_container
using SciMLBase: successful_retcode

function check_cycle(r)
    s, m = r.sol, symbolic_container(r)
    car = m.car
    at_end(x) = s(765.0, idxs = x)
    @test successful_retcode(s)
    @test at_end(car.car.body.s) ≈ 16_507 rtol = 5.0e-3
    err = s(0:0.5:765, idxs = m.speed_error).u
    @test sqrt(sum(abs2, err) / length(err)) <= 1
    @test maximum(s[car.voltage_use]) <= 0.985
    losses = at_end(
        [
            car.E_inverter,
            car.E_copper,
            car.E_iron,
            car.E_gear,
            car.E_drag,
            car.E_rolling,
        ]
    )
    @test all(>(0), losses)
    @test at_end(car.battery.E) ≈ sum(losses) + at_end(car.E_stored) rtol = 1.0e-6
    return at_end(car.battery.E) / 3600, at_end(car.E_inverter) / 3600
end

@testset "EPA highway cycle" begin
    energy, inverter = check_cycle(HighwayCycleTransient())
    @test energy / 16.507 ≈ 106.6 rtol = 0.02    # hand estimate made before any run
    energy_sic, inverter_sic = check_cycle(HighwayCycleSiCTransient())
    # The inverter loses far less, but it is a small part of the total
    @test inverter_sic < 0.3 * inverter
    @test 0.005 < 1 - energy_sic / energy < 0.02
end

end
