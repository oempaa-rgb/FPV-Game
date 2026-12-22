# Experimental FPV flight physics — research and calibration plan

Branch: `realistic-fpv-physics`, based on `defend-the-town` at 65ea5bb0.
**Status: physics prototype, not a validated flight simulator.** The Godot runtime was not available during this implementation. The existing arcade controller remains selectable in Settings > Flight Physics. Restart the flight after switching models. Realistic is the default in this branch for terrestrial solo acro; assisted training, multiplayer and space retain their original control model. No progression, enemy, race or environment balance edits.

## 1. Audit of the previous model

| Existing implementation | Assessment |
|---|---|
| Betaflight Actual Rates, independent pitch/roll/yaw | Keep: the existing mapping matches the open-source Actual Rates formula; do not confuse rates (desired angular velocity) with PID gains. |
| Jolt rigid body with 240 Hz physics | Keep: 4.17 ms integration step; raising the rate alone cannot fix incorrect dynamics. Neither the simulation tick nor the render FPS is a real FC loop frequency. |
| Single smoothed throttle, thrust proportional to throttle^1.3 | Effective arcade approximation; no independent rotor speeds or rotor torque. |
| Direct exponential interpolation of angular velocity toward desired rate | Masks physical inertia, mixer saturation and loss of control authority near motor limits. |
| One quadratic global velocity drag coefficient | Still-air approximation; lacks direction-dependent frame drag and rotor-plane drag. |
| Charge-only sag and throttle-based amp estimates | No shared load-dependent voltage droop and no effect of differential motor commands on current. |
| Automatic turtle, crash recovery, garden bounce and assisted lesson modes | Deliberate gameplay assists. Preserve for this experiment, rather than confusing collision frustration with aerodynamic realism. |

## 2. Research basis (primary references)

