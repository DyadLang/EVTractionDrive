# Runs one group of cases and saves signals and metrics in `runs/`. The groups are
# independent, so they can run at the same time:
#
#     julia +dyad-3.6.0 -O0 --project=. scripts/save_runs.jl launch
#
# Groups: launch, limit, map, highway, highway_sic, sampled, sampled_280V, motors, changes.
# After all of them, `scripts/run_record.py` collects the metrics in runs/run_record.json.
using EVTractionDriveDemo
using DyadInterface: symbolic_container
using SciMLBase: successful_retcode
const E = EVTractionDriveDemo.Examples
const RUNS = joinpath(@__DIR__, "..", "runs")
include("drive_map.jl")

json(x::AbstractString) = "\"$x\""
json(x::Union{Bool, Integer}) = string(x)
json(x::Real) = string(round(x, sigdigits = 7))
json(x::Union{NamedTuple, Dict}) =
    "{" *
    join(("\"$k\": " * json(v) for (k, v) in sort(collect(pairs(x)), by = first)), ", ") *
    "}"
metric(value, unit) = Dict("value" => value, "unit" => unit)

function save_metrics(name, model, inputs, metrics)
    write(
        joinpath(RUNS, "$name.metrics.json"),
        json(
            Dict(
                "id" => name,
                "component" => "EVTractionDriveDemo.Examples.$model",
                "inputs" => inputs,
                "metrics" => metrics,
            ),
        ) * "\n"
    )
    return println(
        name,
        ": ",
        join(
            sort(["$k = $(round(v["value"], sigdigits = 5))" for (k, v) in metrics]),
            ", ",
        ),
    )
end

function save_csv(name, columns)
    return open(joinpath(RUNS, "$name.csv"), "w") do io
        println(io, join(first.(columns), ","))
        for row in zip(last.(columns)...)
            println(io, join((round(x, sigdigits = 7) for x in row), ","))
        end
    end
end

"""
    time_to(t, v, x)

Find the time at which the increasing signal `v` first reaches `x`.
"""
function time_to(t, v, x)
    i = findfirst(>=(x), v)
    return t[i - 1] + (x - v[i - 1]) / (v[i] - v[i - 1]) * (t[i] - t[i - 1])
end

"""
    energy_error(s, car, t)

Compute the energy that the counters don't explain, in percent of the battery energy.
"""
function energy_error(s, car, t)
    total, parts... = s(
        t,
        idxs = [
            car.battery.E,
            car.E_inverter,
            car.E_copper,
            car.E_iron,
            car.E_gear,
            car.E_drag,
            car.E_rolling,
            car.E_stored,
        ],
    )
    return 100abs(total - sum(parts)) / total
end

function save_launch()
    walls = Float64[]
    for (V, ratio) in (
            (375.0, 7.94),
            (375.0, 6.5),
            (375.0, 9.5),
            (300.0, 7.94),
            (280.0, 7.94),
            (280.0, 6.5),
            (280.0, 9.5),
        )
        push!(walls, @elapsed r = E.LaunchTransient(V_battery = V, gear_ratio = ratio))
        s, car = r.sol, symbolic_container(r).car
        successful_retcode(s) || error("launch did not finish")
        motor = car.drive.machine.motor
        shaft_power = (motor.tau_em - motor.tau_fe) * motor.w
        t = 0:0.01:60
        v = s(t, idxs = car.v_kmh).u
        name = "launch_$(Int(V))V_gear$(replace(string(ratio), '.' => '_'))"
        shown = 0:0.05:30
        save_csv(
            name,
            [
                "time_s" => shown, "speed_km_h" => s(shown, idxs = car.v_kmh).u,
                "motor_rpm" => s(shown, idxs = motor.w * 30 / pi).u,
                "torque_N_m" => s(shown, idxs = motor.tau_em).u,
                "i_d_A" => s(shown, idxs = motor.i_d).u,
                "i_q_A" => s(shown, idxs = motor.i_q).u,
                "voltage_use" => s(shown, idxs = car.voltage_use).u,
            ],
        )
        save_metrics(
            name,
            "Launch",
            (V_battery = V, gear_ratio = ratio),
            Dict(
                "time_0_50" => metric(time_to(t, v, 50), "s"),
                "time_0_100" => metric(time_to(t, v, 100), "s"),
                "time_80_120" => metric(time_to(t, v, 120) - time_to(t, v, 80), "s"),
                "top_speed" => metric(maximum(v), "km/h"),
                "peak_torque" => metric(maximum(s[motor.tau_em]), "N.m"),
                "peak_shaft_power" =>
                    metric(maximum(s[shaft_power]) / 1000, "kW"),
                "peak_current" => metric(maximum(s[motor.i_s]), "A"),
                "max_voltage_command" =>
                    metric(maximum(s[car.voltage_use]), "of the limit"),
                "voltage_limit_from" => metric(
                    t[findfirst(>=(0.979), s(t, idxs = car.voltage_use).u)] |>
                        x -> s(x, idxs = car.v_kmh),
                    "km/h",
                ),
                "friction_needed" => metric(maximum(s[car.car.friction_needed]), ""),
                "energy_error" => metric(energy_error(s, car, 60.0), "%")
            ),
        )
    end
    later = round(maximum(walls[2:end]), digits = 2)
    println("first launch $(round(walls[1], digits = 1)) s, later ones $later s or less")
    return save_metrics(
        "timing_launch", "Launch", (note = "wall time on a shared Linux server",),
        Dict(
            "first_run" => metric(walls[1], "s"),
            "later_run" => metric(maximum(walls[2:end]), "s"),
        )
    )
