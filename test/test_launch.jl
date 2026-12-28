module LaunchTests

using EVTractionDriveDemo.Examples
using Test
using DyadInterface: symbolic_container
using SciMLBase: successful_retcode

# The expected times are hand estimates, made before any run. They come from a separate
# calculation with a torque envelope and a point mass.
function time_to(t, v, x)
    i = findfirst(>=(x), v)
    return t[i - 1] + (x - v[i - 1]) / (v[i] - v[i - 1]) * (t[i] - t[i - 1])
end

function launch(; kw...)
    r = LaunchTransient(; kw...)
    s, car = r.sol, symbolic_container(r).car
    t = 0:0.01:60
    v = s(t, idxs = car.v_kmh).u
    @testset "Limits and balances $(values(kw))" begin
        @test successful_retcode(s)
        motor = car.drive.machine.motor
        @test maximum(s[motor.tau_em]) ≈ 280 rtol = 0.02
        @test maximum(s[motor.i_s]) <= 355 * 1.001
        @test maximum(s[(motor.tau_em - motor.tau_fe) * motor.w]) <= 80.0e3 * 1.001
        # The references plan with 98 % of the voltage. A drive that runs out uses 100 %.
        @test maximum(s[car.voltage_use]) <= 0.985
        # Each loss has the right sign and the energies add up
        parts = s(
            60.0,
            idxs = [
                car.E_inverter,
                car.E_copper,
                car.E_iron,
                car.E_gear,
                car.E_drag,
                car.E_rolling,
                car.E_stored,
            ],
        )
        @test all(>(0), parts)
        @test s(60.0, idxs = car.battery.E) ≈ sum(parts) rtol = 1.0e-6
    end
    return (
        to_50 = time_to(t, v, 50),
        to_100 = time_to(t, v, 100),
        overtake = time_to(t, v, 120) - time_to(t, v, 80),
        top = maximum(v),
        s,
        car,
    )
end

@testset "Gear ratio at 375 V" begin
    for (gear_ratio, to_50, to_100, top) in
        ((6.5, 4.3, 11.4, 187), (7.94, 3.6, 10.7, 153), (9.5, 3.2, 10.4, 128))
        r = launch(; gear_ratio)
        @test r.to_50 ≈ to_50 rtol = 0.05
        @test r.to_100 ≈ to_100 rtol = 0.05
        @test r.top ≈ top rtol = 0.01
    end
end

@testset "Battery voltage" begin
    normal = launch()
    @test normal.overtake ≈ 8.3 rtol = 0.05
    # No gear from 6.5 to 9.5 comes near the overtaking time at 375 V
    @test launch(V_battery = 280.0, gear_ratio = 6.5).overtake > 1.25 * normal.overtake
    for (V_battery, gear_ratio, to_50, overtake) in
        ((300.0, 7.94, 3.8, 10.0), (280.0, 7.94, 3.9, 11.1), (280.0, 9.5, nothing, 11.4))
        r = launch(; V_battery, gear_ratio)
        isnothing(to_50) || @test r.to_50 ≈ to_50 rtol = 0.05
        @test r.overtake ≈ overtake rtol = 0.05
        if V_battery == 280
            @test r.overtake > 1.25 * normal.overtake
            # At 100 km/h the drive plans with 98 % of the voltage of the inverter.
            t = time_to(0:0.01:60, r.s(0:0.01:60, idxs = r.car.v_kmh).u, 100)
            @test r.s(t, idxs = r.car.voltage_use) ≈ 0.98 atol = 0.005
        end
    end
end

@testset "Friction that the driven tires need" begin
    # Motor torque over the gear, less what speeds up the wheels, on half of the weight
    for gear_ratio in (7.94, 9.5)
        r = LaunchTransient(; gear_ratio)
        force = r.sol(1.0, idxs = symbolic_container(r).car.car.body.flange_a.f)
        wheel = 281.7 * gear_ratio * 0.97 / 0.31
        @test 0.93wheel < force < wheel
        @test maximum(r.sol[symbolic_container(r).car.car.friction_needed]) ≈
            force / (0.5 * 1650 * 9.81) rtol = 0.02
    end
end

@testset "The low-battery effect depends on the motor and the inverter" begin
    function overtake(; kw...)
        r = LaunchMotorChoiceTransient(; kw...)
        t = 0:0.01:60
        v = r.sol(t, idxs = symbolic_container(r).car.v_kmh).u
        return time_to(t, v, 120) - time_to(t, v, 80)
    end
    extra(; kw...) =
        overtake(; V_battery = 280.0, kw...) / overtake(; V_battery = 375.0, kw...) - 1
    @test extra() ≈ 0.37 atol = 0.01
    # A motor keeps its power at high speed best when `psi_m / Ld` is close to the current
    # limit. It is 63 % of the limit for 0.07 Wb, 75 % for 0.08 Wb and 88 % for 0.09 Wb.
    @test extra(psi_m = 0.07, i_max = 369.7) > extra() > extra(psi_m = 0.09, i_max = 340.7)
    @test extra(m_max = 1.0) < 0.3
end

@testset "Air drag and rolling resistance slow the car" begin
    r = LaunchTransient()
    s, body = r.sol, symbolic_container(r).car.car
    v = s(20.0, idxs = body.body.v)
    @test s(20.0, idxs = body.P_drag) ≈ 0.5 * 1.2 * 0.66 * v^3 rtol = 1.0e-6
    @test s(20.0, idxs = body.P_rolling) ≈ 0.009 * 1650 * 9.81 * v rtol = 1.0e-6
end

@testset "Current controller sampled at 5 kHz" begin
    r, c = SampledLaunchTransient(), LaunchTransient()
    a, b = symbolic_container(r).car, symbolic_container(c).car
    t = 0:0.01:12
    @test maximum(abs.(r.sol(t, idxs = a.v_kmh).u .- c.sol(t, idxs = b.v_kmh).u)) < 0.05
    @test maximum(r.sol[a.drive.machine.motor.i_s]) <= 355 * 1.005
    @test maximum(r.sol[a.voltage_use]) <= 0.985
end

end