1. [Betaflight Actual Rates](https://betaflight.com/docs/wiki/guides/current/Rate-Calculator) / [Betaflight source, rc.c](https://github.com/betaflight/betaflight/blob/master/src/main/fc/rc.c): sticks specify body-axis angular velocity. Actual Rates center sensitivity and outer max-rate are independently meaningful.
2. [Betaflight PID Tuning Tab](https://betaflight.com/docs/wiki/app/pid-tuning-tab) and [Freestyle Tuning Principles](https://betaflight.com/docs/wiki/guides/current/Freestyle-Tuning-Principles): setpoint feedforward, gyro error, smoothing, D-term damping and propwash behavior. A model should produce motor commands, not impose instantaneous rotation. The gains here have SI dimensions and are not transferable Betaflight numbers.
3. Folk, Paulos, Kumar (2023), [RotorPy](https://arxiv.org/abs/2306.04485): 6-DoF Newton-Euler dynamics, rotor forces and reaction torques, actuator dynamics and saturation, aerodynamic disturbances; validation against physical vehicles. This project uses its modeling approach, not copied code or measured coefficients.
4. Faessler, Falanga, Scaramuzza, [Thrust Mixing, Saturation, and Body-Rate Control for Accurate Aggressive Quadrotor Flight](https://www.ifi.uzh.ch/dam/jcr%3A5f3668fe-1d4e-4c2b-a190-8f5608f40cf3/RAL16_Faessler.pdf): finite rotor thrust, separate torque/collective allocation, priority of roll/pitch over yaw, motor response. Our mixer is a deliberately simplified game-oriented approximation.
5. Faessler, Franchi, Scaramuzza (2017), [Differential Flatness of Quadrotor Dynamics Subject to Rotor Drag](https://arxiv.org/abs/1712.02402): rotor drag can materially change fast flight; experimentally identified drag coefficients improve high-speed prediction. Do not copy coefficients from unrelated aircraft.
6. [UIUC Propeller Database](https://m-selig.ae.illinois.edu/props/propDB.html): thrust and torque curves change with propeller geometry, RPM and advance ratio. The common static relationships are T = C_T rho n² D⁴, Q = C_Q rho n² D⁵ (n in rev/s). A 31 mm whoop prop, ducts, and a 5-inch freestyle prop need different measurements.
7. [Betaflight Blackbox](https://betaflight.com/docs/wiki/guides/current/Black-Box-logging-and-usage): use actual logs to identify setpoint-to-gyro response, motor commands, pack voltage and current where supported.
8. [Godot PhysicsDirectBodyState3D](https://docs.godotengine.org/en/stable/classes/class_physicsdirectbodystate3d.html): apply force at a world-oriented offset from the body origin, plus torque; use the engine's inertia and gravity rather than integrating a second transform.

## 3. Implemented model

All calculations use seconds, metres, Newtons and radians. Godot +Y is the thrust direction, -Z is forward.

- Four rotors are located apart from the center of mass on an X frame. Each rotor force is F_i = F_max_i * n_i², where n_i is normalized rotor speed and F_max_i includes the estimated loaded voltage correction. Alternating diagonal rotor spin directions create yaw reaction torque. Pitch and roll follow the cross product of arm position and rotor force. No direct angular velocity assignment in normal Realistic acro.
- Rate controller: low-pass desired rate (8 ms), measured angular velocity, bounded integral, filtered gyro derivative (18 ms) and filtered setpoint feedforward. P gains 18/s roll/pitch, 12/s yaw, I gain 3/s², FF 0.12, D 0.10. Apply a bounded acceleration command, converted to torque through the current rigid body's principal inertia. This assumes the symmetric collision shape's axes align with the aircraft. Ground contact/recovery suppresses rate control and clears the controller; integrator leaks under mixer saturation.
- Mixer: pitch/roll prioritized, then collective shifted as needed; yaw allocated inside feasible motor limits, allowing up to 0.12 additional collective adjustment. Rotor commands use normalized thrust; convert to normalized RPM with sqrt. Armed idle is 0.005 normalized thrust. This Airmode-like behavior preserves some authority on zero throttle, not exact Betaflight mixer firmware.
- Motor response: first-order speed response, exact discrete exponential step. Spin-down 1.35 times slower than spin-up. Catalog motor/prop response multipliers modify time constants. The larger rotor baseline is slower. Numerical values are initial hypotheses.
- Throttle curve: commanded normalized thrust = throttle^1.55, compared with arcade 1.3. Empirical mapping, not a measured motor PWM characteristic.
- Drag: local V-dependent quadratic direction coefficients (side 1.0, vertical 1.35, forward 0.72) multiplied by existing frame drag; linear rotor-plane drag based on normalized RPM and mass. Assumes still air. Positive drag coefficients always remove energy.
- Battery: normalized loaded voltage = clamp(0.80 + 0.20 sqrt(SOC) - 0.10 mean(n_i³), 0.60, 1.0); approximate thrust scales with voltage². Current ~ max_amps mean(n_i³) + 0.3 A while armed. OSD and charge depletion read the same rotor-model estimates. Infinite-battery mode retains transient sag and recovery; existing mission battery timers remain gameplay rules. This is a voltage proxy, not a cell-equivalent-circuit fit.

| Profile (catalog nominal) | Wheelbase | Prop | Up / down time constant, baseline | Estimated full-battery hover stick* |
|---|---:|---:|---:|---:|
| 65 mm whoop | 65 mm | 31 mm | 25 / 34 ms | 43% |
| 75 mm 2S whoop | 75 mm | 40 mm | 28 / 38 ms | 39% |
| 3-inch | 140 mm | 76.2 mm | 34 / 46 ms | 27% |
| 5-inch | 215 mm | 127 mm | 45 / 61 ms | 21% |

*Analytic equilibrium estimate using approximate catalog mass/thrust, no wind. Not a measurement of real aircraft. The game's 75 mm build is 2S, unlike Vincent's 1S Air75 II. Adding a dedicated measured 1S preset is a follow-up, not a silent change to garage progression. Stretched-X profile has longer front-back arms. Yaw reaction lever = 0.085 * prop diameter. Jolt's box inertia is a first approximation, not a full parts-wise mass distribution.

## 4. Checks performed and remaining

Independent JavaScript numerical spot check of the mixer equations: 20,000 deterministic random combinations, zero commands outside [0.005, 1] and floating-point roundoff only in preserved roll/pitch ratios. Pure, decoupled single-axis 240 Hz body-rate calculation with approximate box inertia and the same motor/voltage equations. Hover throttle step to 700 deg/s pitch, then release after 1 s; yaw step to 500 deg/s tested separately.

| Profile | Peak pitch deg/s | Pitch at 250 ms | Yaw at 250 ms | Pitch rate 0.5 s after release |
|---|---:|---:|---:|---:|
| 65 | 720 | 713 | 458 | -1 |
| 75 | 730 | 717 | 456 | -1 |
| 3-inch | 751 | 730 | 482 | -1 |
| 5-inch | 787 | 759 | 446 | 1 |

These are arithmetic checks using a reduced model, not an actual trajectory, engine verification, or evidence that the game flies exactly like these aircraft. A larger estimated overshoot on 5-inch is a calibration target. A GDScript mixer test lives in tests/realistic_flight_test.gd; it must still be executed on a Godot-equipped machine.

From repository root, after Godot has imported the project:
```sh
godot --headless --path . --editor --import
godot --headless --path . --script tests/realistic_flight_test.gd
```

Manual A/B tests: select one build and identical Actual Rates/camera angle, compare Arcade vs Realistic in solo free flight. Record hover throttle, punch acceleration, throttle chop and recovery, roll input at 25%/50%/100% throttle, yaw while inverted, dive recovery, sharp corner drift, power loop exit, and acceleration after battery sag. Confirm controls have correct signs, no yaw drift at equal rotor speeds, no NaN or violent oscillation, no regression in reset/turtle or garden recovery. Compare 65/75, 3-inch and 5-inch. Verify Settings persists, assisted training, space and multiplayer use original behavior.

## 5. Next engineering stage (not implemented)

1. **Real pilot calibration:** for Air65 II / Air75 II, 3-inch, and 5-inch: record all-up mass, wheelbase, prop, motor KV, cells, battery mass, camera angle, Actual Rates and Betaflight firmware/profile. Where aircraft supports Blackbox logging, provide representative normal flight logs (no risky test maneuvers required). Compare gyro/setpoint time series, motor outputs, current and voltage with matched simulator input. Estimate rise time, overshoot, settling, mixer saturation; fit drag to GPS/optical speed or timed trajectory only when measured. Avoid fitting PID numbers directly. Validate with held-out flights.
2. **Mass distribution and inertia:** calculate rotor/motor and battery location contribution via the parallel-axis theorem; distinguish top-mount vs bottom-mount battery, toothpick vs heavy action camera. Include gyroscopic coupling while retaining the engine as integrator.
3. **Dynamic aerodynamic inflow:** model axial advance ratio, induced velocity, thrust reduction in wake / vortex-ring-like descent, ground and wall effects. Rotor wake is strongly nonlinear; real propwash interacts with rate controller response and turbulent inflow. Start with measured repeatability and conservative force/torque disturbances, not fake camera shake. Ducted whoops need geometry-specific calibration.
4. **Battery and electronics:** per-cell OCV/SOC curve and internal resistance from load step data; voltage-dependent motor RPM, ESC braking and motor response; propeller torque and current measured across load. Option to keep game-balanced battery timers separate.
5. **Preview/input:** measure USB transmitter deadband, sampling and latency; optional RC smoothing by frame rate, no additional hidden delay by default. Camera lens, motion blur, latency and display FPS can affect perceived control but should be calibrated independently from physics.
6. **Telemetry:** add optional recording of setpoint, gyro, per-motor normalized RPM/command, thrust, displacement, voltage and amps. Create replay-based calibration; compare traces for each vehicle in CI/headless after Godot validation.
7. **Preserve fun:** maintain reversible arcade setting; calibrate real-world free flight first, then test survival, King of the Hill and racing balance independently. Keep simplified recovery as an explicit assist.

Success criterion: matching measured pilot/aircraft response and predictable differences between builds, rather than simply making the drone heavier, slower or more difficult.