end

function save_limit()
    rows = Any[]
    metrics = Dict{String, Any}()
    for V in (375.0, 300.0, 280.0)
        r = E.DriveBenchTorqueLimitTransient(V_battery = V)
        s, m = r.sol, symbolic_container(r)
        motor = m.drive.machine.motor
        t = 0.1:0.05:10.1
        w = s(t, idxs = motor.w).u
        append!(
            rows,
            zip(
                fill(V, length(t)), s(t, idxs = m.rpm).u, s(t, idxs = m.tau_shaft).u,
                s(t, idxs = m.P_shaft / 1000).u,
                s(t, idxs = motor.i_d).u, s(t, idxs = motor.i_q).u,
                s(
                    t,
                    idxs = m.drive.machine.inverter.v_cmd / m.drive.machine.inverter.v_max,
                ).u
            ),
        )
        metrics["power_at_7000rpm_$(Int(V))V"] =
            metric(interpolate(w, s(t, idxs = m.P_shaft / 1000).u, 7000pi / 30), "kW")
        metrics["peak_torque_$(Int(V))V"] = metric(maximum(s[motor.tau_em]), "N.m")
        metrics["max_voltage_command_$(Int(V))V"] = metric(
            maximum(
                s(
                    t,
                    idxs = m.drive.machine.inverter.v_cmd / m.drive.machine.inverter.v_max,
                ).u,
            ),
            "of the limit",
        )
    end
    save_csv(
        "torque_limit",
        [
            n => getindex.(rows, i) for (i, n) in enumerate(
                    (
                        "battery_V",
                        "motor_rpm",
                        "torque_N_m",
                        "power_kW",
                        "i_d_A",
                        "i_q_A",
                        "voltage_use",
                    )
                )
        ],
    )
    inputs = (V_battery = "375, 300 and 280",)
    return save_metrics("torque_limit", "DriveBench", inputs, metrics)
end

function save_map()
    wall = @elapsed map = drive_map()
    rows = [
        (w * 30 / pi, T, map.motor[i, j], map.inverter[i, j]) for
            (j, w) in enumerate(map.speeds) for
            (i, T) in enumerate(map.torques) if !isnan(map.motor[i, j])
    ]
    save_csv(
        "map",
        [
            n => getindex.(rows, i) for (i, n) in
                enumerate(("motor_rpm", "torque_N_m", "motor_loss_W", "inverter_loss_W"))
        ],
    )
    motor_eff =
        [(P = T * n * pi / 30; T > 0 ? P / (P + lm) : 0.0) for (n, T, lm, _) in rows]
    drive_eff =
        [(P = T * n * pi / 30; T > 0 ? P / (P + lm + li) : 0.0) for (n, T, lm, li) in rows]
    best = argmax(motor_eff)
    return save_metrics(
        "map",
        "DriveBench",
        (V_battery = 375.0,),
        Dict(
            "best_motor_efficiency" => metric(100motor_eff[best], "%"),
            "best_motor_efficiency_speed" => metric(rows[best][1], "rpm"),
            "best_motor_efficiency_torque" => metric(rows[best][2], "N.m"),
            "best_drive_efficiency" => metric(100maximum(drive_eff), "%"),
            "cycle_energy_from_map" => metric(cycle_energy(map) / 3600, "Wh"),
            "map_wall_time" => metric(wall, "s")
        ),
    )
