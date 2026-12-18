class_name MultiplayerScreen
extends Control
## Multiplayer-lobby: kies DOGFIGHT of RACE en een map, en HOST (je krijgt een code van 4 letters)
## of JOIN (typ de code van je vriend). Zodra jullie allebei binnen zijn, start de host het potje.
## Het serveradres staat onderaan (eenmalig invullen na het online zetten van server/).

signal start_match(mp: Dictionary)
signal back

const DOG_MAPS := ["bando", "school", "island", "utopia", "living"]
const RACE_MAPS := ["living", "school", "island", "utopia"]

var mode := "dogfight"
var map_id := "bando"
var _status: Label
var _code_lbl: Label
var _code_edit: LineEdit
var _url_edit: LineEdit
var _maps_box: HBoxContainer
var _mode_btns: Dictionary = {}
var _map_btns: Dictionary = {}
var _host_btn: Button
var _waiting := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.05)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 60 if side in ["left", "right"] else 40)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	v.add_child(UI.neon_label("MULTIPLAYER", 48, Color("3dd6ff")))
	v.add_child(UI.label("1v1 against a friend online. One of you hosts and shares the 4-letter code, the other joins.", 16, UI.DIM))

	# Modus
	var mr := UI.hbox(12)
	for md: String in ["dogfight", "race"]:
		var txt := "⚔  DOGFIGHT  ·  first to 5 kills" if md == "dogfight" else "🏁  RACE  ·  same track, bumping allowed"
		var b := UI.button(txt, func() -> void: _set_mode(md), 20)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mr.add_child(b)
		_mode_btns[md] = b
	v.add_child(mr)
	v.add_child(UI.label("MAP", 16, UI.DIM))
	_maps_box = UI.hbox(10)
	v.add_child(_maps_box)

	# Host
	var hr := UI.hbox(12)
	_host_btn = UI.button("HOST GAME", _host, 24)
	_host_btn.custom_minimum_size = Vector2(260, 0)
	MainMenu._accent_button(_host_btn, Color("3dd6ff"))
	hr.add_child(_host_btn)
	_code_lbl = UI.neon_label("", 44, Color(1.0, 0.85, 0.3))
	hr.add_child(_code_lbl)
	v.add_child(hr)

	# Join
	var jr := UI.hbox(12)
	_code_edit = LineEdit.new()
	_code_edit.placeholder_text = "CODE"
	_code_edit.max_length = 4
	_code_edit.custom_minimum_size = Vector2(160, 48)
	_code_edit.add_theme_font_size_override("font_size", 28)
	_code_edit.text_submitted.connect(func(_t: String) -> void: _join())
	jr.add_child(_code_edit)
	var jb := UI.button("JOIN GAME", _join, 24)
	jb.custom_minimum_size = Vector2(260, 0)
	jr.add_child(jb)
	v.add_child(jr)

	_status = UI.label("Your drone from the garage is the one you fly. Dash: full throttle, let go, full throttle again.", 17, Color(0.8, 0.85, 1.0))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(_status)

	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)

	# Server
	var sr := UI.hbox(10)
	sr.add_child(UI.label("SERVER", 14, UI.DIM))
	_url_edit = LineEdit.new()
	_url_edit.text = Net.url
	_url_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_url_edit.text_submitted.connect(func(t: String) -> void:
		Net.save_url(t)
		_status.text = "Server saved")
	sr.add_child(_url_edit)
	var sv := UI.button("SAVE", func() -> void:
		Net.save_url(_url_edit.text)
		_status.text = "Server saved", 14)
	sr.add_child(sv)
	v.add_child(sr)
	v.add_child(UI.button("◀  BACK", func() -> void:
		Net.leave()
		back.emit(), 20))

	Net.status.connect(_on_status)
	Net.failed.connect(_on_failed)
	Net.room_made.connect(_on_room)
	Net.peer_joined.connect(_on_peer_joined)
	Net.joined.connect(_on_joined)
	Net.message.connect(_on_msg)
	Net.peer_left.connect(func() -> void:
		_status.text = "Your friend left the lobby.")
	_set_mode("dogfight")


func _exit_tree() -> void:
	for sig: Signal in [Net.status, Net.failed, Net.room_made, Net.peer_joined, Net.joined, Net.message]:
		for c: Dictionary in sig.get_connections():
			if (c.callable as Callable).get_object() == self:
				sig.disconnect(c.callable)
	for c: Dictionary in Net.peer_left.get_connections():
		if (c.callable as Callable).get_object() == self:
			Net.peer_left.disconnect(c.callable)


func _set_mode(md: String) -> void:
	mode = md
	for k: String in _mode_btns:
		MainMenu._accent_button(_mode_btns[k], Color("3dd6ff"), k == md)
	var maps: Array = DOG_MAPS if md == "dogfight" else RACE_MAPS
	if not map_id in maps:
		map_id = maps[0]
	for c in _maps_box.get_children():
		c.queue_free()
	_map_btns.clear()
	for id: String in maps:
		var l := LevelDefs.get_level(id)
		var b := UI.button("%s  %s" % [l.get("icon", ""), l.get("name", id)], func() -> void: _set_map(id), 16)
		_maps_box.add_child(b)
		_map_btns[id] = b
	_set_map(map_id)


func _set_map(id: String) -> void:
	map_id = id
	for k: String in _map_btns:
		MainMenu._accent_button(_map_btns[k], Color(1.0, 0.85, 0.3), k == id)


func _my_info() -> Dictionary:
	return {name = "RIVAL", build = GameState.build_ids.duplicate()}


func _host() -> void:
	_waiting = true
	_code_lbl.text = ""
	Net.host(_my_info().merged({mode = mode, map = map_id}))
	_status.text = "Making a game…"


func _join() -> void:
	var c := _code_edit.text.strip_edges().to_upper()
	if c.length() != 4:
		_status.text = "Type the 4-letter code of your friend."
		return
	Net.join(c, _my_info())
	_status.text = "Joining %s…" % c


func _on_status(t: String) -> void:
	_status.text = t


func _on_failed(t: String) -> void:
	_status.text = "⚠  " + t
	_waiting = false


func _on_room(code: String) -> void:
	_code_lbl.text = code
	_status.text = "Give this code to your friend. Waiting for them to join…"
	Sound.play("ding")


## Host: de vriend is binnen. Iedereen vliegt op de schaal van de host-drone.
func _on_peer_joined(_info: Dictionary) -> void:
	_status.text = "Your friend joined! Starting…"
	Sound.play("checkpoint")
	var l := LevelDefs.get_level(map_id)
	var sc := float(l.get("scale", 1.0))
	if l.get("scale_by_build", false):
		sc = TrickLessons.TIER_SCALE.get(GameState.current_build().tier(), 1.0)
	var mp := {mode = mode, map = map_id, scale = sc}
	Net.send({t = "start", mp = mp})
	await get_tree().create_timer(0.4).timeout
	start_match.emit(mp.merged({host = true}))


func _on_joined(info: Dictionary) -> void:
	_status.text = "Joined! Waiting for the host to start… (%s · %s)" % [String(info.get("mode", "")).to_upper(), String(info.get("map", ""))]


func _on_msg(m: Dictionary) -> void:
	if String(m.get("t", "")) == "start" and not Net.is_host:
		var mp: Dictionary = m.mp
		start_match.emit(mp.merged({host = false}))
