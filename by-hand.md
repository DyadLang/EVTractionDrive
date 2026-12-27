# Build the launch by hand

You go from a blank model to a full-throttle launch, then lower the battery voltage. You need Dyad 3.6.0 and this library. No agent is needed.

## Open

1. Open this folder in Dyad Studio.
2. Create the file `dyad/MyCar.dyad`.
3. Create a component named `MyCar` in it.
4. Add the parameter `V_battery`, type `Voltage`, value 375.

## Add the parts

Drag each part onto the diagram, then set its name and values.

| Step | Part | Name | Values to set |
|---|---|---|---|
| 5 | `BlockComponents.Sources.Ramp` | `driver` | `height = 300`, `duration = 0.05` |
| 6 | `SpeedLimiter` | `limiter` | |
| 7 | `Battery` | `battery` | `V = V_battery` |
| 8 | `ElectricalComponents.Analog.Basic.Ground` | `ground` | |
| 9 | `TractionDrive` | `drive` | |
| 10 | `RotationalComponents.Sensors.VelocitySensor` | `motor_speed` | |
| 11 | `RotationalComponents.Components.Fixed` | `fixed` | |
| 12 | `ElectricDriveComponents.LossyGear` | `gear` | `ratio = 7.94`, `efficiency = 0.97` |
| 13 | `CarBody` | `car` | |

## Connect them

14. Connect `driver.y` to `limiter.tau_in`.
15. Connect `limiter.tau_out` to `drive.tau_ref`.
16. Connect `battery.dc_p` to `drive.dc_p`.
17. Connect `battery.dc_n` to `drive.dc_n` and `ground.g`.
18. Connect `drive.shaft` to `gear.spline_a` and `motor_speed.spline`.
19. Connect `motor_speed.w` to `limiter.w`.
20. Connect `drive.housing` to `gear.support` and `fixed.spline`.
21. Connect `gear.spline_b` to `car.axle`.

## Run and plot

22. Add this analysis to the same file:

```dyad
analysis MyLaunch
  extends TransientAnalysis(stop = 20, abstol = 1e-6, reltol = 1e-6, saveat = 0.01)
  parameter V_battery::Voltage = 375
  model = MyCar(V_battery = V_battery)
end
```

23. Compile the library.
24. Run `MyLaunch`. The first run takes a few minutes, mostly to load the package.
25. Plot `car.v`. The car reaches 13.9 m/s (50 km/h) at 3.6 s.
26. Read the time from 22.2 m/s to 33.3 m/s (80 to 120 km/h). The time is 8.35 s.
27. Run `MyLaunch(V_battery = 280)`. In the same session, the run is much faster.
28. Read the same time. The time is now 11.45 s.
29. Plot `drive.machine.motor.i_d` and `drive.machine.motor.i_q` for both runs. At 280 V, field weakening starts earlier.
30. To remove your model, delete `dyad/MyCar.dyad` and compile again.