end

function save_highway(name, analysis, model)
    r = analysis()
    s, m = r.sol, symbolic_container(r)
    successful_retcode(s) || error("$name did not finish")
    car = m.car
    motor = car.drive.machine.motor
    t = 0:0.5:765
    err = s(t, idxs = m.speed_error).u
    save_csv(
        name,
        [
            "time_s" => t, "speed_km_h" => s(t, idxs = car.v_kmh).u,
            "motor_rpm" => s(t, idxs = motor.w * 30 / pi).u,
            "torque_N_m" => s(t, idxs = motor.tau_em - motor.tau_fe).u,
            "battery_kW" => s(t, idxs = car.battery.P / 1000).u,
            "battery_Wh" => s(t, idxs = car.battery.E / 3600).u,
        ],
    )
    at_end(x) = s(765.0, idxs = x)
    distance = at_end(car.car.body.s) / 1000
    metrics = Dict{String, Any}(
        "distance" => metric(distance, "km"),
        "speed_error_rms" => metric(sqrt(sum(abs2, err) / length(err)), "km/h"),
        "battery_energy" => metric(at_end(car.battery.E) / 3600, "Wh"),
        "consumption" => metric(at_end(car.battery.E) / 3600 / distance, "Wh/km"),
        "energy_error" => metric(energy_error(s, car, 765.0), "%"),
        "max_voltage_command" => metric(maximum(s[car.voltage_use]), "of the limit")
    )
    for (key, x) in (
            ("inverter", car.E_inverter),
            ("copper", car.E_copper),
            ("iron", car.E_iron),
            ("gear", car.E_gear),
            ("drag", car.E_drag),
            ("rolling", car.E_rolling),
        )
        metrics["energy_$key"] = metric(at_end(x) / 3600, "Wh")
    end
    return save_metrics(name, model, (V_battery = 375.0, gear_ratio = 7.94), metrics)
end

function save_sampled(name, V_battery)
    r, c = E.SampledLaunchTransient(; V_battery), E.LaunchTransient(; V_battery)
    a, b = symbolic_container(r).car, symbolic_container(c).car
    t = 0:0.005:12
    difference(x, y) = maximum(abs.(r.sol(t, idxs = x).u .- c.sol(t, idxs = y).u))
    save_csv(
        name,
        [
            "time_s" => t, "speed_km_h" => r.sol(t, idxs = a.v_kmh).u,
            "torque_N_m" => r.sol(t, idxs = a.drive.machine.motor.tau_em).u,
            "torque_continuous_N_m" => c.sol(t, idxs = b.drive.machine.motor.tau_em).u,
        ],
    )
    return save_metrics(
        name,
        "Launch",
        (V_battery = V_battery, gear_ratio = 7.94, digital = true),
        Dict(
            "largest_speed_difference" => metric(difference(a.v_kmh, b.v_kmh), "km/h"),
            "largest_torque_difference" => metric(
                difference(a.drive.machine.motor.tau_em, b.drive.machine.motor.tau_em),
                "N.m",
            ),
            "peak_current" => metric(maximum(r.sol[a.drive.machine.motor.i_s]), "A"),
            "max_voltage_command" => metric(maximum(r.sol[a.voltage_use]), "of the limit")
        ),
    )
end

# Motors with the same 281.7 N·m peak torque. The current limit makes up for the other data.
const MOTORS = [
    "chosen" => (;), "less_flux" => (psi_m = 0.07, i_max = 369.7),
    "more_flux" => (psi_m = 0.09, i_max = 340.7),
    "lower_Ld" => (Ld = 0.2e-3, i_max = 328.6),
    "lower_Lq" => (Lq = 0.5e-3, i_max = 437.8),
    "full_linear_range" => (m_max = 1.0,), "ideal_six_step" => (m_max = 2sqrt(3) / pi,),
]

