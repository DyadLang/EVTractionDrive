# EVTractionDriveDemo

<!-- story:start sources=5e6d3476dcb1 body=11be386062be - generated from deck/deck.json; edit that and build the deck again -->
**Effect of Battery Voltage on Electric Vehicle Acceleration.** System simulation of the battery, traction drive, gear and vehicle body.

## Problem

The battery voltage of an electric vehicle decreases during discharge and under load. At a low battery voltage, the motor reaches the voltage limit at a lower speed. Above that speed, the available torque decreases.

**Requirement:** Determine the increase in the 80 to 120 km/h time from 375 V to 280 V, and if a different gear ratio removes the increase.

## Model

A battery, a traction drive, a single-speed gear and a vehicle body. The drive contains the inverter, the motor and the current control.

![The electric vehicle model](media/diagrams/ElectricCar.png)

## Result

**At 280 V, the 80 to 120 km/h time increases by 37 %. No tested gear ratio removes the increase.**

![Vehicle speed at full throttle and 280 V](media/readme-result.svg)

| Result | Value |
|---|---|
| 80 to 120 km/h at 375 V | 8.35 s |
| 80 to 120 km/h at 280 V | 11.45 s |
| Shortest time at 280 V with the four gear ratios | 10.75 s |

At a low battery voltage, the motor voltage limit decreases the vehicle acceleration. The motor data have a larger effect than the gear ratio: a motor with less d-axis inductance needs 9.56 s. For seven sets of motor and inverter data, the increase is 11 % to 55 %.

**Limits:** We selected the motor data to give the published torque and power. The device losses are assumptions. No road test data. The model has constant battery voltage and no magnetic saturation.

**Technical notes:** [`docs/notes.md`](docs/notes.md) discusses the model, the decisions behind it and what we learned.
<!-- story:end -->

## Effect of the battery voltage

The three voltages give almost the same launch. The difference increases with speed, where the voltage limit
decreases the torque.

![Vehicle speed, voltage use and motor currents at full throttle with three battery voltages](media/low_battery.svg)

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

## Files

- [`docs/notes.md`](docs/notes.md): technical discussion and next steps
- [`docs/reference.md`](docs/reference.md): detailed results, parameters, model parts and sources
- `deck/deck.html`: interactive slides. Download the file and open it in a browser
- [`deck/deck.pdf`](deck/deck.pdf): PDF copy of the slides
- [`runs/run_record.json`](runs/run_record.json): saved runs behind each number
