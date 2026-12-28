# Efficiency map of the drive from slow torque sweeps, and the cycle energy it predicts.
using EVTractionDriveDemo
using EVTractionDriveDemo.Examples: DriveBenchTorqueSweepTransient
using DyadInterface: symbolic_container

"""
    interpolate(xs, ys, x)

Interpolate linearly in increasing `xs`, held at both ends.
"""
function interpolate(xs, ys, x)
    x <= xs[1] && return ys[1]
    x >= xs[end] && return ys[end]
    i = searchsortedlast(xs, x)
    return ys[i] + (x - xs[i]) / (xs[i + 1] - xs[i]) * (ys[i + 1] - ys[i])
end

"""
    drive_map(; speeds, torques, V_battery = 375.0)

Compute the motor and inverter loss (W) on a grid of motor speed and shaft torque.

Speed is in rad/s and torque in N·m.
A point that the drive can't reach is `NaN`.
"""
function drive_map(;
        speeds = [10.0; 54.0:54.0:1080.0],
        torques = -280.0:5.0:280.0,
        V_battery = 375.0,
    )
    motor = fill(NaN, length(torques), length(speeds))
    inverter = copy(motor)
    for (j, w) in enumerate(speeds)
        r = DriveBenchTorqueSweepTransient(w = w, V_battery = V_battery)
        m = symbolic_container(r)
        t = 0.1:0.005:4.1
        tau, loss_m, loss_i =
            (r.sol(t, idxs = x).u for x in (m.tau_shaft, m.P_motor_loss, m.P_inverter_loss))
        # Drop the parts where a limit holds the torque constant
        moving = [i for i in eachindex(tau) if i == 1 || tau[i] > tau[i - 1] + 1.0e-3]
        tau, loss_m, loss_i = tau[moving], loss_m[moving], loss_i[moving]
        for (i, T) in enumerate(torques)
            tau[1] - 0.5 <= T <= tau[end] + 0.5 || continue
            motor[i, j] = interpolate(tau, loss_m, T)
            inverter[i, j] = interpolate(tau, loss_i, T)
        end
    end
    return (; speeds, torques, motor, inverter)
end

"""
    lookup(map, table, w, T)

Interpolate in a loss table. Speeds below the first column use the first column.
"""
function lookup(map, table, w, T)
    j = clamp(searchsortedlast(map.speeds, w), 1, length(map.speeds) - 1)
    i = clamp(searchsortedlast(map.torques, T), 1, length(map.torques) - 1)
    a = clamp((w - map.speeds[j]) / (map.speeds[j + 1] - map.speeds[j]), 0, 1)
    b = (T - map.torques[i]) / (map.torques[i + 1] - map.torques[i])
    return (1 - a) * ((1 - b) * table[i, j] + b * table[i + 1, j]) +
        a * ((1 - b) * table[i, j + 1] + b * table[i + 1, j + 1])
end

"""
    highway_cycle()

Read the published cycle as time (s) and speed (m/s).
"""
function highway_cycle()
    lines =
        readlines(joinpath(pkgdir(EVTractionDriveDemo), "assets/data/highway_cycle.csv"))[2:end]
    rows = [parse.(Float64, split(l, ',')) for l in lines]
    return first.(rows), last.(rows)
end

"""
    cycle_energy(map)

Compute the battery energy (J) over the highway cycle from the map and the published speeds.

It works backwards from the road to the battery. The car data are repeated here on
purpose, so this is an internal check of the Dyad model of the car.
"""
function cycle_energy(map)
    m, drag_area, c_rr, r, J_wheels, rho, g = 1650, 0.66, 0.009, 0.31, 4, 1.2, 9.81
    ratio, efficiency, J_rotor = 7.94, 0.97, 0.05
    t, v = highway_cycle()
    energy = 0.0
    n = 10    # steps per second of the cycle
    for k in 1:(length(t) - 1), s in 1:n
        speed = v[k] + (v[k + 1] - v[k]) * (s - 0.5) / n
        speed == 0 &&
            (energy += lookup(map, map.motor .+ map.inverter, 0.0, 0.0) / n; continue)
        a = v[k + 1] - v[k]
        force = (m + J_wheels / r^2) * a + m * g * c_rr + 0.5rho * drag_area * speed^2
        axle = force * r
        w = speed / r * ratio
        T =
            axle / ratio * (axle > 0 ? 1 / efficiency : efficiency) +
            J_rotor * a / r * ratio
        energy +=
            (T * w + lookup(map, map.motor, w, T) + lookup(map, map.inverter, w, T)) / n
    end
    return energy
end