"""
    save_motors()

Save how the overtaking time depends on the motor data and the usable voltage.
"""
function save_motors()
    metrics = Dict{String, Any}()
    open(joinpath(RUNS, "motors.csv"), "w") do io
        println(io, "case,battery_V,time_80_120_s,peak_torque_N_m,peak_power_kW")
        for (case, change) in MOTORS
            times = map((375.0, 280.0)) do V_battery
                r = E.LaunchMotorChoiceTransient(; V_battery, change...)
                s, car = r.sol, symbolic_container(r).car
                motor = car.drive.machine.motor
                t = 0:0.01:60
                v = s(t, idxs = car.v_kmh).u
                overtake =
                    maximum(v) > 120 ? time_to(t, v, 120) - time_to(t, v, 80) : NaN
                values = (
                    overtake,
                    maximum(s[motor.tau_em]),
                    maximum(s[(motor.tau_em - motor.tau_fe) * motor.w]) / 1000,
                )
                println(
                    io,
                    join(
                        (case, V_battery, (round(x, sigdigits = 5) for x in values)...),
                        ",",
                    ),
                )
                overtake
            end
            metrics["extra_time_$case"] = metric(100 * (times[2] / times[1] - 1), "%")
        end
    end
    save_metrics("motors", "LaunchMotorChoice", (V_battery = "375 and 280",), metrics)
    return print(read(joinpath(RUNS, "motors.csv"), String))
end

"""
    save_changes()

Save the 280 V launch with other motor data, and with a gear below the compared range.
"""
function save_changes()
    changed = last(MOTORS[findfirst(==("lower_Ld") ∘ first, MOTORS)])
    for (name, model, inputs, r) in (
            (
                "launch_280V_lower_Ld",
                "LaunchMotorChoice",
                (V_battery = 280.0, changed...),
                E.LaunchMotorChoiceTransient(; V_battery = 280.0, changed...),
            ),
            (
                "launch_280V_gear5_5",
                "Launch",
                (V_battery = 280.0, gear_ratio = 5.5),
                E.LaunchTransient(V_battery = 280.0, gear_ratio = 5.5),
            ),
        )
        s, car = r.sol, symbolic_container(r).car
        successful_retcode(s) || error("$name did not finish")
        motor = car.drive.machine.motor
        t, shown = 0:0.01:60, 0:0.05:30
        v = s(t, idxs = car.v_kmh).u
        save_csv(
            name,
            [
                "time_s" => shown, "speed_km_h" => s(shown, idxs = car.v_kmh).u,
                "motor_rpm" => s(shown, idxs = motor.w * 30 / pi).u,
                "torque_N_m" => s(shown, idxs = motor.tau_em).u,
            ],
        )
        save_metrics(
            name,
            model,
            inputs,
            Dict(
                "time_0_50" => metric(time_to(t, v, 50), "s"),
                "time_80_120" => metric(time_to(t, v, 120) - time_to(t, v, 80), "s"),
                "peak_torque" => metric(maximum(s[motor.tau_em]), "N.m"),
                "peak_current" => metric(maximum(s[motor.i_s]), "A"),
                "max_voltage_command" =>
                    metric(maximum(s[car.voltage_use]), "of the limit"),
                "energy_error" => metric(energy_error(s, car, s.t[end]), "%"),
                "friction_needed" => metric(maximum(s[car.car.friction_needed]), "")
            ),
        )
    end
    return
end

mkpath(RUNS)
const GROUPS = Dict(
    "launch" => save_launch, "limit" => save_limit, "map" => save_map,
    "sampled" => () -> save_sampled("sampled", 375.0),
    "sampled_280V" => () -> save_sampled("sampled_280V", 280.0),
    "motors" => save_motors, "changes" => save_changes,
    "highway" => () -> save_highway("highway", E.HighwayCycleTransient, "HighwayCycle"),
    "highway_sic" =>
        () ->
    save_highway("highway_sic", E.HighwayCycleSiCTransient, "HighwayCycleSiC")
)
GROUPS[ARGS[1]]()
