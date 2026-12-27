extends Node
## Alle geluid, volledig in code gemaakt (geen audiobestanden nodig):
## - korte effecten (tricks, combo, crash, gaps, knoppen…) als AudioStreamWAV
## - een synthwave-loop als reservemuziek (wordt bij het opstarten in een thread gerenderd)
## - per plek een eigen 8-bit nummer uit assets/music (rustige 'Floyd'-stijl, zie MUSIC)
## - het motorgeluid zit in MotorSound (scripts/audio/motor_sound.gd)
##
## Gebruik: Sound.play("trick"), Sound.play("crash", 0.9)

const RATE := 22050
const BUSES := ["Music", "SFX", "Motor"]

var _sfx: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var music_player: AudioStreamPlayer
var _thread: Thread
var _rng := RandomNumberGenerator.new()

## Welk nummer bij welke plek hoort (bestand in res://assets/music/<naam>.ogg).
## Plekken die hier niet staan krijgen de synthwave-loop.
const MUSIC := {
	"menu": "gymnopedie",  # Gymnopédie No. 1 (Satie) als chiptune
	# Dojo: Clair de Lune (Debussy, publiek domein) als 8/16-bit chiptune
	"dojo": "dojo_clair",
	"t1_living": "t1_living_b", "living": "t1_living_b",
	"t1_garage": "t1_garage_a",
	"t2_gym": "t2_gym_b",
	"t2_warehouse": "t2_warehouse_b",
	"t3_parking": "t3_parking_b",
	"t3_park": "t3_park_b",
	"t4_bando": "t4_scrapyard_b",
	"t4_quarry": "t4_quarry_a",
	"t5_canopy": "t5_canopy_a", "jungle_all": "t5_canopy_a",
	"t5_snakes": "t5_snakes_b",
	"t5_temple": "t5_temple_a",
	"t1_fever": "t6_fever_a",
	"swarm": "swarm_hive",
	"defend_town": "island_lagoon",
	"station": "space_drift", "starbreaker": "space_drift",
	"sb_training": "train_overdrive",
	"island": "island_lagoon",
	"bando": "bando_broken",
}
const MUSIC_DIR := "res://assets/music/"
const FADE := 0.8
var _synth: AudioStreamWAV
var _track := "?"
var _fade: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.seed = 1234
	_setup_buses()
	apply_volumes()
	_make_sfx()
	for i in 12:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	_thread = Thread.new()
	_thread.start(_render_music)
	_build_music_button()


# ------------------------------------------------------------------ muziek aan/uit

var _music_layer: CanvasLayer
var _music_btn: Button


## Een vaste knop rechtsboven in elk menu (en in het pauzemenu): muziek aan of uit.
## Tijdens het vliegen is hij verborgen (dan werkt de M-toets).
func _build_music_button() -> void:
	_music_layer = CanvasLayer.new()
	_music_layer.layer = 120
	add_child(_music_layer)
	_music_btn = Button.new()
	_music_btn.focus_mode = Control.FOCUS_NONE
	_music_btn.add_theme_font_size_override("font_size", 15)
	_music_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_music_btn.position = Vector2(-150, 8)
	_music_btn.size = Vector2(140, 30)
	_music_btn.pressed.connect(toggle_music)
	_music_layer.add_child(_music_btn)
	_update_music_btn()
	# Opties onder de muziekknop: dag/nacht, radio kalibreren, instellingen (in elk menu)
	_opt_btn = Button.new()
	_opt_btn.focus_mode = Control.FOCUS_NONE
	_opt_btn.add_theme_font_size_override("font_size", 15)
	_opt_btn.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_opt_btn.position = Vector2(-150, 42)
	_opt_btn.size = Vector2(140, 30)
	_opt_btn.text = "⚙ OPTIONS"
	_opt_btn.modulate = Color(1, 1, 1, 0.85)
	_opt_btn.pressed.connect(func() -> void: _opt_box.visible = not _opt_box.visible)
	_music_layer.add_child(_opt_btn)
	_opt_box = VBoxContainer.new()
	_opt_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_opt_box.position = Vector2(-190, 76)
	_opt_box.size = Vector2(180, 0)
	_opt_box.visible = false
	_music_layer.add_child(_opt_box)
	_day_btn = _opt_item("", func() -> void:
		GameState.day_mode = not GameState.day_mode
		GameState.save_game()
		_update_day_btn()
		_open_option("day"))
	_update_day_btn()
	_opt_item("🎮 RADIO / CALIBRATE", func() -> void: _open_option("radio"))
	_opt_item("⚙ SETTINGS", func() -> void: _open_option("settings"))


