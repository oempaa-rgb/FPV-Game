class_name Garage
extends Control
## Drone bouwen: onderdelen kiezen en nieuwe onderdelen kopen.

signal back

var _content: VBoxContainer


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	for c in get_children():
		c.queue_free()
	var vb := UI.screen(self, 1100.0)
	vb.add_child(UI.label("GARAGE", 44, UI.ACCENT))
	vb.add_child(UI.label("Credits: %d" % GameState.credits, 22, Color("ffe066")))

	var cols := UI.hbox(30)
	vb.add_child(cols)

	# --- Links: huidige build ---
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 480
	left.add_theme_constant_override("separation", 8)
	cols.add_child(left)
	left.add_child(UI.label("Jouw drone", 26))
	for slot in DronePart.SLOTS:
		var row := UI.hbox()
		var l := UI.label(DronePart.SLOT_LABELS[slot], 18, UI.DIM)
		l.custom_minimum_size.x = 100
		row.add_child(l)
		var opt := OptionButton.new()
		opt.custom_minimum_size.x = 340
		opt.add_theme_font_size_override("font_size", 18)
		var current: String = GameState.build_ids.get(slot, "")
		var ids: Array[String] = []
		for p in PartsCatalog.for_slot(slot):
			if GameState.owns(p.id):
				var tag := "" if p.size_class == "" else "  [%s]" % p.size_label()
				opt.add_item(p.display_name + tag)
				ids.append(p.id)
				if p.id == current:
					opt.select(ids.size() - 1)
		opt.item_selected.connect(func(idx: int) -> void:
			GameState.equip(ids[idx])
			_rebuild.call_deferred())
		row.add_child(opt)
		left.add_child(row)

	var build := GameState.current_build()
	var err := build.validate()
	left.add_child(HSeparator.new())
	if err != "":
		var el := UI.label("⚠ " + err, 18, UI.BAD)
		el.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		left.add_child(el)
	else:
		var stats := [
			"Gewicht: %.0f g" % (build.mass_kg() * 1000.0),
			"Max thrust: %.0f g" % (build.max_thrust_n() / DroneBuild.GRAVITY * 1000.0),
			"Thrust/gewicht: %.1f : 1" % build.twr(),
			"Vliegtijd (zweven): ±%d:%02d" % [int(build.est_flight_time_s() / 60.0), int(build.est_flight_time_s()) % 60],
			"Camera: %d° FOV, %d° tilt" % [int(build.camera_fov()), int(build.camera_tilt())],
			"Crashbestendig tot: %.0f km/h" % (build.crash_speed() * 3.6),
		]
		for s: String in stats:
			left.add_child(UI.label(s, 18))

	var row_btn := UI.hbox()
	row_btn.add_child(UI.button("Terug", func() -> void: back.emit()))
	left.add_child(row_btn)

	# --- Rechts: shop ---
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UI.label("Shop", 26))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	var parts: Array = PartsCatalog.all().values()
	parts.sort_custom(func(a: DronePart, b: DronePart) -> bool:
		if a.tier != b.tier:
			return a.tier < b.tier
		if a.slot != b.slot:
			return DronePart.SLOTS.find(a.slot) < DronePart.SLOTS.find(b.slot)
		return a.price < b.price)
	var last_tier := 0
	for p: DronePart in parts:
		if GameState.owns(p.id):
			continue
		if p.tier != last_tier:
			last_tier = p.tier
			var locked := p.tier > GameState.unlocked_tier
			list.add_child(UI.label("Tier %d – %s%s" % [p.tier, LevelDefs.TIER_NAMES.get(p.tier, ""),
				"  🔒" if locked else ""], 20, UI.DIM if locked else UI.TEXT))
		var r := UI.hbox()
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(UI.label("%s  (%s)" % [p.display_name, p.slot_label()], 18))
		var detail := p.stat_line()
		if p.description != "":
			detail += "  –  " + p.description
		var dl := UI.label(detail, 14, UI.DIM)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info.add_child(dl)
		r.add_child(info)
		var buy := UI.button("%d cr" % p.price, _buy.bind(p.id), 16)
		buy.custom_minimum_size.x = 110
		buy.disabled = not GameState.can_buy(p.id)
		r.add_child(buy)
		list.add_child(r)


func _buy(id: String) -> void:
	if GameState.buy(id):
		_rebuild.call_deferred()
