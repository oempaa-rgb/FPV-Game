class_name MotorSound
extends AudioStreamPlayer
## Real-time motorgeluid: vier licht ontstemde zaagtanden (één per motor) + propwash-ruis
## + windgeruis bij snelheid. Kleine motoren janken hoog, grote brommen lager.

const RATE := 22050.0
const DETUNE := [1.0, 1.013, 0.991, 1.021]

var drone: Drone
var _pb: AudioStreamGeneratorPlayback
var _ph := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _freq: float = 0.0
var _amp: float = 0.0
var _bright: float = 0.1
var _wind: float = 0.0
var _lp: float = 0.0
var _nlp: float = 0.0
var _wlp: float = 0.0
var _rng := RandomNumberGenerator.new()


func setup(d: Drone) -> void:
	drone = d


func _ready() -> void:
	bus = "Motor"
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.08
	stream = gen
	play()
	_pb = get_stream_playback() as AudioStreamGeneratorPlayback


func _process(_delta: float) -> void:
	if _pb == null or drone == null or not is_instance_valid(drone):
		return
	var frames := _pb.get_frames_available()
	if frames <= 0:
		return
	var s := drone.build.size_m()
	var out := drone.motor_output
	var fmax := 620.0 * sqrt(0.065 / s)
	var target_f := 0.0
	var target_a := 0.0
	if drone.armed:
		target_f = fmax * (0.28 + 0.72 * sqrt(out))
		target_a = 0.10 + 0.32 * sqrt(out)
	var target_b := 0.08 + 0.35 * out
	var target_w := clampf(drone.speed() / (s * 150.0), 0.0, 1.0) * 0.35
	var buf := PackedVector2Array()
	buf.resize(frames)
	for i in frames:
		# Zachtjes naar de doelwaarden glijden (geen klikken).
		_freq += (target_f - _freq) * 0.002
		_amp += (target_a - _amp) * 0.002
		_bright += (target_b - _bright) * 0.002
		_wind += (target_w - _wind) * 0.001
		var saw := 0.0
		for k in 4:
			_ph[k] = fmod(_ph[k] + _freq * DETUNE[k] / RATE, 1.0)
			saw += _ph[k] * 2.0 - 1.0
		_lp += (saw * 0.25 - _lp) * _bright
		var nz := _rng.randf_range(-1.0, 1.0)
		_nlp += (nz - _nlp) * 0.2
		_wlp += (nz - _wlp) * 0.03
		var v := _lp * _amp + _nlp * _amp * 0.18 + _wlp * _wind
		buf[i] = Vector2(v, v)
	_pb.push_buffer(buf)
