module LimitTests

using EVTractionDriveDemo.Examples
using Test
using DyadInterface: symbolic_container

const P, RS, LD, LQ, PSI = 4, 0.012, 0.3e-3, 0.7e-3, 0.08

"""
    search_torque(w, V)

Find the largest torque at a speed by a brute-force search over the currents.
"""
function search_torque(w, V)
    v_max = 0.98 * 0.95V / sqrt(3)
    best = (0.0, 0.0, 0.0)
    for d in -355:0.5:0, q in 0:0.5:355
        hypot(d, q) <= 355 || continue
        we = P * w
        hypot(RS * d - we * LQ * q, RS * q + we * (LD * d + PSI)) <= v_max || continue
        T = 1.5P * (PSI * q + (LD - LQ) * d * q)
        T * w <= 80.0e3 && T > best[1] && (best = (T, d, q))
    end
    return best
end

"""
    search_current(T, w, V)

Find the smallest current for a torque at a speed by a search.
"""
function search_current(T, w, V)
    v_max = 0.98 * 0.95V / sqrt(3)
    return minimum(-355:0.1:0) do d
        q = T / (1.5P * (PSI + (LD - LQ) * d))
        we = P * w
        inside = hypot(RS * d - we * LQ * q, RS * q + we * (LD * d + PSI)) <= v_max
        inside ? hypot(d, q) : Inf
    end
end

@testset "Torque limit at $V V against a search" for V in (375.0, 300.0, 280.0)
    r = DriveBenchTorqueLimitTransient(V_battery = V)
    m = symbolic_container(r)
    motor = m.drive.machine.motor
    for t in 0.5:1.0:9.5
        w, T = r.sol(t, idxs = [motor.w, motor.tau_em])
        @test T ≈ search_torque(w, V)[1] rtol = 0.02
    end
    if V == 375
        @test maximum(r.sol[motor.tau_em]) ≈ 280 rtol = 0.02
        @test maximum(r.sol[m.P_shaft]) <= 80.0e3 * 1.001
    end
end

@testset "Least current below and above the field-weakening speed" begin
    for w in (150.0, 440.0, 900.0)
        r = DriveBenchTorqueSweepTransient(w = w)
        motor = symbolic_container(r).drive.machine.motor
        for t in (2.3, 2.6)
            T, i = r.sol(t, idxs = [motor.tau_em, motor.i_s])
            @test i ≈ search_current(T, w, 375.0) rtol = 0.02
        end
    end
end

end