var _opt_btn: Button
var _opt_box: VBoxContainer
var _day_btn: Button


func _opt_item(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	b.custom_minimum_size = Vector2(180, 32)
	b.text = text
	b.pressed.connect(cb)
	_opt_box.add_child(b)
	return b


func _update_day_btn() -> void:
	if _day_btn != null:
		_day_btn.text = "☀ DAY" if GameState.day_mode else "☾ NIGHT"


## Laat het hoofdscript het scherm openen (terug brengt je naar waar je was).
func _open_option(kind: String) -> void:
	if kind != "day":
		_opt_box.visible = false
	var main := get_tree().current_scene
	if main != null and main.has_method("open_option"):
		main.call("open_option", kind)


func toggle_music() -> void:
	GameState.music_on = not GameState.music_on
	apply_volumes()
	GameState.save_game()
	_update_music_btn()


func _update_music_btn() -> void:
	if _music_btn != null:
		_music_btn.text = "♪ MUSIC: %s" % ("ON" if GameState.music_on else "OFF")
		_music_btn.modulate = Color(1, 1, 1, 0.85) if GameState.music_on else Color(1.0, 0.6, 0.5, 0.85)


func _process(_dt: float) -> void:
	if _music_btn != null:
		_music_btn.visible = Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
		# Opties alleen in de menu's (niet in het pauzemenu tijdens een vlucht)
		var main := get_tree().current_scene
		var ok: bool = _music_btn.visible and main != null and main.has_method("option_allowed") and bool(main.call("option_allowed"))
		_opt_btn.visible = ok
		if not ok:
			_opt_box.visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_M:
		toggle_music()


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()


func _setup_buses() -> void:
	for n: String in BUSES:
		if AudioServer.get_bus_index(n) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, n)
			AudioServer.set_bus_send(idx, "Master")
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.45
		rv.wet = 0.12
		rv.dry = 1.0
		AudioServer.add_bus_effect(sfx, rv)
	var mus := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(mus) == 0:
		var rv2 := AudioEffectReverb.new()
		rv2.room_size = 0.7
		rv2.wet = 0.22
		AudioServer.add_bus_effect(mus, rv2)
	var master := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(master) == 0:
		var lim := AudioEffectHardLimiter.new()
		AudioServer.add_bus_effect(master, lim)


## Volumes uit GameState toepassen op de bussen.
func apply_volumes() -> void:
	_vol("Master", GameState.vol_master)
	_vol("Music", GameState.vol_music if GameState.music_on else 0.0)
	_vol("SFX", GameState.vol_sfx)
	_vol("Motor", GameState.vol_motor)


func _vol(bus: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_mute(idx, v <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.001)))


## De ruwe geluidsstream (voor wie zelf een speler heeft, zoals de praatpiepjes).
func stream(sfx_name: String) -> AudioStream:
	return _sfx.get(sfx_name)


