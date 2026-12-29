# EVTractionDriveDemo

<!-- story:start sources=ba095dcedbbc body=7bc61f52b0d9 - generated from deck/deck.json; edit that and build the deck again -->
**Effect of Battery Voltage on Electric Vehicle Acceleration.** System simulation of the battery, traction drive, gear and vehicle body.

## Problem

The battery voltage of an electric vehicle decreases during discharge and under load. At a low battery voltage, the motor reaches the voltage limit at a lower speed. Above that speed, the available torque decreases.

`v_d² + v_q² ≤ (m_max V_bat / √3)²`

Motor voltages v_d and v_q increase with speed. V_bat is the battery voltage and m_max the modulation limit.

**Significance**

- **The voltage limit changes the available power.** At 375 V, the 80 kW power limit sets the torque at high speed. At 280 V, the voltage limit sets a lower torque.
- **A torque table applies to one battery voltage.** A different voltage or a different motor requires a new table.
- **The gear ratio has two opposite effects.** A higher ratio increases the wheel torque. It also increases the motor speed at each vehicle speed.

**Requirement:** Determine the increase in the 80 to 120 km/h time from 375 V to 280 V, and if a different gear ratio removes the increase.

## Model and analyses

**Vehicle.** A battery, a traction drive, a single-speed gear and a vehicle body. The drive contains the inverter, the motor and the current control.

![The electric vehicle model](media/diagrams/ElectricCar.png)

**Full throttle.** A full-throttle command applied to the vehicle. This version accepts different motor and inverter data.

![The full-throttle test](media/diagrams/LaunchMotorChoice.png)

**Highway cycle.** A driver model follows the EPA highway cycle with the same vehicle.

![The highway cycle test](media/diagrams/HighwayCycle.png)

**SiC inverter.** The highway cycle with silicon carbide (SiC) inverter data. One line of source code is different.

![The highway cycle test with a silicon carbide inverter](media/diagrams/HighwayCycleSiC.png)

1. **Full-throttle acceleration:** Transient simulation at battery voltages of 375 V and 280 V.
2. **Gear ratio comparison:** Ratios of 5.5, 6.5, 7.94 and 9.5 at 280 V.
3. **Sensitivity to motor and inverter data:** Seven data sets at both battery voltages.
4. **Highway cycle energy:** Comparison of IGBT and SiC inverters.

## Live demonstration

Paste this request into the Dyad Agent:

> In EVTractionDriveDemo, run LaunchMotorChoiceTransient with V_battery = 280. Run it again with Ld = 0.20e-3 and i_max = 328.6 added. For each run, report the time from 80 to 120 km/h from car.v_kmh. Plot the two speeds.

**Before.** Original motor.

**After.** Less d-axis inductance, same peak torque.

## Verification

Comparison with published ratings of an electric car.

| Result | Value |
|---|---|
| Peak torque (published: 280 N·m) | 282 N·m |
| Peak power (published: 80 kW) | 79.9 kW |

**Reference:** Public benchmark of a 2012 electric car, Oak Ridge National Laboratory.

**Limits:** We selected the motor data to give the published torque and power. The device losses are assumptions. No road test data. The model has constant battery voltage and no magnetic saturation.

## Conclusion

**At 280 V, the 80 to 120 km/h time increases by 37 %. No tested gear ratio removes the increase.**

| Result | Value |
|---|---|
| 80 to 120 km/h at 375 V | 8.35 s |
| 80 to 120 km/h at 280 V | 11.45 s |
| Shortest time at 280 V with the four gear ratios | 10.75 s |

At a low battery voltage, the motor voltage limit decreases the vehicle acceleration. The motor data have a larger effect than the gear ratio: a motor with less d-axis inductance needs 9.56 s. For seven sets of motor and inverter data, the increase is 11 % to 55 %.
<!-- story:end -->

## Detailed results

![Car speed, voltage use and motor currents for three battery voltages](media/low_battery.svg)

| Battery voltage, gear 7.94 | 0–50 km/h | 0–100 km/h | 80–120 km/h | Shaft power at 7000 rpm |
|---|---|---|---|---|
| 375 V | 3.64 s | 10.79 s | 8.35 s | 79.6 kW |
| 300 V | 3.84 s | 12.29 s | 10.36 s | 66.8 kW |
| 280 V | **3.94 s** | 13.17 s | **11.45 s** | 61.7 kW |

