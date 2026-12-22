extends SceneTree
## Run: godot --headless --path . --script tests/realistic_flight_test.gd
const FLIGHT := preload("res://scripts/drone/realistic_flight.gd")

func _initialize() -> void:
	var failures := 0
	var neutral := FLIGHT.mix(0.30, 0.0, 0.0, 0.0)
	for i in 4:
		if absf(neutral[i] - 0.30) > 0.00001:
			failures += 1
	var pitch := FLIGHT.mix(0.30, 0.10, 0.0, 0.0)
	var roll := FLIGHT.mix(0.30, 0.0, 0.10, 0.0)
	var yaw := FLIGHT.mix(0.30, 0.0, 0.0, 0.10)
	if pitch[0] <= pitch[2] or roll[1] <= roll[0] or yaw[0] <= yaw[1]:
		failures += 1
	var yaw_idle := FLIGHT.mix(0.0, 0.0, 0.0, 0.15)
	if yaw_idle[0] <= yaw_idle[1]:
		failures += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 8934
	for sample in 20000:
		var c := rng.randf()
		var p := rng.randf_range(-4.0, 4.0)
		var r := rng.randf_range(-4.0, 4.0)
		var y := rng.randf_range(-4.0, 4.0)
		var m := FLIGHT.mix(c, p, r, y)
		for i in 4:
			if not is_finite(m[i]) or m[i] < 0.00499 or m[i] > 1.00001:
				failures += 1
		var scale_rp := minf(1.0, (1.0 - FLIGHT.IDLE - 0.00001) / maxf(0.000001, 2.0 * (absf(p) + absf(r))))
		var actual_p := (m[0] + m[1] - m[2] - m[3]) * 0.25
		var actual_r := (-m[0] + m[1] - m[2] + m[3]) * 0.25
		if absf(actual_p - p * scale_rp) > 0.00002 or absf(actual_r - r * scale_rp) > 0.00002:
			failures += 1
	print("Realistic mixer: 20,000 samples; failures = ", failures)
	quit(0 if failures == 0 else 1)
