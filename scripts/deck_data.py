"""Adds the data that only the deck needs to runs/run_record.json. Run it after run_record.py.

It searches all d/q currents for the largest torque at each motor speed, without Dyad, and compares
it with the torque in the saved full-throttle launches. The search shares the motor equations with the
model, so it checks the implementation. Needs only the Python standard library.
"""
import csv, json, math, pathlib

RUNS = pathlib.Path(__file__).resolve().parent.parent / "runs"
p, Rs, Ld, Lq, psi, i_max, P_max = 4, 0.012, 0.30e-3, 0.70e-3, 0.08, 355, 80e3


def largest_torque(rpm, V):
    w = rpm * math.pi / 30
    we, v_max, best = p * w, 0.98 * 0.95 * V / math.sqrt(3), 0.0
    for i_d in range(-i_max, 1):
        for i_q in range(int(math.sqrt(i_max**2 - i_d**2)) + 1):
            torque = 1.5 * p * (psi * i_q + (Ld - Lq) * i_d * i_q)
            if torque > best and torque * w <= P_max and math.hypot(Rs * i_d - we * Lq * i_q, Rs * i_q + we * (Ld * i_d + psi)) <= v_max:
                best = torque
    return best


record = json.loads((RUNS / "run_record.json").read_text())
runs = [r for r in record["runs"] if r["id"] != "torque_search"]
lines, worst = ["battery_V,motor_rpm,torque_N_m"], 0.0
for V in (375, 280):
    launch = [(float(r["motor_rpm"]), float(r["torque_N_m"])) for r in csv.DictReader((RUNS / f"launch_{V}V_gear7_94.csv").open())]
    for rpm in range(1000, 10000, 1000):
        i = next(i for i, (n, _) in enumerate(launch) if n >= rpm)
        (n0, t0), (n1, t1) = launch[i - 1], launch[i]
        dyad, search = t0 + (t1 - t0) * (rpm - n0) / (n1 - n0), largest_torque(rpm, V)
        worst = max(worst, abs(dyad / search - 1) * 100)
        lines.append(f"{V},{rpm},{search:.3f}")
(RUNS / "torque_search.csv").write_text("\n".join(lines) + "\n")
runs.append({"id": "torque_search", "csv": "torque_search.csv", "kind": "reference", "inputs": {"V_battery": "375 and 280"},
             "metrics": {"largest_difference_percent": {"value": worst, "unit": "%"}}})
record["runs"] = runs
(RUNS / "run_record.json").write_text(json.dumps(record, indent=1, ensure_ascii=False) + "\n")
print("Largest difference from the search:", round(worst, 3), "%")