At 280 V, the car leaves the lights almost as fast as at 375 V. At low speed the current
limit sets the torque, and that doesn't depend on the battery. At high speed the motor's own
voltage uses up what the battery offers. The drive then spends current on weakening the
magnet field instead of making torque. The voltage limit starts at 34 km/h with 375 V, and
at 26 km/h with 280 V.

**Gear ratio.** From 5.5 to 9.5, the overtaking time at 280 V changes by about 1.1 s, and
3.1 s were lost. The lowest ratio is best for overtaking, but then the car needs 5.17 s to
reach 50 km/h.

| Gear ratio | 0–50 km/h, 375 V | 0–100 km/h, 375 V | Top speed, 375 V | 0–50 km/h, 280 V | 80–120 km/h, 280 V | Tire friction needed |
|---|---|---|---|---|---|---|
| 6.5 | 4.32 s | 11.43 s | 187 km/h | 4.51 s | 11.05 s | 0.68 |
| 7.94 | 3.64 s | 10.79 s | 153 km/h | 3.94 s | 11.45 s | 0.83 |
| 9.5 | 3.23 s | 10.45 s | 128 km/h | 3.60 s | 11.82 s | 0.98 |

At 375 V, top speed is where the motor reaches 10,390 rpm. At 280 V, the 6.5 gear runs out
of power earlier, at 168 km/h. The model has no tire slip. A dry road gives a friction
coefficient of about 0.9, so with the 9.5 gear a real front-driven car would spin its
wheels, and its launch would be slower than shown.

### The size of the effect depends on the motor

Public ratings give the torque and power of a motor, but not its flux and inductances. These
motors all reach 280 N·m and 80 kW at 375 V:

| Motor or inverter | Extra overtaking time at 280 V |
|---|---|
| **This model** | **37 %** |
| Magnet flux 0.07 Wb instead of 0.08 | 55 % |
| Magnet flux 0.09 Wb | 21 % |
| d-axis inductance 0.20 mH instead of 0.30 | 14 % |
| q-axis inductance 0.50 mH instead of 0.70 | 42 % |
| Inverter uses the full linear range instead of 95 % | 27 % |
| Ideal six-step operation | 11 % |

So 37 % isn't a value for electric cars in general. Use your own motor data in
`LaunchMotorChoiceTransient`. The result tables come from `runs/run_record.json`. Other
figures in the text are hand calculations.

## Parts of the model

`ElectricCar` connects these parts:

