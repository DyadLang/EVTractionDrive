# EVTractionDrive

An electric car's drive from battery to road, in [Dyad](https://juliahub.com/products/dyad). It answers one design question: **why does an electric car lose overtaking power on a low battery, and can a different gear fix it?** The torque limits come from the motor and inverter equations, not from a fixed table.

![Car speed, voltage use and motor currents for three battery voltages](media/low_battery.svg)

| Battery voltage, gear 7.94 | 0–50 km/h | 0–100 km/h | 80–120 km/h | Shaft power at 7000 rpm |
|---|---|---|---|---|
| 375 V | 3.64 s | 10.79 s | 8.35 s | 79.6 kW |
| 300 V | 3.84 s | 12.29 s | 10.36 s | 66.8 kW |
| 280 V | **3.94 s** | 13.17 s | **11.45 s** | 61.7 kW |

With this motor at 280 V, the car leaves the lights almost as fast, but overtaking takes 37 % longer. At low speed the current limit sets the torque, and that doesn't depend on the battery. At high speed the motor's own voltage uses up what the battery offers. The drive then spends current on weakening the magnet field instead of making torque. The voltage limit starts at 34 km/h with 375 V, and at 26 km/h with 280 V.

**Another gear doesn't fix it.** From 5.5 to 9.5, the overtaking time at 280 V changes by about 1.1 s, and 3.1 s were lost. The lowest ratio is best, at 10.75 s, but then the car needs 5.17 s to reach 50 km/h.

| Gear ratio | 0–50 km/h, 375 V | 0–100 km/h, 375 V | Top speed, 375 V | 0–50 km/h, 280 V | 80–120 km/h, 280 V | Tyre friction needed |
|---|---|---|---|---|---|---|
| 6.5 | 4.32 s | 11.43 s | 187 km/h | 4.51 s | 11.05 s | 0.68 |
| 7.94 | 3.64 s | 10.79 s | 153 km/h | 3.94 s | 11.45 s | 0.83 |
| 9.5 | 3.23 s | 10.45 s | 128 km/h | 3.60 s | 11.82 s | 0.98 |

At 375 V, top speed is where the motor reaches 10,390 rpm. At 280 V, the 6.5 gear runs out of power earlier, at 168 km/h. The model has no tyre slip. A dry road gives a friction coefficient of about 0.9, so with the 9.5 gear a real front-driven car would spin its wheels, and its launch would be slower than shown.

### The size of the effect depends on the motor

Public ratings give the torque and power of a motor, but not its flux and inductances. These motors all reach 280 N·m and 80 kW at 375 V:

| Motor or inverter | Extra overtaking time at 280 V |
|---|---|
| **This model** | **37 %** |
| Magnet flux 0.07 Wb instead of 0.08 | 55 % |
| Magnet flux 0.09 Wb | 21 % |
| d-axis inductance 0.20 mH instead of 0.30 | 14 % |
| q-axis inductance 0.50 mH instead of 0.70 | 42 % |
| Inverter uses the full linear range instead of 95 % | 27 % |
| Ideal six-step operation | 11 % |

So 37 % isn't a value for electric cars in general. Use your own motor data in `MotorChoiceTransient`. The result tables come from `runs/run_record.json`. Other figures in the text are hand calculations.

## The model

![Diagram of the electric car](media/car_diagram.svg)

`ElectricCar` connects these parts:

