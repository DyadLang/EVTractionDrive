"""Draws the figures in media/ from the saved runs. Needs matplotlib.

    python3 scripts/plot_runs.py
"""
import csv, math, pathlib
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap

ROOT = pathlib.Path(__file__).resolve().parent.parent
INK, GREY = "#050033", "#5F6072"
VOLTS = {375: ("#372CD5", "-"), 300: ("#009688", "-."), 280: ("#D9480F", "--")}
plt.rcParams.update({"font.size": 10, "svg.hashsalt": "runs", "axes.spines.top": False, "axes.spines.right": False,
                     "text.color": INK, "axes.labelcolor": INK, "axes.axisbelow": True})


def read(name):
    with open(ROOT / "runs" / f"{name}.csv") as f:
        rows = [{k: float(v) for k, v in r.items()} for r in csv.DictReader(f)]
    return {k: [r[k] for r in rows] for k in rows[0]}


def save(fig, name):
    fig.tight_layout()
    fig.savefig(ROOT / "media" / name, metadata={"Date": None})


# Low battery: speed, voltage use and currents against time
fig, axes = plt.subplots(4, 1, figsize=(8, 9), sharex=True)
PANELS = [("speed_km_h", "Car speed (km/h)", (0, 160)), ("voltage_use", "Voltage use (–)", (0, 1.1)),
          ("i_d_A", "d-axis current (A)", (-370, 20)), ("i_q_A", "q-axis current (A)", (0, 320))]
for volts, (color, style) in VOLTS.items():
    run = read(f"launch_{volts}V_gear7_94")
    for ax, (key, _, _) in zip(axes, PANELS):
        ax.plot(run["time_s"], run[key], color=color, ls=style, lw=2, label=f"{volts} V")
for ax, (_, title, limits) in zip(axes, PANELS):
    ax.set_title(title, loc="left", fontsize=10)
    ax.set_ylim(*limits)
    ax.grid(alpha=0.25)
for speed in (80, 120):
    axes[0].axhline(speed, color=GREY, lw=1, ls=":")
axes[0].text(19.8, 100, "overtaking: 80 to 120", ha="right", va="center", color=GREY)
axes[0].legend(ncols=3, loc="lower right", bbox_to_anchor=(1, 1.0), frameon=False)
axes[-1].set_xlabel("Time (s)")
axes[-1].set_xlim(0, 20)
fig.suptitle("Vehicle at full throttle with three battery voltages", x=0.01, ha="left", fontsize=12, fontweight="bold")
save(fig, "low_battery.svg")

# Torque limit
limit = read("torque_limit")
fig, axes = plt.subplots(1, 2, figsize=(9, 3.8))
for volts, (color, style) in VOLTS.items():
    pick = [i for i, v in enumerate(limit["battery_V"]) if v == volts]
    rpm = [limit["motor_rpm"][i] / 1000 for i in pick]
    axes[0].plot(rpm, [limit["torque_N_m"][i] for i in pick], color=color, ls=style, lw=2, label=f"{volts} V")
    axes[1].plot(rpm, [limit["power_kW"][i] for i in pick], color=color, ls=style, lw=2, label=f"{volts} V")
for ax, title, top in zip(axes, ("Largest shaft torque (N·m)", "Largest shaft power (kW)"), (300, 90)):
    ax.set_title(title, loc="left", fontsize=10)
    ax.set_xlabel("Motor speed (1000 rpm)")
    ax.set_ylim(0, top)
    ax.set_xlim(0, 10.5)
    ax.grid(alpha=0.25)
axes[0].legend(frameon=False)
fig.suptitle("Torque and power limits of the drive", x=0.01, ha="left", fontsize=12, fontweight="bold")
save(fig, "torque_limit.svg")

# Efficiency map with the highway points, torque in both directions
table, highway = read("map"), read("highway")
speeds, torques = sorted(set(table["motor_rpm"])), sorted(set(table["torque_N_m"]))
efficiency = [[math.nan] * len(speeds) for _ in torques]
for rpm, torque, motor, inverter in zip(*table.values()):
    power = torque * rpm * math.pi / 30
    loss = motor + inverter
    value = power / (power + loss) if power > 0 else (power + loss) / power if power + loss < 0 else 0
    efficiency[torques.index(torque)][speeds.index(rpm)] = 100 * value
fig, ax = plt.subplots(figsize=(8, 5.2))
LEVELS = [0, 80, 85, 90, 92, 94, 95, 96, 97, 98]
COLORS = LinearSegmentedColormap.from_list("purple", ["#F0F4FF", "#9FADED", "#372CD5"])
x = [s / 1000 for s in speeds]
filled = ax.contourf(x, torques, efficiency, levels=LEVELS, colors=[COLORS(i / 8) for i in range(9)])
lines = ax.contour(x, torques, efficiency, levels=[90, 95, 97], colors="white", linewidths=0.8)
bar = fig.colorbar(filled, ax=ax, ticks=LEVELS, spacing="uniform")
bar.set_label("Efficiency of motor and inverter (%)")
ax.scatter([r / 1000 for r in highway["motor_rpm"][::4]], highway["torque_N_m"][::4], s=12, color="#D9480F",
           edgecolors="white", linewidths=0.4, label="EPA highway cycle, every 2 s", zorder=3)
ax.axhline(0, color=GREY, lw=0.8)
ax.set_xlabel("Motor speed (1000 rpm)")
ax.set_title("Shaft torque (N·m), negative while braking", loc="left", fontsize=10)
ax.legend(loc="lower right", bbox_to_anchor=(1, 1.0), frameon=False)
fig.suptitle("Efficiency map with the highway operating points", x=0.01, ha="left", fontsize=12, fontweight="bold")
save(fig, "efficiency_map.svg")