- `Battery`: constant voltage, with an energy meter.
- `TractionDrive`: interior permanent-magnet motor in d/q coordinates, averaged inverter
  with losses, current control, and current references. It extends `PMSMDrive` from
  [ElectricDriveDemoComponents](https://github.com/DyadLang/ElectricDriveDemoComponents) with this
  car's motor data.
- `LossyGear`, also from that library: one reduction gear, 97 % efficient in both
  directions.
- `CarBody`: wheels, mass, air drag and rolling resistance.
- `SpeedLimiter`: fades out the torque at the motor's top speed.

The current references give the least current for each torque request, inside the current,
voltage and power limits.

![Largest torque and power against motor speed](media/torque_limit.svg)

## Run it

You need Dyad 3.6.0. `Pkg.instantiate()` installs the libraries from the JuliaHub package
server, including the add-on `DiscreteComponents`.

```julia
using EVTractionDriveDemo.Examples
LaunchTransient()                       # full throttle, 375 V, gear 7.94
LaunchTransient(V_battery = 280)        # low battery
LaunchTransient(gear_ratio = 9.5)       # another gear
DriveBenchTorqueLimitTransient(V_battery = 280)   # torque limit on the bench
HighwayCycleTransient()                 # EPA highway cycle
LaunchMotorChoiceTransient(V_battery = 280, psi_m = 0.09, i_max = 340.7)  # another motor
```

Useful ranges are 280 to 400 V and gear ratios from 5.5 to 9.5. Above 375 V almost nothing
changes, because the 80 kW limit already sets the power.

In an open Julia session, you can change the voltage and the gear ratio and run again
quickly. On a shared Linux server, the first launch took 7 s and each later one 0.4 s. The
efficiency map, 21 torque sweeps, took 150 s. These times don't include loading the package.

## Highway energy

![Efficiency map with the highway operating points](media/efficiency_map.svg)

On the EPA highway cycle, the car covers 16.51 km and takes 1,762 Wh from the battery, or
107 Wh/km. This is drive energy only. Pumps, electronics and cabin heating aren't in the
model, and 300 W of them would add 64 Wh. The speed error is 0.10 km/h RMS. Most of the
cycle runs at light load, below the most efficient area of the map.

| Where the energy goes | IGBT inverter | SiC inverter |
|---|---|---|
| Air drag | 940 Wh | 940 Wh |
| Rolling resistance | 668 Wh | 668 Wh |
| Gear | 64 Wh | 64 Wh |
| Motor iron | 58 Wh | 58 Wh |
| Inverter | **23 Wh** | **4 Wh** |
| Motor windings | 9 Wh | 9 Wh |
| **From the battery** | **1,762 Wh** | **1,743 Wh** |

With placeholder device data, silicon carbide cuts the inverter loss by 82 %, but the car
uses only 1.1 % less energy. The swap is one line in `dyad/Examples/HighwayCycleSiC.dyad`:

```dyad
extends HighwayCycle(inverter_loss = ElectricDriveDemoComponents.Components.InverterLossModel.SiC(R_on = 2.5e-3, E_sw = 3.0e-5, V_ref = 400.0, f_sw = 5000.0))
```

The motor does all the braking and returns the energy to the battery. A real car also uses
its friction brakes, so it would use more.

## Comparison with published data

| Public benchmark, 2012 Nissan LEAF | This model | |
|---|---|---|
| 10,390 rpm | 10,390 rpm | Motor data were **chosen** to give this |
| 64 mph at 7,000 rpm | 64 mph | The wheel radius was **chosen** to give this |
| Combined motor and inverter efficiency above 96 % | Best value 97.6 % | The assumed losses are probably too low |
| Motor efficiency above 97 % from 5,000 to 9,000 rpm | Best value at each speed is 97.7–98.5 % | Depends on the assumed iron loss, so this is only a plausibility check |

The automated tests check only that the equations are implemented correctly.

## Left out

PWM ripple, overmodulation, magnetic saturation, motor and inverter heating, tire slip,
friction brakes, auxiliary loads and battery behavior. These matter most:

- **Battery.** 280 V is the voltage at the terminals under load, and it stays constant. A
  real battery's voltage drops as it delivers more current, about 230 A here at 280 V. A
  battery controller may also limit the power at low charge. Both would make overtaking
  slower still.
- **Saturation** would lower the torque at high current, so the launch figures are
  optimistic. The map is an early estimate, not a replacement for a detailed motor map.
- **Inverter faults.** The motor's line-to-line voltage passes the battery voltage at 95
  km/h with 375 V, and at 71 km/h with 280 V. At top speed it peaks at 603 V. If the
  inverter shuts down above those speeds, the motor feeds current back into the battery. The
  chosen magnet flux causes this, and a real drive needs protection for it.
- **Controller delay.** The model assumes that the inverter angle is corrected perfectly for
  the 5 kHz sampling delay. At top speed there are only about 7 samples per electrical
  period.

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

The environment variable `GROUP` selects one group of tests: `Generated`, `Launch`, `Cycle`,
`Limits` or `Map`. The groups can run at the same time. `scripts/save_runs.jl` saves the
runs, `scripts/run_record.py` checks them against the acceptance numbers, and
`scripts/plot_runs.py` draws the figures.

## References

- T. Burress, *Benchmarking State-of-the-Art Technologies*, Oak Ridge National Laboratory,
  2013,
  [APE006](https://www.energy.gov/sites/prod/files/2014/03/f13/ape006_burress_2013_o.pdf).
  Ratings, gear ratio, test conditions and motor efficiency.
- U.S. EPA, [Highway Fuel Economy Test
  data](https://www.epa.gov/sites/default/files/2015-10/hwycol.txt), a U.S. government
  publication. `assets/data/highway_cycle.csv` holds the same speeds converted to m/s.

## Slides

`deck/deck.html` opens in a browser and works offline. `deck/deck.pdf` is a copy.
