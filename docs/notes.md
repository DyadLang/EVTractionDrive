# Technical notes: electric vehicle acceleration at a low battery voltage

The numbers come from the saved runs in `runs/`, unless the text names another source. Run names are in `code style`.

## What limits the acceleration

Three limits act one after the other during a launch at full throttle:

1. **Current.** At low speed, the 355 A current limit sets the torque at 282 N·m. The battery voltage has no effect.
2. **Voltage.** The magnet flux and the inductances give a motor voltage that increases with speed. The motor reaches the limit at 34 km/h with 375 V and at 26 km/h with 280 V. Above this speed, the drive adds negative d-axis current to weaken the field. Less torque remains.
3. **Power.** At 375 V, an 80 kW limit applies at higher speeds. At 280 V, the voltage limit keeps the shaft power below it, with a peak of 65 kW.

The same 25 % decrease in voltage therefore gives very different results. The time from 0 to 50 km/h increases by 0.3 s, from 3.64 s to 3.94 s. The time from 80 to 120 km/h increases by 3.1 s, from 8.35 s to 11.45 s. For this reason, the overtaking time is the critical variable and the launch time is not. We have no published requirement for the overtaking time at a low battery voltage, so the analysis states a comparison and not a pass or fail.

## Model decisions

- **Averaged inverter with losses.** The current ripple is much faster than the motion of a 1650 kg vehicle.
- **Current references with the least current.** For each torque request, the references use the reluctance torque of the motor, inside the current, voltage and power limits. They plan with 98 % of the available voltage, which leaves a small reserve for the current controller.
- **Constant battery voltage.** The 280 V is the voltage at the terminals under load. A real battery voltage changes with the current.
- **No tire slip.** The model reports the friction coefficient that the launch needs, 0.83 with a gear ratio of 7.94. The reader can compare it with the road.

## The ratings do not define the motor

Public ratings give torque, power and speed. They do not give the flux or the inductances, and these decide the result. The run `motors` compares designs that all reach 280 N·m and 80 kW at 375 V. Their extra overtaking time at 280 V is different:

| Motor or inverter | Extra time, 80 to 120 km/h |
|---|---|
| Motor of this model | 37 % |
| 0.07 Wb flux instead of 0.08 Wb | 55 % |
| 0.09 Wb flux | 21 % |
| 0.20 mH d-axis inductance instead of 0.30 mH | 14 % |
| Inverter with the full linear range instead of 95 % | 27 % |
| Inverter with ideal six-step operation | 11 % |

A motor with less flux needs more current for the same torque and has less reserve when the voltage decreases. The 37 % is a property of this motor, not of electric vehicles. This is the most important limit of the result.

The table also shows where to look for an improvement. The motor data and the usable inverter voltage have a larger effect than the gear.

## What did not work: the gear ratio

A different gear ratio looks like an easy correction. It is not. Between 5.5 and 9.5, the overtaking time at 280 V changes by only 1.1 s, and the voltage decrease costs 3.1 s. The reason is that the drive is near constant power at these speeds, and a gear does not change power. The lowest ratio is best for overtaking, but the vehicle then needs 5.17 s to reach 50 km/h. The highest ratio needs a friction coefficient of 0.98, more than the approximate 0.9 of a dry road.

## Energy: a large improvement of a small part

On the EPA highway cycle, the battery supplies 1762 Wh for 16.5 km. Air drag uses 940 Wh, rolling resistance 668 Wh and the inverter 23 Wh. Silicon carbide decreases the inverter loss by 82 %, but the vehicle uses only 1.1 % less energy. The device data for this comparison are placeholders. The conclusion that the inverter is a small part of the energy at light load does not depend on their exact values.

## Numerical detail

The tolerances are 10⁻⁶. The energy balance closes in all launch and cycle runs. A model with a sampled 5 kHz controller gives the same speed within 0.004 km/h (`sampled`), but the torque differs by up to 8 N·m for short times. The continuous controller is therefore sufficient for acceleration, but not for torque transients. We did not compare the cycle energy.

The efficiency map and the cycle simulation give the same battery energy within 0.4 Wh. They use the same loss equations, so this is a check of the implementation and not of the losses.

## Verification

The ratings come from the Oak Ridge benchmark of the 2012 Nissan LEAF (APE006). The speed limit is set to the 10,390 rpm of that benchmark, and the wheel radius is chosen to give 64 mph at 7,000 rpm. The agreement of these two values proves nothing. The benchmark gives a combined efficiency above 96 %. The model gives 97.6 % at best. This is consistent, but it does not confirm the assumed losses. We have no measured acceleration at a low battery voltage.

## To change the model

Use battery voltages from 280 V to 400 V and gear ratios from 5.5 to 9.5. At 375 V, the 80 kW limit already applies, so we expect little change at higher voltages. If you change the flux, change the current limit also, so that the motor keeps its rated torque. At top speed, the motor produces a line-to-line peak of 603 V (`√3 ω ψ`), more than the battery voltage. A real drive needs protection for an inverter that switches off at high speed.

## Next steps

None of these steps is done.

1. **Replace the constant voltage with a battery model.** The model holds 280 V at every current, up to about 230 A. A battery model would show at which charge the terminals fall to 280 V, and how the overtaking time changes when the voltage varies with the current. It needs the open-circuit voltage and the resistance.
2. **Add magnetic saturation.** Saturation changes both inductances at high current, and the table above shows that the result depends on them. It needs a flux map from a motor design or a test.
3. **Compare with a measured motor.** Published torque curves at two DC voltages would confirm or correct the voltage limit. This is the largest open question about the result.
