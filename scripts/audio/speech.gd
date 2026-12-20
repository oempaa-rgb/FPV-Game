class_name Speech
extends RefCounted
## Voorzichtige laag rond de Windows-spraak (DisplayServer.tts_*).
##
## Sinds Godot 4.5 gebruikt Windows een nieuwe spraakmotor, en daar zijn crashes van bekend die
## níets in de log schrijven. Daarom praten we er zo weinig mogelijk tegen:
## - de lijst met stemmen wordt maar één keer opgevraagd;
## - "stop" alleen als er volgens ons echt iets gezegd wordt;
## - nooit stop en meteen weer spreken in hetzelfde moment (minstens 0,25 s ertussen);
## - of er nog gesproken wordt, schatten we zelf in plaats van elke frame de spraakmotor te vragen;
## - waarden (volume, toonhoogte, snelheid) blijven binnen de toegestane grenzen.

static var _voices: PackedStringArray = []
static var _checked := false
static var _until_ms := 0
static var _last_stop_ms := -100000
static var _pending: Dictionary = {}


## Mag er gesproken worden? (instelling aan, project staat het toe, en er is een Engelse stem)
static func available() -> bool:
	if GameState.diagnostic_no_tts or not GameState.lore_voice or DisplayServer.get_name() == "headless":
		return false
	if not ProjectSettings.get_setting("audio/general/text_to_speech", false):
		return false
	if not _checked:
		_checked = true
		GameState.crumb("spraak: stemmen opvragen")
		_voices = DisplayServer.tts_get_voices_for_language("en")
	return not _voices.is_empty()


static func voice(index: int) -> String:
	if _voices.is_empty():
		return ""
	return _voices[absi(index) % _voices.size()]


static func speak(text: String, voice_id: String, volume: float, pitch: float, rate: float) -> void:
	if text.strip_edges() == "" or voice_id == "" or not available():
		return
	stop()
	var now := Time.get_ticks_msec()
	if now - _last_stop_ms < 250:
		# Net gestopt: even wachten, dan pas de nieuwe zin (zie poll())
		_pending = {text = text, voice = voice_id, volume = volume, pitch = pitch, rate = rate}
		_until_ms = now + 400 + _estimate(text, rate)
		return
	_do_speak(text, voice_id, volume, pitch, rate)


## Elke frame aanroepen door wie spraak gebruikt: start een uitgestelde zin.
static func poll() -> void:
	if _pending.is_empty():
		return
	if Time.get_ticks_msec() - _last_stop_ms < 250:
		return
	var p := _pending
	_pending = {}
	_do_speak(String(p.text), String(p.voice), float(p.volume), float(p.pitch), float(p.rate))


static func speaking() -> bool:
	return Time.get_ticks_msec() < _until_ms


static func stop() -> void:
	_pending = {}
	if Time.get_ticks_msec() < _until_ms:
		GameState.crumb("spraak: stop")
		DisplayServer.tts_stop()
		_last_stop_ms = Time.get_ticks_msec()
	_until_ms = 0


static func _do_speak(text: String, voice_id: String, volume: float, pitch: float, rate: float) -> void:
	var vol := clampi(int(volume), 0, 100)
	var pit := clampf(pitch, 0.5, 1.8)
	var rat := clampf(rate, 0.5, 2.0)
	GameState.crumb("spraak: \"%s\"" % text.left(40))
	DisplayServer.tts_speak(text, voice_id, vol, pit, rat, 0, false)
	_until_ms = Time.get_ticks_msec() + _estimate(text, rat)


## Ongeveer hoe lang een zin duurt: ~15 tekens per seconde, plus een kleine marge.
static func _estimate(text: String, rate: float) -> int:
	return int(text.length() / (15.0 * rate) * 1000.0) + 300
