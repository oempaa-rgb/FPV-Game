class_name MultiplayerScreen
extends Control
## Multiplayer-lobby: kies DOGFIGHT of RACE en een map, en HOST (je krijgt een code van 4 letters)
## of JOIN (typ de code van je vriend). Zodra jullie allebei binnen zijn, start de host het potje.
## Het serveradres staat onderaan (eenmalig invullen na het online zetten van server/).

signal start_match(mp: Dictionary)
signal back

const DOG_MAPS := ["bando", "school", "island", "utopia", "living"]
const RACE_MAPS := ["circuit", "tt_prairie", "tt_gym", "tt_whoop", "living", "school", "island", "utopia"]
const COOP_MAPS := ["coop_relay"]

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
var _build_lbl: Label
var _saved_opt: OptionButton
var _name_edit: LineEdit
var _garage: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UI.theme()
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.025, 0.05)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	UI.backdrop(self, UI.BLUE).modulate.a = 0.7
	move_child(bg, 0)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 60 if side in ["left", "right"] else 40)
	add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	v.add_child(UI.neon_label("MULTIPLAYER", 48, Color("3dd6ff")))
	v.add_child(UI.label("Fly with a friend online. Host a game and share the 4-letter code.", 16, UI.DIM))

	# Modus
	var mr := UI.hbox(12)
	for md: String in ["dogfight", "race", "coop"]:
		var txt := "⚔  DOGFIGHT" if md == "dogfight" else ("🏁  RACE" if md == "race" else "🔗  CO-OP")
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

	_status = UI.label("Your drone from the garage is the one you fly. Dogfight dash: full throttle, let go, full throttle again.", 17, Color(0.8, 0.85, 1.0))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	v.add_child(_status)

	# Loadout: gear kiezen (ook terwijl je op je tegenstander wacht) en builds met een naam bewaren
	v.add_child(UI.label("LOADOUT", 16, UI.DIM))
	var lr := UI.hbox(10)
	_build_lbl = UI.label("", 17, Color(1.0, 0.85, 0.3))
	_build_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_lbl.clip_text = true
	lr.add_child(_build_lbl)
	var gb := UI.button("🔧  GARAGE", _open_garage, 18)
	MainMenu._accent_button(gb, Color(1.0, 0.85, 0.3))
	lr.add_child(gb)
	v.add_child(lr)
	var br := UI.hbox(10)
	_saved_opt = OptionButton.new()
	_saved_opt.custom_minimum_size = Vector2(260, 40)
	_saved_opt.add_theme_font_size_override("font_size", 16)
	br.add_child(_saved_opt)
	br.add_child(UI.button("LOAD", _load_build, 16))
	br.add_child(UI.button("DELETE", _delete_build, 16))
	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "build name"
	_name_edit.max_length = 20
	_name_edit.custom_minimum_size = Vector2(220, 40)
	_name_edit.text_submitted.connect(func(_t: String) -> void: _save_build())
	br.add_child(_name_edit)
	br.add_child(UI.button("💾  SAVE BUILD", _save_build, 16))
	v.add_child(br)
	_refresh_builds()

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
	var maps: Array = DOG_MAPS if md == "dogfight" else (RACE_MAPS if md == "race" else COOP_MAPS)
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


## Korte samenvatting van je huidige drone.
func _refresh_builds() -> void:
	var b := GameState.current_build()
	var parts: PackedStringArray = []
	for slot: Variant in GameState.build_ids.keys():
		var pd := PartsCatalog.get_part(String(GameState.build_ids[slot]))
		if pd != null:
			parts.append(pd.display_name)
	_build_lbl.text = ("Flying: " + " · ".join(parts)) if b.is_valid() else "⚠  Your drone is not complete: open the garage"
	_saved_opt.clear()
	var names: Array = GameState.saved_builds.keys()
	names.sort()
	if names.is_empty():
		_saved_opt.add_item("(no saved builds)")
		_saved_opt.disabled = true
	else:
		_saved_opt.disabled = false
		for n: String in names:
			_saved_opt.add_item(n)


func _sel_name() -> String:
	if _saved_opt.disabled or _saved_opt.selected < 0:
		return ""
	return _saved_opt.get_item_text(_saved_opt.selected)


func _save_build() -> void:
	var n := _name_edit.text.strip_edges()
	if n == "":
		_status.text = "Type a name for this build first."
		return
	GameState.save_build_as(n)
	_name_edit.text = ""
	_refresh_builds()
	for i in _saved_opt.item_count:
		if _saved_opt.get_item_text(i) == n.left(20):
			_saved_opt.select(i)
	_status.text = "Build saved as \"%s\"." % n.left(20)
	Sound.play("ding")


func _load_build() -> void:
	var n := _sel_name()
	if n == "" or not GameState.load_saved_build(n):
		return
	_refresh_builds()
	_status.text = "Loaded build \"%s\"." % n
	Sound.play("click")


func _delete_build() -> void:
	var n := _sel_name()
	if n == "":
		return
	GameState.delete_saved_build(n)
	_refresh_builds()
	_status.text = "Deleted build \"%s\"." % n


## De garage als laag over de lobby: de verbinding (en het wachten op je tegenstander) loopt door.
func _open_garage() -> void:
	if _garage != null and is_instance_valid(_garage):
		return
	_garage = Garage.new()
	add_child(_garage)
	_garage.back.connect(func() -> void:
		_garage.queue_free()
		_garage = null
		_refresh_builds())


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