- `Battery`: constant voltage, with an energy meter.
- `TractionDrive`: interior permanent-magnet motor in d/q coordinates, averaged inverter with losses, current control, and current references. It extends `PMSMDrive` from [ElectricDriveComponents](https://github.com/DyadLang/ElectricDriveComponents) with this car's motor data.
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
MotorChoiceTransient(V_battery = 280, psi_m = 0.09, i_max = 340.7)  # another motor
```

Useful ranges are 280 to 400 V and gear ratios from 5.5 to 9.5. Above 375 V almost nothing changes, because the 80 kW limit already sets the power.

In an open Julia session, you can change the voltage and the gear ratio and run again quickly. On a shared Linux server, the first launch took 12 s and each later one 0.4 s or less. The efficiency map, 21 torque sweeps, took 250 s. These times don't include loading the package.

[by-hand.md](by-hand.md) builds the launch from a blank model.

## Highway energy

![Efficiency map with the highway operating points](media/efficiency_map.svg)

On the EPA highway cycle, the car covers 16.51 km and takes 1,762 Wh from the battery, or 107 Wh/km. This is drive energy only. Pumps, electronics and cabin heating aren't in the model, and 300 W of them would add 64 Wh. The speed error is 0.10 km/h RMS. Most of the cycle runs at light load, below the most efficient area of the map.

| Where the energy goes | IGBT inverter | SiC inverter |
|---|---|---|
| Air drag | 940 Wh | 940 Wh |
| Rolling resistance | 668 Wh | 668 Wh |
| Gear | 64 Wh | 64 Wh |
| Motor iron | 58 Wh | 58 Wh |
| Inverter | **23 Wh** | **4 Wh** |
| Motor windings | 9 Wh | 9 Wh |
| **From the battery** | **1,762 Wh** | **1,743 Wh** |

With placeholder device data, silicon carbide cuts the inverter loss by 82 %, but the car uses only 1.1 % less energy. The swap is one line in `dyad/electric_car.dyad`:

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
| Energy balance | The model's own losses add up within 10⁻⁶ % |
| Current control sampled at 5 kHz | Same launch within 0.01 km/h over 12 s, at 375 V and 280 V. Peak current 355.1 A |

The checks above use the same motor equations as the model, solved in other ways. They check the implementation, not a real car. The only outside data are the published ratings:

| Public benchmark, 2012 Nissan LEAF | This model | |
|---|---|---|
| 280 N·m, 80 kW, 10,390 rpm | 281.7 N·m, 79.9 kW, 10,390 rpm | Motor data were **chosen** to give this |
| 64 mph at 7,000 rpm | 64 mph | The wheel radius was **chosen** to give this |
| Combined motor and inverter efficiency above 96 % | Best value 97.6 % | The assumed losses are probably too low |
| Motor efficiency above 97 % from 5,000 to 9,000 rpm | Best value at each speed is 97.7–98.5 % | Depends on the assumed iron loss, so this is only a plausibility check |

## Left out

PWM ripple, overmodulation, magnetic saturation, motor and inverter heating, tyre slip, friction brakes, auxiliary loads and battery behaviour. These matter most:

- **Battery.** 280 V is the voltage at the terminals under load, and it stays constant. A real battery's voltage drops as it delivers more current, about 230 A here at 280 V. A battery controller may also limit the power at low charge. Both would make overtaking slower still.
- **Saturation** would lower the torque at high current, so the launch figures are optimistic. The map is an early estimate, not a replacement for a detailed motor map.
- **Inverter faults.** The motor's line-to-line voltage passes the battery voltage at 95 km/h with 375 V, and at 71 km/h with 280 V. At top speed it peaks at 603 V. If the inverter shuts down above those speeds, the motor feeds current back into the battery. The chosen magnet flux causes this, and a real drive needs protection for it.
- **Controller delay.** The model assumes that the inverter angle is corrected perfectly for the 5 kHz sampling delay. At top speed there are only about 7 samples per electrical period.

## Parameters

| Parameter | Value | Basis |
|---|---|---|
| Ratings | 280 N·m, 80 kW, 10,390 rpm, 8 poles | Public benchmark |
| Gear ratio | 7.94, compared with 5.5, 6.5 and 9.5 | Public for 7.94, design choice for the others |
| Battery | 375 V, compared with 300 V and 280 V | Public for 375 V, design choice for the others |
| Motor | 12 mΩ, 0.30 mH (d), 0.70 mH (q), 0.08 Wb, 355 A peak | Design choice that reaches the public ratings |
| Usable voltage | 95 % of the linear modulation range, and the current references plan with 98 % of that | Design choice, see the table above |
| Gear efficiency | 97 % | Design choice |
| Car | 1650 kg, drag area 0.66 m², rolling resistance 0.009, wheel radius 0.31 m, half of the weight on the driven axle | Design choice, typical compact car |
| Rotating inertia | Rotor 0.05 kg·m², four wheels 4 kg·m² | Design choice |
| Inverter loss, IGBT | 0.85 V + 1.6 mΩ, 0.10 mJ/A at 400 V, 5 kHz | Placeholder, not from a datasheet |
| Inverter loss, SiC | 2.5 mΩ, 0.03 mJ/A at 400 V, 5 kHz | Placeholder, not from a datasheet |
| Iron loss | 60 W and 120 W at 4,200 rpm, rising with speed and with speed squared | Placeholder |
| Driver | 300 N·m per m/s, 2 s integral time | Tuned to follow the cycle |

Replace the placeholders with datasheet values before you use the loss results for a design.

## Tests and saved runs

`TEST_GROUP=Launch`, `Cycle`, `Limits` or `Map` selects one group of tests, and the groups can run at the same time. `scripts/save_runs.jl` saves the runs, `scripts/run_record.py` checks them against the acceptance numbers, and `scripts/plot_runs.py` draws the figures.

## References

- T. Burress, *Benchmarking State-of-the-Art Technologies*, Oak Ridge National Laboratory, 2013, [APE006](https://www.energy.gov/sites/prod/files/2014/03/f13/ape006_burress_2013_o.pdf). Ratings, gear ratio, test conditions and motor efficiency.
- U.S. EPA, [Highway Fuel Economy Test data](https://www.epa.gov/sites/default/files/2015-10/hwycol.txt), a U.S. government publication. `assets/data/highway_cycle.csv` holds the same speeds converted to m/s.

## Slides

`deck/deck.html` opens in a browser and works offline. `deck/deck.pdf` is a copy. After `scripts/run_record.py`, run `scripts/deck_data.py` to add the separate calculation on the proof slide.