func play(sfx_name: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	if not _sfx.has(sfx_name):
		return
	var p := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _sfx[sfx_name]
	p.pitch_scale = pitch
	p.volume_db = volume_db
	p.play()


# ================================================================ effecten

func _make_sfx() -> void:
	_sfx["click"] = _wav(_tone([[1500.0, 0.0, 0.035]], "sine", 0.5, 0.001, 60.0))
	_sfx["trick"] = _wav(_tone([[1318.5, 0.0, 0.09], [1975.5, 0.07, 0.16]], "pulse", 0.5, 0.002, 18.0))
	_sfx["land"] = _wav(_tone([[523.3, 0.0, 0.5], [659.3, 0.06, 0.5], [784.0, 0.12, 0.55], [1046.5, 0.18, 0.7]], "tri", 0.4, 0.004, 5.0))
	_sfx["ding"] = _wav(_tone([[1046.5, 0.0, 0.4], [1568.0, 0.0, 0.4], [2093.0, 0.05, 0.35]], "sine", 0.4, 0.002, 8.0))
	_sfx["checkpoint"] = _wav(_tone([[1318.5, 0.0, 0.25], [1975.5, 0.08, 0.3]], "sine", 0.35, 0.002, 9.0))
	_sfx["arm"] = _wav(_tone([[880.0, 0.0, 0.07], [880.0, 0.12, 0.07]], "pulse", 0.25, 0.002, 2.0))
	_sfx["fanfare"] = _wav(_tone([
		[523.3, 0.0, 0.14], [659.3, 0.12, 0.14], [784.0, 0.24, 0.14], [1046.5, 0.36, 0.9],
		[659.3, 0.36, 0.9], [784.0, 0.36, 0.9]], "pulse", 0.28, 0.004, 2.5))
	_sfx["bail"] = _wav(_sweep(420.0, 70.0, 0.45, 0.35))
	_sfx["crash"] = _wav(_crash())
	_sfx["gap"] = _wav(_whoosh(0.45))
	_sfx["rustle"] = _wav(_rustle(0.7))
	_sfx["sizzle"] = _wav(_sizzle(0.9))
	_sfx["trip"] = _wav(_trip())
	_sfx["monkey"] = _wav(_monkey())
	_sfx["radio"] = _wav(_radio())
	# Zwerm-survival
	_sfx["shoot"] = _wav(_sweep(1500.0, 520.0, 0.07, 0.18))
	_sfx["zap"] = _wav(_zap())
	_sfx["suck"] = _wav(_suck(1.1))
	_sfx["slam"] = _wav(_slam())
	_sfx["boom"] = _wav(_boom(0.55))
	_sfx["shockwave"] = _wav(_shockwave_sfx())
	_sfx["boom_big"] = _wav(_boom(1.3))
	_sfx["hit"] = _wav(_tone([[220.0, 0.0, 0.05]], "pulse", 0.22, 0.001, 50.0))
	_sfx["hurt"] = _wav(_sweep(520.0, 110.0, 0.28, 0.4))
	_sfx["pickup"] = _wav(_tone([[1760.0, 0.0, 0.05], [2349.3, 0.03, 0.06]], "sine", 0.18, 0.001, 30.0))
	_sfx["levelup"] = _wav(_tone([[523.3, 0.0, 0.12], [659.3, 0.08, 0.12], [784.0, 0.16, 0.12], [1046.5, 0.24, 0.5], [1318.5, 0.24, 0.5]], "pulse", 0.3, 0.003, 4.0))
	_sfx["siren"] = _wav(_tone([[620.0, 0.0, 0.4], [880.0, 0.4, 0.4], [620.0, 0.8, 0.4], [880.0, 1.2, 0.4]], "saw", 0.28, 0.02, 1.5))
	_sfx["boss"] = _wav(_tone([[110.0, 0.0, 0.9], [116.5, 0.0, 0.9], [82.4, 0.5, 1.2]], "pulse", 0.35, 0.05, 1.2))
	_sfx["launch"] = _wav(_whoosh(0.3))
	_sfx["wingflap"] = _wav(_flap())
	# Einde van een sessie: zachte synthwave-afsluiter (gehaald) of een rustige uitloop (game over/crash)
	# Praatpiepje (8-bit) voor de dialogen in Starbreaker
	_sfx["blip"] = _wav(_tone([[620.0, 0.0, 0.045]], "pulse", 0.22, 0.001, 30.0))
	_sfx["done"] = _wav(_done(true))
	_sfx["done_soft"] = _wav(_done(false))


## notes: [[freq, start_s, dur_s], ...]
func _tone(notes: Array, wave: String, amp: float, attack: float, decay: float) -> PackedFloat32Array:
	var total := 0.0
	for n in notes:
		total = maxf(total, float(n[1]) + float(n[2]) + 0.05)
	var buf := PackedFloat32Array()
	buf.resize(int(total * RATE))
	for n in notes:
		var f: float = n[0]
		var i0 := int(float(n[1]) * RATE)
		var ln := int(float(n[2]) * RATE)
		var ph := 0.0
		for i in ln:
			var t := float(i) / RATE
			var env := minf(1.0, t / attack) * exp(-t * decay) * minf(1.0, float(ln - i) / 200.0)
			ph = fmod(ph + f / RATE, 1.0)
			buf[i0 + i] += _osc(wave, ph) * env * amp
	return buf


## Sessie-einde: snel opklimmend arpeggio met echo, daarna een warm akkoord dat uitklinkt.
## Gehaald: Fmaj7 -> Cadd9 (open, vrolijk). Game over/crash: Am7 dat rustig wegzakt.
func _done(win: bool) -> PackedFloat32Array:
	var total := 2.6
	var buf := PackedFloat32Array()
	buf.resize(int(total * RATE))
	var arp: Array = [65, 69, 72, 76, 79, 84] if win else [76, 72, 69, 64]
	var chord: Array = [48, 55, 62, 64, 67] if win else [45, 52, 55, 60, 64]
	var step := 0.07 if win else 0.11
	for i in arp.size():
		_add_note(buf, i * step, 0.5, _midi(arp[i]), "tri", 0.16, 0.004, 7.0)
	var t0 := arp.size() * step + 0.02
	for m: int in chord:
		_add_note(buf, t0, total - t0 - 0.05, _midi(m), "sine", 0.11, 0.03, 1.4 if win else 2.0)
		# Licht ontstemde tweede stem: breed, zacht "pad"-geluid
		_add_note(buf, t0, total - t0 - 0.05, _midi(m) * 1.004, "tri", 0.05, 0.08, 1.6 if win else 2.2)
	if win:
		_add_note(buf, t0, 1.2, _midi(91), "sine", 0.06, 0.01, 3.0)
	# Echo
	var d := int(0.19 * RATE)
	for i in range(d, buf.size()):
		buf[i] += buf[i - d] * 0.32
	return buf


func _add_note(buf: PackedFloat32Array, at: float, dur: float, f: float, wave: String, amp: float, attack: float, decay: float) -> void:
	var i0 := int(at * RATE)
	var ln := mini(int(dur * RATE), buf.size() - i0)
	var ph := 0.0
	for i in ln:
		var t := float(i) / RATE
		var env := minf(1.0, t / attack) * exp(-t * decay) * minf(1.0, float(ln - i) / 600.0)
		ph = fmod(ph + f / RATE, 1.0)
		buf[i0 + i] += _osc(wave, ph) * env * amp


func _osc(wave: String, ph: float) -> float:
	match wave:
		"sine":
			return sin(ph * TAU)
		"tri":
			return 4.0 * absf(ph - 0.5) - 1.0
		"saw":
			return ph * 2.0 - 1.0
		"pulse":
			return 0.6 if ph < 0.3 else -0.4
	return 0.0


func _sweep(f0: float, f1: float, dur: float, amp: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph := 0.0
	var lp := 0.0
	for i in n:
		var t := float(i) / n
		var f := f0 * pow(f1 / f0, t) * (1.0 + 0.08 * sin(t * 40.0))
		ph = fmod(ph + f / RATE, 1.0)
		lp += (ph * 2.0 - 1.0 - lp) * 0.25
		buf[i] = lp * amp * (1.0 - t) * minf(1.0, i / 100.0)
	return buf


## Aap: "oe-oe-AA!" (drie korte kreetjes met vibrato).
func _monkey() -> PackedFloat32Array:
	var calls := [[0.0, 0.11, 520.0, 820.0], [0.15, 0.11, 560.0, 880.0], [0.3, 0.28, 950.0, 560.0]]
	var dur := 0.62
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for c: Array in calls:
		var i0 := int(float(c[0]) * RATE)
		var cn := int(float(c[1]) * RATE)
		var ph := 0.0
		for i in cn:
			var t := float(i) / cn
			var f: float = lerpf(c[2], c[3], t) * (1.0 + 0.04 * sin(t * 90.0))
			ph = fmod(ph + f / RATE, 1.0)
			var w := sin(ph * TAU) + 0.5 * sin(ph * TAU * 2.0) + 0.25 * sin(ph * TAU * 3.0)
			var env := minf(1.0, t * 12.0) * (1.0 - t) * (1.0 - t * 0.3)
			if i0 + i < n:
				buf[i0 + i] += w * env * 0.22
	return buf


func _crash() -> PackedFloat32Array:
	var dur := 0.7
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var ph := 0.0
	var metal := [523.0, 1187.0, 1931.0, 2771.0]
	for i in n:
		var t := float(i) / RATE
		var noise := _rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * (0.5 * exp(-t * 4.0) + 0.05)
		var thump_f := 40.0 + 90.0 * exp(-t * 25.0)
		ph = fmod(ph + thump_f / RATE, 1.0)
		var thump := sin(ph * TAU) * exp(-t * 9.0)
		var clank := 0.0
		for m: float in metal:
			clank += sin(t * m * TAU) * 0.25
		clank *= exp(-t * 14.0)
		buf[i] = (lp * 0.9 * exp(-t * 6.0) + thump * 0.8 + clank * 0.35) * 0.7
	return buf


## Geritsel van bladeren: hoge ruis met kleine knispertjes.
func _rustle(dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var crackle := 0.0
	for i in n:
		var t := float(i) / n
		var env := sin(t * PI) * (1.0 - t * 0.4)
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.35
		var hp := w - lp
		if _rng.randf() < 0.0025:
			crackle = _rng.randf_range(0.5, 1.0)
		crackle *= 0.993
		buf[i] = hp * env * (0.25 + crackle * 0.9) * 0.9
	return buf


## Sissen en knetteren (te dicht bij de lava).
func _sizzle(dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var pop := 0.0
	for i in n:
		var t := float(i) / n
		var w := _rng.randf_range(-1.0, 1.0)
		lp += (w - lp) * 0.6
		if _rng.randf() < 0.0012:
			pop = 1.0
		pop *= 0.985
		buf[i] = (lp * 0.45 + w * pop * 0.8) * (1.0 - t) * 0.8
	return buf


func _whoosh(dur: float) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var lp := 0.0
	var lp2 := 0.0
	for i in n:
		var t := float(i) / n
		var env := sin(t * PI) * sin(t * PI)
		var cut := 0.03 + 0.25 * env
		lp += (_rng.randf_range(-1.0, 1.0) - lp) * cut
		lp2 += (lp - lp2) * cut
		buf[i] = lp2 * env * 1.6
	return buf


## Vleugelklap: twee zware "fwump"-slagen vlak na elkaar (linker en rechter vleugel),
## gefilterde ruis met een lage dreun eronder.
func _flap() -> PackedFloat32Array:
	var dur := 0.55
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for hit in 2:
		var t0 := 0.02 + hit * 0.11
		var lp := 0.0
		var lp2 := 0.0
		var ph := 0.0
		for i in range(int(t0 * RATE), n):
			var t := float(i) / RATE - t0
			var env := exp(-t * 16.0) * minf(1.0, t * 300.0)
			if env < 0.001:
				break
			var cut := 0.02 + 0.12 * exp(-t * 25.0)
			lp += (_rng.randf_range(-1.0, 1.0) - lp) * cut
			lp2 += (lp - lp2) * cut
			ph += TAU * (95.0 - 40.0 * t) / RATE
			buf[i] += (lp2 * 3.2 + sin(ph) * 0.55) * env * (1.0 if hit == 0 else 0.85)
	return buf


func _trip() -> PackedFloat32Array:
	var dur := 1.0
	var n := int(dur * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var ph1 := 0.0
	var ph2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 300.0 + 500.0 * t + 120.0 * sin(t * 22.0)
		ph1 = fmod(ph1 + f / RATE, 1.0)
		ph2 = fmod(ph2 + f * 1.505 / RATE, 1.0)
		var env := minf(1.0, t * 20.0) * (1.0 - t / dur)
		buf[i] = (sin(ph1 * TAU) + 0.5 * sin(ph2 * TAU)) * env * 0.3
	return buf


static func _to_wav(buf: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = buf.size()
	return w


func _wav(buf: PackedFloat32Array) -> AudioStreamWAV:
	return _to_wav(buf)


# ================================================================ muziek
# Synthwave-loop, 100 BPM, Am – F – C – G (elk 2 maten), 8 maten.

const BPM := 100.0
const CHORDS := [
	[57, 60, 64],  # Am  (A C E)
	[53, 57, 60],  # F   (F A C)
	[48, 52, 55],  # C   (C E G)
	[55, 59, 62],  # G   (G B D)
]
const LEAD := [  # [stap (16e), lengte (16en), midi] — tweede helft van de loop
	[64, 6, 76], [70, 2, 74], [72, 8, 72], [80, 4, 71], [84, 4, 72], [88, 8, 74],
	[96, 6, 76], [102, 2, 79], [104, 8, 76], [112, 4, 74], [116, 4, 72], [120, 8, 71],
]


static func _midi(m: float) -> float:
	return 440.0 * pow(2.0, (m - 69.0) / 12.0)


func _render_music() -> void:
	var step := 60.0 / BPM / 4.0
	var steps := 128
	var n := int(steps * step * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var sstep := int(step * RATE)

	for bar2 in 4:
		var chord: Array = CHORDS[bar2]
		var c0 := bar2 * 32 * sstep
		# Pad: lange, zachte akkoorden met wat detune.
		_pad(buf, c0, 32 * sstep, chord)
		for st in 32:
			var at := c0 + st * sstep
			# Bas: 8sten, grondtoon met octaafsprongen.
			if st % 2 == 0:
				var bm: float = chord[0] - 24 + (12 if st % 8 == 6 else 0)
				_pluck(buf, at, int(sstep * 1.8), _midi(bm), "saw", 0.22, 6.0, 0.18)
			# Arpeggio: 16en door het akkoord, twee octaven omhoog.
			var arp: float = chord[[0, 1, 2, 1][st % 4]] + 12 + (12 if (st / 4) % 2 == 1 else 0)
			_pluck(buf, at, int(sstep * 0.95), _midi(arp), "pulse", 0.07, 14.0, 0.3)
			# Drums
			var beat := st % 16
			if beat == 0 or beat == 8:
				_kick(buf, at)
			if beat == 4 or beat == 12:
				_snare(buf, at, rng)
			if st % 2 == 0:
				_hat(buf, at, rng, 0.05 if st % 4 == 0 else 0.03)
	for l in LEAD:
		_pluck(buf, int(l[0]) * sstep, int(l[1]) * sstep, _midi(l[2]), "lead", 0.11, 1.2, 0.12)

	for i in n:
		buf[i] = tanh(buf[i] * 1.3) * 0.8
	var wav := _to_wav(buf, true)
	_music_ready.call_deferred(wav)


func _music_ready(wav: AudioStreamWAV) -> void:
	if _thread != null:
		_thread.wait_to_finish()
		_thread = null
	_synth = wav
	# Nog geen eigen nummer gekozen, of een plek zonder nummer: dan de synthwave-loop
	if _track == "?" or _track == "":
		_track = "?"
		play_music_for("")


## Speelt het nummer dat bij een plek hoort (sleutel uit MUSIC; onbekend of "" = synthwave-loop).
## Zachte overgang; hetzelfde nummer start niet opnieuw.
func play_music_for(place: String) -> void:
	var file: String = MUSIC.get(place, "")
	if file == _track and music_player.playing:
		return
	var st: AudioStream = null
	if file != "":
		var path := MUSIC_DIR + file + ".ogg"
		if ResourceLoader.exists(path):
			st = load(path)
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = true
	if st == null:
		file = ""
		st = _synth
	if st == null:
		_track = file  # synthwave is nog niet klaar; _music_ready start hem
		return
	_track = file
	print("muziek: ", file if file != "" else "synthwave-loop")
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	if music_player.playing:
		_fade.tween_property(music_player, "volume_db", -40.0, FADE)
	_fade.tween_callback(func() -> void:
		music_player.stream = st
		music_player.volume_db = -40.0
		music_player.play())
	_fade.tween_property(music_player, "volume_db", 0.0, FADE)


func _pluck(buf: PackedFloat32Array, at: int, length: int, f: float, wave: String, amp: float, decay: float, cut: float) -> void:
	var ph := 0.0
	var ph2 := 0.0
	var lp := 0.0
	var n := buf.size()
	for i in length:
		var idx := at + i
		if idx >= n:
			break
		var t := float(i) / RATE
		var env := minf(1.0, t * 300.0) * exp(-t * decay) * minf(1.0, float(length - i) / 300.0)
		ph = fmod(ph + f / RATE, 1.0)
		var s: float
		if wave == "lead":
			ph2 = fmod(ph2 + f * 1.006 / RATE, 1.0)
			var vib := 1.0 + 0.004 * sin(t * 33.0)
			s = (ph * 2.0 - 1.0) * 0.5 + (fmod(ph2 * vib, 1.0) * 2.0 - 1.0) * 0.5
		elif wave == "saw":
			s = ph * 2.0 - 1.0
		else:
			s = 1.0 if ph < 0.25 else -0.35
		lp += (s - lp) * cut
		buf[idx] += lp * env * amp


func _pad(buf: PackedFloat32Array, at: int, length: int, chord: Array) -> void:
	var fs := PackedFloat32Array()
	for m in chord:
		fs.append(_midi(m))
		fs.append(_midi(m) * 1.007)
	var phs := PackedFloat32Array()
	phs.resize(fs.size())
	var lp := 0.0
	for i in length:
		var idx := at + i
		if idx >= buf.size():
			break
		var s := 0.0
		for k in fs.size():
			phs[k] = fmod(phs[k] + fs[k] / RATE, 1.0)
			s += phs[k] * 2.0 - 1.0
		var t := float(i) / length
		lp += (s - lp) * (0.03 + 0.02 * sin(t * PI))
		var env := minf(1.0, t * 6.0) * minf(1.0, (1.0 - t) * 10.0)
		buf[idx] += lp * env * 0.035


func _kick(buf: PackedFloat32Array, at: int) -> void:
	var ph := 0.0
	for i in int(0.3 * RATE):
		var idx := at + i
		if idx >= buf.size():
			break
		var t := float(i) / RATE
		ph = fmod(ph + (45.0 + 110.0 * exp(-t * 30.0)) / RATE, 1.0)
		buf[idx] += sin(ph * TAU) * exp(-t * 9.0) * 0.5


func _snare(buf: PackedFloat32Array, at: int, rng: RandomNumberGenerator) -> void:
	var lp := 0.0
	for i in int(0.22 * RATE):
		var idx := at + i
		if idx >= buf.size():
			break
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.45
		buf[idx] += (lp * exp(-t * 16.0) * 0.32 + sin(t * 190.0 * TAU) * exp(-t * 30.0) * 0.2)


func _hat(buf: PackedFloat32Array, at: int, rng: RandomNumberGenerator, amp: float) -> void:
	var prev := 0.0
	for i in int(0.05 * RATE):
		var idx := at + i
		if idx >= buf.size():
			break
		var t := float(i) / RATE
		var nz := rng.randf_range(-1.0, 1.0)
		buf[idx] += (nz - prev) * exp(-t * 70.0) * amp
		prev = nz


## Kort radio-geruis met twee piepjes (verbinding met de Kestrel)
func _radio() -> PackedFloat32Array:
	var dur := 0.55
	var buf := PackedFloat32Array()
	buf.resize(int(dur * RATE))
	var lp := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.35)
		var noise := lp * 0.22 * (1.0 if t < 0.25 else maxf(0.0, 1.0 - (t - 0.25) * 5.0))
		var beep := 0.0
		if (t > 0.28 and t < 0.36) or (t > 0.42 and t < 0.5):
			beep = sin(TAU * 1250.0 * t) * 0.2
		buf[i] = noise + beep
	return buf


## Elektrische zap (bliksemspoel): ruis met harde aan/uit-stukjes.
## Magneetklem: een aanzwellend zuiggeluid. Ruis door een filter dat steeds verder opengaat,
## met een stijgende magnetische brom die steeds sneller wiebelt. Stopt abrupt (dan volgt de klap).
func _suck(dur: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(dur * RATE))
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var k := t / dur
		var a := 0.04 + 0.5 * k * k
		lp = lerpf(lp, randf_range(-1.0, 1.0), a)
		lp2 = lerpf(lp2, lp, a)
		ph += (70.0 + 520.0 * k * k) / RATE
		var wob := 0.6 + 0.4 * sin(TAU * (4.0 + 26.0 * k) * t)
		var env := (0.15 + 0.85 * k * k) * minf(1.0, float(buf.size() - i) / 120.0)
		buf[i] = (lp2 * 1.4 + sin(TAU * ph) * 0.35 * wob + sin(TAU * ph * 2.01) * 0.12) * env * 0.5
	return buf


## Magneetklem: de botsing. Harde krak, metalen klang en een diepe dreun.
func _slam() -> PackedFloat32Array:
	var dur := 0.8
	var buf := PackedFloat32Array()
	buf.resize(int(dur * RATE))
	var lp := 0.0
	var ph := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var crack := randf_range(-1.0, 1.0) * exp(-t * 60.0) * 0.9
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.1)
		ph += (90.0 - 50.0 * t / dur) / RATE
		var thud := (lp * 0.8 + sin(TAU * ph) * 0.8) * exp(-t * 5.5)
		var clang := (sin(TAU * 523.0 * t) + sin(TAU * 1307.0 * t) * 0.6 + sin(TAU * 2213.0 * t) * 0.35) * exp(-t * 9.0) * 0.25
		buf[i] = clampf((crack + thud + clang) * 0.6, -1.0, 1.0)
	return buf


func _zap() -> PackedFloat32Array:
	var dur := 0.18
	var buf := PackedFloat32Array()
	buf.resize(int(dur * RATE))
	for i in buf.size():
		var t := float(i) / RATE
		var gate := 1.0 if fmod(t * 90.0, 1.0) < 0.6 else 0.2
		buf[i] = randf_range(-1.0, 1.0) * 0.35 * gate * (1.0 - t / dur) + sin(TAU * 140.0 * t) * 0.15 * (1.0 - t / dur)
	return buf


## Korte, lichte energiepuls: een zachte bas-klap met neerwaartse toon en een luchtstoot.
## Geen langdurig explosiegeluid; hoorbaar naast het motor- en wapengeluid.
func _shockwave_sfx() -> PackedFloat32Array:
	var dur := 0.23
	var buf := PackedFloat32Array()
	buf.resize(int(dur * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1987
	var phase := 0.0
	var lp := 0.0
	var hp := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var k := t / dur
		phase += lerpf(245.0, 76.0, 1.0 - pow(1.0 - k, 2.0)) / RATE
		var env := minf(1.0, t / 0.008) * exp(-t * 15.0) * minf(1.0, (dur - t) / 0.035)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		hp = lerpf(hp, lp, 0.05)
		var pulse := sin(TAU * phase) * 0.47 + sin(TAU * phase * 2.0) * 0.12
		var air := (lp - hp) * 0.32 * exp(-t * 9.0)
		buf[i] = (pulse + air) * env
	return buf


## Explosie: lage dreun + ruis die wegsterft.
func _boom(dur: float) -> PackedFloat32Array:
	var buf := PackedFloat32Array()
	buf.resize(int(dur * RATE))
	var lp := 0.0
	var ph := 0.0
	for i in buf.size():
		var t := float(i) / RATE
		var env := exp(-t * 6.0 / dur)
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.12)
		ph += (70.0 - 40.0 * t / dur) / RATE
		buf[i] = (lp * 0.9 + sin(TAU * ph) * 0.6) * env * 0.6
	return buf
