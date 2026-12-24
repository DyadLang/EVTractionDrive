# EVTractionDrive

An electric car's drive from battery to road, in [Dyad](https://juliahub.com/products/dyad). It answers one design question: **why does an electric car lose overtaking power on a low battery, and can a different gear fix it?** The torque limits come from the motor and inverter equations, not from a fixed table.

![Car speed, voltage use and motor currents for three battery voltages](media/low_battery.svg)

| Battery voltage, gear 7.94 | 0–50 km/h | 80–120 km/h | Shaft power at 7000 rpm |
|---|---|---|---|
| 375 V | 3.64 s | 8.35 s | 79.6 kW |
| 300 V | 3.84 s | 10.36 s | 66.8 kW |
| 280 V | **3.94 s** | **11.45 s** | 61.7 kW |

At 280 V the car leaves the lights almost as fast, but overtaking takes 37 % longer. At low speed the current limit sets the torque, and that doesn't depend on the battery. At high speed the motor's own voltage uses up what the battery offers. The drive then spends current on weakening the magnet field instead of making torque.

**A shorter gear doesn't fix it.** At 280 V, a ratio of 9.5 needs 11.82 s from 80 to 120 km/h.

| Gear ratio, 375 V | 0–50 km/h | 0–100 km/h | Top speed |
|---|---|---|---|
| 6.5 | 4.32 s | 11.43 s | 187 km/h |
| 7.94 | 3.64 s | 10.79 s | 153 km/h |
| 9.5 | 3.23 s | 10.45 s | 128 km/h |

Top speed is where the motor reaches 10,390 rpm. All numbers come from `runs/run_record.json`.

## The model

![Diagram of the electric car](media/car_diagram.svg)

`ElectricCar` connects these parts:

- `Battery`: constant voltage, with an energy meter.
- `TractionDrive`: interior permanent-magnet motor in d/q coordinates, averaged inverter with losses, current control, and current references. It is `PMSMDrive` from [ElectricDriveComponents](https://github.com/DyadLang/ElectricDriveComponents) with this car's motor data.
- `LossyGear`, also from that library: one reduction gear, 97 % efficient in both directions.
- `CarBody`: wheels, mass, air drag and rolling resistance.
- `SpeedLimiter`: fades out the torque at the motor's top speed.

The current references give the least current for each torque request, inside the current, voltage and power limits.

![Largest torque and power against motor speed](media/torque_limit.svg)

## Run it

ElectricDriveComponents isn't registered yet. Keep a copy of it next to this folder. You need Dyad 3.6.0 and the add-on `DiscreteComponents`.

```julia
using EVTractionDrive
LaunchTransient()                       # full throttle, 375 V, gear 7.94
LaunchTransient(V_battery = 280)        # low battery
LaunchTransient(gear_ratio = 9.5)       # another gear
TorqueLimitTransient(V_battery = 280)   # torque limit on the bench
HighwayTransient()                      # EPA highway cycle
```

Voltage and gear ratio change without compiling again. On a shared Linux server, the first launch took 10 s and each later one 0.5 s or less. The efficiency map, 21 torque sweeps, took 240 s. These times don't include loading the package.

[by-hand.md](by-hand.md) builds the launch from a blank model.

## Highway energy

![Efficiency map with the highway operating points](media/efficiency_map.svg)

On the EPA highway cycle, the car covers 16.51 km and takes 1,762 Wh from the battery, or 106.7 Wh/km. The speed error is 0.10 km/h RMS. Most of the cycle runs at light load, below the most efficient area of the map.

| Where the energy goes | IGBT inverter | SiC inverter |
|---|---|---|
| Air drag | 939.6 Wh | 939.6 Wh |
| Rolling resistance | 668.0 Wh | 668.0 Wh |
| Gear | 63.7 Wh | 63.7 Wh |
| Motor iron | 58.0 Wh | 58.0 Wh |
| Inverter | **23.2 Wh** | **4.3 Wh** |
| Motor windings | 9.2 Wh | 9.2 Wh |
| **From the battery** | **1,761.7 Wh** | **1,742.7 Wh** |

Silicon carbide cuts the inverter loss by 82 %, but the car uses only 1.1 % less energy. The swap is one line in `dyad/electric_car.dyad`:

```dyad
extends HighwayCycle(inverter_loss = ElectricDriveComponents.InverterLossModel.SiC())
```

The motor does all the braking and returns the energy to the battery. A real car also uses its friction brakes, so it would use more.

## What was checked

| Result | Checked against |
|---|---|
| Launch, overtaking and top speed | Hand estimates made before any run: times within 5 %, top speeds within 1 % |
| Peak torque 281.7 N·m at 355 A | Hand calculation: 281.7 N·m |
| Torque limit at three voltages | Search over all currents: within 2 % |
| Current references | Search for the least current: within 2 %, below and above the speed where field weakening starts |
| Highway energy | Backwards calculation from the map and the published speeds: 1,761.3 Wh, 0.02 % less |
| Energy balance | Closes within 10⁻⁶ % |
| Current control sampled at 5 kHz | Same launch within 0.01 km/h over 3 s. Peak current 355.1 A |

The checks above use the same motor equations as the model, solved in other ways. They check the implementation, not a real car. The only outside data are the published ratings:

| Public benchmark, 2012 Nissan LEAF | This model | |
|---|---|---|
| 280 N·m, 80 kW, 10,390 rpm | 281.7 N·m, 79.9 kW, 10,390 rpm | Motor data were **chosen** to give this |
| 64 mph at 7,000 rpm | 64 mph | The wheel radius was **chosen** to give this |
| Motor efficiency above 97 % from 5,000 to 9,000 rpm | Best value at each speed is 97.7–98.5 % | Depends on the assumed iron loss, so this is only a plausibility check |

## Left out

PWM ripple, magnetic saturation, motor and inverter heating, battery voltage drop under load, tyre slip and inverter faults at high speed. Three of these matter most:

- **Saturation** would lower the torque at high current, so the launch figures are optimistic. The map is an early estimate, not a replacement for a detailed motor map.
- **Battery voltage drop** would make the loss of power larger while the car accelerates. Here the voltage stays constant.
- **Inverter faults:** at top speed the motor's own voltage is above the battery voltage. A real drive needs protection for that case.

## Parameters

| Parameter | Value | Basis |
|---|---|---|
| Ratings | 280 N·m, 80 kW, 10,390 rpm, 8 poles | Public benchmark |
| Gear ratio | 7.94, compared with 6.5 and 9.5 | Public for 7.94, design choice for the others |
| Battery | 375 V, compared with 300 V and 280 V | Public for 375 V, design choice for the others |
| Motor | 12 mΩ, 0.30 mH (d), 0.70 mH (q), 0.08 Wb, 355 A peak | Design choice that reaches the public ratings |
| Car | 1650 kg, drag area 0.66 m², rolling resistance 0.009, wheel radius 0.31 m | Design choice, typical compact car |
| Rotating inertia | Rotor 0.05 kg·m², four wheels 4 kg·m² | Design choice |
| Inverter loss, IGBT | 0.85 V + 1.6 mΩ, 0.10 mJ/A at 400 V, 5 kHz | Placeholder, not from a datasheet |
| Inverter loss, SiC | 2.5 mΩ, 0.03 mJ/A at 400 V, 5 kHz | Placeholder, not from a datasheet |
| Iron loss | 60 W and 120 W at 4,200 rpm, rising with speed and with speed squared | Placeholder |
| Driver | 300 N·m per m/s, 2 s integral time | Tuned to follow the cycle |

Replace the placeholders with datasheet values before you use the loss results for a design.

## Tests and saved runs

`TEST_GROUP=Launch`, `Cycle`, `Limits`, `Map` or `Generated` selects one group of tests, and the groups can run at the same time. `scripts/save_runs.jl` saves the runs, `scripts/run_record.py` checks them against the acceptance numbers, and `scripts/plot_runs.py` draws the figures.

## References

- T. Burress, *Benchmarking State-of-the-Art Technologies*, Oak Ridge National Laboratory, 2013, [APE006](https://www.energy.gov/sites/prod/files/2014/03/f13/ape006_burress_2013_o.pdf). Ratings, gear ratio, test conditions and motor efficiency.
- U.S. EPA, [Highway Fuel Economy Test data](https://www.epa.gov/sites/default/files/2015-10/hwycol.txt), a U.S. government publication. `assets/data/highway_cycle.csv` holds the same speeds converted to m/s.
