"""Collects runs/*.metrics.json in runs/run_record.json and checks the acceptance numbers.

    python3 scripts/run_record.py model_hash [--tests-passed]

The hash identifies the Dyad source that the runs came from. Pass --tests-passed only after every
test group passed on that source. Without it, an earlier pass counts only if the hash is the same.
Needs only the Python standard library. Run every group of scripts/save_runs.jl first.
"""
import datetime, json, pathlib, platform, re, subprocess, sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
RUNS = ROOT / "runs"
HASH = sys.argv[1] if len(sys.argv) > 1 else ""
if not re.fullmatch("[0-9a-f]{64}", HASH):
    sys.exit("The first argument must be the model hash")
LAUNCHES = ["375V_gear7_94", "375V_gear6_5", "375V_gear9_5", "300V_gear7_94", "280V_gear7_94", "280V_gear6_5", "280V_gear9_5"]
ORDER = [f"launch_{n}" for n in LAUNCHES] + ["torque_limit", "map", "highway", "highway_sic", "sampled", "sampled_280V", "motors", "timing_launch", "launch_280V_lower_Ld", "launch_280V_gear5_5"]
# Hand estimates made before any run: run, metric, estimate, tolerance
ESTIMATES = [(f"launch_{n}", metric, value, tolerance)
             for n, times in {"375V_gear7_94": (3.6, 10.7, 8.3, 153), "375V_gear6_5": (4.3, 11.4, None, 187), "375V_gear9_5": (3.2, 10.4, None, 128),
                              "300V_gear7_94": (3.8, None, 10.0, None), "280V_gear7_94": (3.9, None, 11.1, None), "280V_gear9_5": (None, None, 11.4, None)}.items()
             for metric, value, tolerance in zip(("time_0_50", "time_0_100", "time_80_120", "top_speed"), times, (0.05, 0.05, 0.05, 0.01)) if value]
ESTIMATES += [("torque_limit", "peak_torque_375V", 280, 0.02), ("highway", "distance", 16.5, 0.005)]

runs = [json.loads((RUNS / f"{name}.metrics.json").read_text()) for name in ORDER]
metrics = {r["id"]: r["metrics"] for r in runs}
acceptance = []


def check(run, metric, op, limit, value=None):
    value = metrics[run][metric]["value"] if value is None else value
    met = value >= limit if op == ">=" else value <= limit
    acceptance.append({"run": run, "metric": metric, "op": op, "limit": round(limit, 6), "value": value, "met": met})
    print("met    " if met else "NOT MET", run, metric, value, op, round(limit, 6))


for run, metric, value, tolerance in ESTIMATES:
    check(run, metric, ">=", value * (1 - tolerance))
    check(run, metric, "<=", value * (1 + tolerance))
slower = metrics["launch_280V_gear7_94"]["time_80_120"]["value"] / metrics["launch_375V_gear7_94"]["time_80_120"]["value"]
check("launch_280V_gear7_94", "time_80_120_over_375V", ">=", 1.25, round(slower, 4))
check("torque_limit", "power_at_7000rpm_375V", "<=", 80.0)
for run in metrics:
    for metric in metrics[run]:
        if metric.startswith("max_voltage_command"):
            # The references plan with 98 % of the voltage. A drive that runs out of voltage uses 100 %
            check(run, metric, "<=", 0.985)
        if metric == "energy_error":
            check(run, metric, "<=", 1e-4)
        if metric == "peak_shaft_power":
            check(run, metric, "<=", 80.0)
check("highway", "speed_error_rms", "<=", 1.0)
for run in ("sampled", "sampled_280V"):
    check(run, "largest_speed_difference", "<=", 0.01)
# These guard the README table against changes. They were set after the first run
for case, extra in {"chosen": 37, "less_flux": 55, "more_flux": 21, "lower_Ld": 14, "lower_Lq": 42, "full_linear_range": 27, "ideal_six_step": 11}.items():
    check("motors", f"extra_time_{case}", ">=", extra - 1)
    check("motors", f"extra_time_{case}", "<=", extra + 1)
direct, from_map = metrics["highway"]["battery_energy"]["value"], metrics["map"]["cycle_energy_from_map"]["value"]
check("map", "difference_from_direct_percent", "<=", 1.0, round(100 * abs(from_map / direct - 1), 4))
check("map", "best_motor_efficiency", ">=", 97.0)
check("map", "best_motor_efficiency", "<=", 99.0)

models = []
for r in runs:
    component = r.pop("component")
    r["model"] = component.split(".")[-1]
    r["model_hash"] = HASH
    if (RUNS / f"{r['id']}.csv").exists():
        r["csv"] = f"{r['id']}.csv"
    if component not in [m["component"] for m in models]:
        models.append({"id": r["model"], "component": component, "library": ".", "screenshots": []})
old = json.loads((RUNS / "run_record.json").read_text()) if (RUNS / "run_record.json").exists() else {}
tests = old.get("tests", {})
if "--tests-passed" in sys.argv:
    tests = {"passed": True, "groups": ["Launch", "Cycle", "Limits", "Map"], "log": "runs/tests.log", "model_hash": HASH}
elif tests.get("model_hash") != HASH:
    tests = {"passed": False, "note": "the model changed after the last test run"}
kernel = re.search(r'kernel = "(.*?)"', (ROOT / "Project.toml").read_text()).group(1)
library = ROOT.parent / "ElectricDriveComponents"
git = lambda *a: subprocess.run(["git", "-C", str(library), *a], capture_output=True, text=True, check=True).stdout.strip()
if git("status", "--porcelain"):
    print("WARNING: ElectricDriveComponents has changes that aren't committed")
record = {"dyad_version": kernel, "library_commit": git("rev-parse", "HEAD"), "library_clean": not git("status", "--porcelain"), "platform": platform.system(), "date": datetime.date.today().isoformat(),
          "tests": tests, "acceptance": acceptance, "runs": runs, "models": models}
for m in models:
    m["screenshots"] = next((o["screenshots"] for o in old.get("models", []) if o["id"] == m["id"]), [])
(RUNS / "run_record.json").write_text(json.dumps(record, indent=1) + "\n")
print("Now run scripts/deck_data.py, which adds the data that only the deck needs")
