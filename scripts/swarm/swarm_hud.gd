class_name SwarmHUD
extends CanvasLayer
## Scherm-info van de zwerm-survival: HP, energie (XP), golf + tijd, richtkruis, de gele
## richtcirkel van de Richtkop, vierkantjes om doelwitten, rode pijlen aan de rand voor vijanden
## die je niet ziet (achter/naast je), en het keuzemenu bij een level-up.

var game: SwarmGame
var overlay: Overlay
var info: Label
var lvl_label: Label
var weap_label: Label
var boss_label: Label
var choice_root: Control
var cards: Array[PanelContainer] = []
var slot_bar: SlotBar
var _choices: Array = []
var _sel := 0
var _hold := 0.0
var _yaw_hold := 0.0
var reroll_btns: Array[Button] = []
var _thr_armed := false
var _roll_latch := false
var _pitch_latch := false
var _boost := 0.0
var _over := false
# Pixel-art web over het beeld als je vastzit: cel -> soort (1 draad, 2 schaduw, 3 dauw, 4 glans)
var _web_cells := {}
var _web_px := 6.0
var _web_ctr := Vector2.ZERO
var _web_r := 1.0
var _web_rng := RandomNumberGenerator.new()


class Overlay:
	extends Control
	var hud: SwarmHUD

	func _draw() -> void:
		hud.draw_overlay(self)


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay = Overlay.new()
	overlay.hud = self
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	info = UI.label("", 22, UI.TEXT, 5)
	info.set_anchors_preset(Control.PRESET_CENTER_TOP)
	info.position = Vector2(-300, 16)
	info.size = Vector2(600, 30)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(info)
	lvl_label = UI.label("", 16, Color(0.4, 1.0, 0.85), 4)
	lvl_label.position = Vector2(14, 12)
	add_child(lvl_label)
	weap_label = UI.label("", 18, Color(1.0, 0.85, 0.3), 4)
	weap_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	weap_label.position = Vector2(16, -330)
	weap_label.size = Vector2(320, 30)
	weap_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	add_child(weap_label)
	boss_label = UI.label("", 18, Color(1.0, 0.4, 0.35), 5)
	boss_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	boss_label.position = Vector2(-300, 52)
	boss_label.size = Vector2(600, 26)
	boss_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(boss_label)
	_build_choices()


func _process(delta: float) -> void:
	if game == null:
		return
	_boost = maxf(0.0, _boost - delta)
	var g := game
	var t := int(g.time)
	info.text = "%s     %d:%02d     %d kills" % [g.hud_head() if g.has_method("hud_head") else "WAVE %d" % g.wave, t / 60, t % 60, g.kills]
	lvl_label.text = "LV %d" % g.lvl
	weap_label.text = "TRICK BOOST!" if g.trick_boost > 0.0 and not g.insect_army_enabled() else ""
	boss_label.text = g.boss.display_name() if g.boss != null else ""
	if choice_root.visible:
		_choice_input(delta)
		slot_bar.queue_redraw()
	overlay.queue_redraw()


func boost_flash() -> void:
	_boost = 0.5


func game_over() -> void:
	_over = true
	choice_root.visible = false


# ------------------------------------------------------------------ tekenen

## Sweep Laser, zonder tekst: een draaiende stippelring rond het vizier = laser klaar
## (auto-aim-gebied). Tijdens het locken verschijnen om het doelwit 3 buitenaardse vormen,
## elk met een witte flits (tegelijk met de 3 knippers): 1) een ring met runen-tandjes,
## 2) hoekige [ ]-klauwen met inkepingen, 3) een draaiende driehoek met haakpunten die
## dichtknijpt. Alle drie staan = vuren; dan pulseren ze en tolt de driehoek.
func _draw_beam_lock(c: Control, cam: Camera3D, _font: Font) -> void:
	var g := game
	if not g.weapons.has("beam"):
		return
	var mid := c.size * 0.5
	var t := Time.get_ticks_msec() * 0.001
	var red := Color(1.0, 0.22, 0.2)
	# Project the exact central cone, including the game's fisheye mapping.
	var slope := tan(deg_to_rad(float(SwarmUpgrades.stats("beam", int(g.weapons.beam)).aim)))
	if g.beam_seek or g.beam_lock_t > 0.0:
		var pulse := (0.3 + 0.2 * sin(t * 6.0)) if g.beam_seek else 0.24
		var segs := 18
		for i in segs:
			var a0 := TAU * i / segs + t * 0.8
			var pts := PackedVector2Array()
			for j in 5:
				var a := a0 + TAU / segs * 0.55 * j / 4.0
				var edge := cam.global_transform * Vector3(cos(a) * slope, sin(a) * slope, -1.0)
				pts.append(_to_screen(cam, edge))
			c.draw_polyline(pts, Color(red, pulse), 1.5, true)
		if g.beam_seek:
			for q in 3:
				var an := t * -1.3 + q * TAU / 3.0
				var edge := cam.global_transform * Vector3(cos(an) * slope, sin(an) * slope, -1.0)
				var sp := _to_screen(cam, edge)
				var d := (sp - mid).normalized()
				var tv := Vector2(-d.y, d.x)
				var p := sp + d * 7.0
				c.draw_colored_polygon(PackedVector2Array([p - d * 6.0, p + tv * 3.5, p + d * 1.5, p - tv * 3.5]), Color(red, pulse + 0.25))
			return
	if g.beam_lock_t <= 0.0 and g.beam_t <= 0.0:
		return
	var tp: Variant = g.beam_aim_point()
	if tp == null or cam.is_position_behind(tp):
		return
	var sp := _to_screen(cam, tp)
	var firing := g.beam_lock_t <= 0.0
	var k := 1.0 if firing else 1.0 - g.beam_lock_t / g.BEAM_LOCK_TIME
	# Dunne lijn van het vizier naar het doelwit zolang hij lockt
	if not firing:
		c.draw_line(mid, sp, Color(red, 0.15 + 0.25 * k), 1.0)
	for n in 3:
		var at := (n + 0.5) / 3.5
		if k < at:
			break
		var age := (k - at) * g.BEAM_LOCK_TIME   # seconden sinds deze vorm verscheen
		var pop := clampf(age / 0.12, 0.0, 1.0)  # inklap-animatie
		var flash := age < 0.07 and not firing
		var col := Color(1, 1, 1, 1) if flash else Color(red, 0.85 if not firing else 0.7 + 0.3 * sin(t * 25.0 + n))
		match n:
			0: _lock_ring(c, sp, lerpf(70.0, 38.0, pop), t, col)
			1: _lock_claws(c, sp, lerpf(54.0, 28.0, pop), col)
			2: _lock_tri(c, sp, lerpf(46.0, 18.0, pop), t * (7.0 if firing else 1.5), col)


## Lure Mines: één lichtblauwe cirkel op de grond (volgt de grond), altijd zichtbaar op 50%;
## vlak voor het gooien knippert hij en schuiven de klauwtekens naar binnen.
func _draw_mine_zones(c: Control, cam: Camera3D) -> void:
	var g := game
	if g.mine_zones.is_empty():
		return
	var aiming := g.mine_aim_t > 0.0
	var k := 1.0 - g.mine_aim_t / g.MINE_AIM_TIME if aiming else 0.0
	# Altijd zichtbaar op 50%; tijdens het richten snel knipperen (fel ↔ zwak)
	var a := 0.5
	if aiming:
		a = 1.0 if fmod(g.time * 10.0, 1.0) < 0.5 else 0.3
	var col := Color(0.55, 0.88, 1.0, a)
	for z: Dictionary in g.mine_zones:
		var ring: PackedVector3Array = z.ring
		var pts := PackedVector2Array()
		for q: Vector3 in ring:
			if cam.is_position_behind(q):
				pts.clear()
				break
			pts.append(_to_screen(cam, q))
		if pts.size() < 3:
			continue
		var ctr := Vector2.ZERO
		for q in pts:
			ctr += q
		ctr /= pts.size()
		c.draw_polyline(pts, Color(col, a * 0.25), 5.0)
		c.draw_polyline(pts, col, 1.8)
		# Drie klauwtekens op de ring die meedraaien en naar binnen schuiven
		var n := pts.size() - 1
		for j in 3:
			var idx := (int(g.time * 6.0) + j * n / 3) % n
			var p := pts[idx]
			var inw := (ctr - p).normalized()
			var tv := inw.orthogonal()
			var tip := p + inw * lerpf(2.0, 9.0, k)
			c.draw_polyline(PackedVector2Array([p - inw * 4.0 + tv * 5.0, tip, p - inw * 4.0 - tv * 5.0]), Color(0.75, 0.95, 1.0, a), 2.0)


## Tesla Coil: dunne paarse cirkel = binnen deze cirkel lockt hij niet (alleen als er geen
## Richtkop-cirkel is). Tijdens het locken: per doelwit een draaiende zeshoekige bliksemrune
## die dichtklapt met een witte flits, en een flakkerende stippellijn die het pad van de
## bliksem van doelwit naar doelwit voorspelt.
func _draw_tesla_lock(c: Control, cam: Camera3D) -> void:
	var g := game
	if not g.weapons.has("tesla"):
		return
	var sz := c.size
	var mid := sz * 0.5
	var t := g.time
	var vio := Color(0.72, 0.55, 1.0)
	if not g.weapons.has("smart") and (g.tesla_seek or g.tesla_lock_t > 0.0):
		var half_v := deg_to_rad(cam.fov) * 0.5
		var r := GameState.fisheye_point(mid + Vector2(tan(deg_to_rad(g.tesla_inner_deg())) / tan(half_v) * sz.y * 0.5, 0), sz).x - mid.x
		c.draw_arc(mid, r, 0, TAU, 64, Color(vio, 0.22 + 0.1 * sin(t * 4.0)), 1.5)
	if g.tesla_lock_t <= 0.0 or g.tesla_locks.is_empty():
		return
	var k := 1.0 - g.tesla_lock_t / g.TESLA_LOCK_TIME
	var prev := Vector2(mid.x, sz.y * 0.92)
	for L: Dictionary in g.tesla_locks:
		if k < float(L.at):
			continue
		var p: Vector3 = L.p
		if cam.is_position_behind(p):
			continue
		var sp := _to_screen(cam, p)
		var age := (k - float(L.at)) * g.TESLA_LOCK_TIME
		var pop := clampf(age / 0.14, 0.0, 1.0)
		var e3 := 1.0 - pow(1.0 - pop, 3.0)
		var col := Color.WHITE if age < 0.06 else Color(vio, 0.9)
		# Voorspeld bliksempad: flakkerende zigzag-stippellijn
		var seg := 9
		var last := prev
		for j in range(1, seg + 1):
			var q := prev.lerp(sp, float(j) / seg)
			if j < seg:
				var n := (sp - prev).orthogonal().normalized()
				q += n * sin(t * 40.0 + j * 2.3 + float(L.i)) * 5.0
			if j % 2 == 1:
				c.draw_line(last, q, Color(vio, 0.35 + 0.25 * k), 1.5)
			last = q
		prev = sp
		# Zeshoekige rune die draait en dichtklapt
		var r := lerpf(64.0, 28.0, e3)
		var rot := (1.0 - e3) * PI + t * 1.5
		var hexp := PackedVector2Array()
		for q in 7:
			var an := rot + q * TAU / 6.0
			hexp.append(sp + Vector2(cos(an), sin(an)) * r)
		c.draw_polyline(hexp, Color(col, col.a * 0.35), 6.0)
		c.draw_polyline(hexp, col, 2.0)
		# Drie bliksemtanden die naar binnen prikken
		for q in 3:
			var an := -rot * 1.3 + q * TAU / 3.0
			var d := Vector2(cos(an), sin(an))
			var tv := d.orthogonal()
			var o := sp + d * (r + 10.0)
			c.draw_polyline(PackedVector2Array([o, o - d * 8.0 + tv * 6.0, o - d * 12.0 - tv * 5.0, o - d * 20.0]), col, 2.5)
		# Kern: knipperend puntje dat sneller pulseert naarmate de lock vol raakt
		var pr := 3.0 + 2.0 * sin(t * (12.0 + 30.0 * k))
		c.draw_circle(sp, maxf(1.5, pr), Color(1.0, 0.95, 1.0, 0.9))


## Vorm 1: ring met runen-tandjes die langzaam draait
func _lock_ring(c: Control, p: Vector2, r: float, t: float, col: Color) -> void:
	c.draw_arc(p, r, 0, TAU, 40, col, 2.0)
	for i in 6:
		var an := t * 0.9 + i * TAU / 6.0
		var d := Vector2(cos(an), sin(an))
		var tv := Vector2(-d.y, d.x)
		var ln := 9.0 if i % 2 == 0 else 5.0
		c.draw_line(p + d * r, p + d * (r - ln), col, 2.5)
		if i % 2 == 0:
			c.draw_line(p + d * (r + 5.0) - tv * 4.0, p + d * (r + 5.0) + tv * 4.0, col, 2.0)


## Vorm 2: hoekige [ ]-klauwen met een inkeping en een spoortje naar buiten
func _lock_claws(c: Control, p: Vector2, h: float, col: Color) -> void:
	for sx: float in [-1.0, 1.0]:
		var x := p.x + sx * h
		var pts := PackedVector2Array([
			Vector2(x - sx * 10.0, p.y - h * 0.9), Vector2(x, p.y - h * 0.6),
			Vector2(x, p.y - h * 0.18), Vector2(x - sx * 6.0, p.y),
			Vector2(x, p.y + h * 0.18), Vector2(x, p.y + h * 0.6),
			Vector2(x - sx * 10.0, p.y + h * 0.9)])
		c.draw_polyline(pts, col, 3.0)
		c.draw_line(Vector2(x + sx * 4.0, p.y), Vector2(x + sx * 12.0, p.y), col, 2.0)


## Vorm 3: driehoek van drie haakpunten die naar het midden knijpen
func _lock_tri(c: Control, p: Vector2, r: float, spin: float, col: Color) -> void:
	for q in 3:
		var an := spin + q * TAU / 3.0 - PI * 0.5
		var d := Vector2(cos(an), sin(an))
		var tv := Vector2(-d.y, d.x)
		var tip := p + d * r
		# Haak: punt naar binnen, met een omgekrulde staart
		c.draw_colored_polygon(PackedVector2Array([tip - d * 8.0, tip + tv * 6.0 + d * 6.0, tip + d * 3.0, tip - tv * 6.0 + d * 6.0]), col)
		c.draw_polyline(PackedVector2Array([tip + d * 4.0, tip + d * 13.0, tip + d * 16.0 + tv * 7.0]), col, 2.0)


func _to_screen(cam: Camera3D, p: Vector3) -> Vector2:
	var vp := cam.get_viewport().get_visible_rect().size
	var sc := overlay.size / vp
	return GameState.fisheye_point(cam.unproject_position(p) * sc, overlay.size)


func draw_overlay(c: Control) -> void:
	var g := game
	if g == null:
		return
	var sz := c.size
	var mid := sz * 0.5
	var font := ThemeDB.fallback_font
	var cam := g.drone.camera
	# Rode gloed als je geraakt wordt, gouden rand bij trick boost
	if g.hurt_flash > 0.0:
		var a := g.hurt_flash / 0.35 * 0.45
		for k in 6:
			var w := 18.0 + k * 14.0
			var col := Color(1.0, 0.1, 0.05, a * (1.0 - k / 6.0))
			c.draw_rect(Rect2(0, 0, sz.x, w), col)
			c.draw_rect(Rect2(0, sz.y - w, sz.x, w), col)
			c.draw_rect(Rect2(0, 0, w, sz.y), col)
			c.draw_rect(Rect2(sz.x - w, 0, w, sz.y), col)
	if g.trick_boost > 0.0:
		c.draw_rect(Rect2(Vector2(4, 4), sz - Vector2(8, 8)), Color(1.0, 0.8, 0.2, 0.35 + _boost), false, 3.0)
	# Flip Blast: korte oranje-witte flits die vanaf de randen wegtrekt
	if g.blast_flash > 0.0:
		var f := g.blast_flash
		c.draw_rect(Rect2(Vector2.ZERO, sz), Color(1.0, 0.85, 0.55, f * f * 0.35))
		for k in 8:
			var w := 20.0 + k * 22.0
			var col := Color(1.0, 0.5, 0.15, f * 0.35 * (1.0 - k / 8.0))
			c.draw_rect(Rect2(0, 0, sz.x, w), col)
			c.draw_rect(Rect2(0, sz.y - w, sz.x, w), col)
			c.draw_rect(Rect2(0, 0, w, sz.y), col)
			c.draw_rect(Rect2(sz.x - w, 0, w, sz.y), col)
	# XP-balk bovenaan
	var xr := Rect2(70, 14, sz.x - 140, 10)
	c.draw_rect(xr, Color(0, 0, 0, 0.55))
	c.draw_rect(Rect2(xr.position, Vector2(xr.size.x * clampf(float(g.xp) / g.xp_need, 0.0, 1.0), xr.size.y)), Color(0.3, 1.0, 0.85))
	c.draw_rect(xr, Color(0.3, 1.0, 0.85, 0.6), false, 1.5)
	# Pantser (HP) onderaan
	var hr := Rect2(mid.x - 200, sz.y - 86, 400, 20)
	c.draw_rect(hr, Color(0, 0, 0, 0.55))
	var hk := clampf(g.hp / g.max_hp, 0.0, 1.0)
	var hc := Color(0.3, 1.0, 0.4).lerp(Color(1.0, 0.2, 0.15), 1.0 - hk)
	c.draw_rect(Rect2(hr.position, Vector2(hr.size.x * hk, hr.size.y)), hc)
	c.draw_rect(hr, Color(1, 1, 1, 0.5), false, 1.5)
	var hp_text := "%d%%" % int(ceil(100.0 * hk))
	c.draw_string_outline(font, hr.position + Vector2(0, 15), hp_text, HORIZONTAL_ALIGNMENT_CENTER, hr.size.x, 14, 3, Color(0, 0, 0, 0.9))
	c.draw_string(font, hr.position + Vector2(0, 15), hp_text, HORIZONTAL_ALIGNMENT_CENTER, hr.size.x, 14, Color.WHITE)
	# Schildbalk (Flip Shield) net boven de HP-balk
	if g.shield_t > 0.0:
		# Even lang als 25 HP op je HP-balk: een kwart bij 100 HP
		# Balk in dezelfde schaal als je HP: 25 schild = een kwart van 100 HP; XP-schild kan
		# verder doorlopen (tot 125). Een streepje bij 100 = daarboven ontploft hij.
		var full := maxf(g.SHIELD_CAP, g.shield_pool)
		var sr := Rect2(hr.position + Vector2(0, -16), Vector2(hr.size.x * clampf(full / maxf(g.max_hp, 1.0), 0.05, 1.3), 9))
		var sk := clampf(g.shield_pool / full, 0.0, 1.0)
		_shield_corners(c, sz, g)
		var scol := Color(0.4, 0.85, 1.0)
		if g.shield_t < 1.5 and fmod(g.time, 0.3) < 0.15:
			scol = Color.WHITE
		c.draw_rect(sr, Color(0, 0, 0, 0.55))
		c.draw_rect(Rect2(sr.position, Vector2(sr.size.x * sk, sr.size.y)), scol)
		c.draw_rect(sr, Color(0.6, 0.9, 1.0, 0.7), false, 1.5)
		if g.shield_pool > g.SHIELD_CAP:
			var ox := hr.position.x + hr.size.x * g.OVERLOAD_AT / maxf(g.max_hp, 1.0)
			c.draw_line(Vector2(ox, sr.position.y - 3), Vector2(ox, sr.end.y + 3), Color(1, 1, 1, 0.5 + 0.5 * sin(g.time * 12.0)), 2.0)
		if not g.insect_army_enabled():
			c.draw_string_outline(font, sr.position + Vector2(-62, 9), "SHIELD", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.8))
			c.draw_string(font, sr.position + Vector2(-62, 9), "SHIELD", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, scol)
	# Nanoshield-perk: apart reparatieschild boven de HP.
	if g.oshield > 0.0 or (g.perks.has("regen_shield") and g.passives.get("nano", 0) > 0):
		var ok := clampf(g.oshield / maxf(g.oshield_cap(), 1.0), 0.0, 1.0)
		var orr := Rect2(hr.position + Vector2(0, -16 if g.shield_t <= 0.0 else -30), Vector2(hr.size.x, 9))
		var ocol := Color(0.55, 0.85, 1.0)
		c.draw_rect(orr, Color(0, 0, 0, 0.55))
		c.draw_rect(Rect2(orr.position, Vector2(orr.size.x * ok, orr.size.y)), ocol)
		c.draw_rect(orr, Color(0.7, 0.92, 1.0, 0.7), false, 1.5)
		if not g.insect_army_enabled():
			c.draw_string_outline(font, orr.position + Vector2(-96, 9), "NANOSHIELD", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.8))
			c.draw_string(font, orr.position + Vector2(-96, 9), "NANOSHIELD", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ocol)
		if ok > 0.0:
			_edge_glow(c, sz, Color(0.55, 0.85, 1.0, 0.1 + 0.22 * ok), 70.0)
	# De kill-count staat bij het vizier; boven HP alleen het echte, resterende schild.
	if g.weapons.has("blades") and g.overcharge_pool > 0.0:
		var st := g.overcharge_stats()
		var offset := 16.0
		if g.shield_t > 0.0:
			offset += 14.0
		if g.oshield > 0.0 or (g.perks.has("regen_shield") and g.passives.get("nano", 0) > 0):
			offset += 14.0
		var ratio := g.overcharge_pool / float(st.shield)
		var bar_w := hr.size.x * float(st.shield) / maxf(g.max_hp, 1.0)
		var cr := Rect2(hr.position + Vector2(0, -offset), Vector2(bar_w, 9.0))
		var cc := Color(0.79, 0.43, 1.0)
		c.draw_rect(cr, Color(0, 0, 0, 0.55))
		c.draw_rect(Rect2(cr.position, Vector2(cr.size.x * clampf(ratio, 0.0, 1.0), cr.size.y)), cc)
		c.draw_rect(cr, Color(0.85, 0.60, 1.0), false, 1.5)
		var label := str(ceili(g.overcharge_pool)) if g.insect_army_enabled() else "OVERCHARGE %d" % ceili(g.overcharge_pool)
		c.draw_string_outline(font, cr.position + Vector2(cr.size.x + 5.0, 9.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.85))
		c.draw_string(font, cr.position + Vector2(cr.size.x + 5.0, 9.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, cc)
	_draw_abilities(c, font, sz)
	# Baas-balk
	if g.boss != null:
		var br := Rect2(mid.x - 300, 80, 600, 12)
		c.draw_rect(br, Color(0, 0, 0, 0.6))
		c.draw_rect(Rect2(br.position, Vector2(br.size.x * clampf(g.boss.hp / g.boss.max_hp, 0.0, 1.0), br.size.y)), Color(1.0, 0.25, 0.2))
		c.draw_rect(br, Color(1.0, 0.5, 0.4), false, 1.5)
		if g.boss.weapon_heat > 0.01:
			var heat := Rect2(br.position + Vector2(0, br.size.y + 3), Vector2(br.size.x, 4))
			c.draw_rect(heat, Color(0, 0, 0, 0.65))
			c.draw_rect(Rect2(heat.position, Vector2(heat.size.x * g.boss.weapon_heat, heat.size.y)), Color(1.0, 0.66, 0.18))
			if not g.insect_army_enabled():
				c.draw_string_outline(font, heat.end + Vector2(5, 1), "HEAT %d%%" % roundi(g.boss.weapon_heat * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.8))
				c.draw_string(font, heat.end + Vector2(5, 1), "HEAT %d%%" % roundi(g.boss.weapon_heat * 100.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.7, 0.25))
	_draw_loadout(c, font, sz)
	# Munten
	SwarmIcons.draw(c, "coin", Vector2(24, 76), 9.0, Color.WHITE)
	var coin_count:= (g as TownGame).wallet if g is TownGame else g.loot.collected
	c.draw_string_outline(font, Vector2(40, 82), str(coin_count), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color(0, 0, 0, 0.8))
	c.draw_string(font, Vector2(40, 82), str(coin_count), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1.0, 0.85, 0.3))
	if g is TownGame:
		(g as TownGame).draw_town_hud(c,font,sz)
	if g.siege_weight_t > 0.0:
		# Minimal amber down-arrow and segmented duration indicator, no combat text.
		var pt := mid + Vector2(72,52)
		var amber := Color("#efaa63")
		c.draw_colored_polygon(PackedVector2Array([pt+Vector2(-5,-10),pt+Vector2(5,-10),pt+Vector2(5,1),pt+Vector2(10,1),pt+Vector2(0,13),pt+Vector2(-10,1),pt+Vector2(-5,1)]),amber)
		for i in 5:
			var on := float(i)/5.0 < g.siege_weight_t/maxf(g.siege_weight_duration,0.01)
			c.draw_rect(Rect2(pt+Vector2(15+i*8,-3),Vector2(6,8)),amber if on else Color(amber,0.19))
	if _over or not g.started:
		return
	# Vast in een web: een pixel-art web over het beeld
	if g.stuck > 0.0:
		_draw_web(c, sz)
	else:
		_web_cells.clear()
	if g.frozen > 0.0:
		_draw_frost(c, sz)
	if g.insect_army_enabled():
		if g.acid_t > 0.0:
			_edge_glow(c, sz, Color(0.48, 1.0, 0.12, 0.13 + 0.08 * sin(g.time * 9.0)), 48.0)
		if g.silence_t > 0.0:
			var jam_col := Color(1.0, 0.65, 0.15, 0.65 + 0.25 * sin(g.time * 18.0))
			var jam_center := mid + Vector2(0, -43)
			for i in 3:
				var p := jam_center + Vector2(-16 + i * 12, 0)
				c.draw_line(p + Vector2(-4, 4), p + Vector2(4, -4), jam_col, 2.0, true)
			_edge_glow(c, sz, Color(jam_col, 0.10), 30.0)
	# Kisten en rupsen: markering boven de kist, of een pijltje aan de rand
	for ct: Array in g.loot.chest_targets():
		_marker(c, cam, ct[0] as Vector3, "chest", Color(1.0, 0.4, 1.0) if bool(ct[1]) else Color(1.0, 0.8, 0.3), true, font, sz)
	for cp: Vector3 in g.loot.cat_targets():
		if cp.distance_to(g.dpos) < 30.0 * g.s:
			_marker(c, cam, cp, "caterpillar", Color(0.5, 1.0, 0.35), false, font, sz)
	# Zwakke plek van een reuzenknaagdier: roze ring om de neus
	if g.boss != null and is_instance_valid(g.boss) and g.boss.weak != null and is_instance_valid(g.boss.weak):
		var wp := g.boss.weak.position + Vector3(0, g.boss.weak.radius * 0.5, 0)
		if not cam.is_position_behind(wp):
			var sp := _to_screen(cam, wp)
			if sp.x > 0 and sp.y > 0 and sp.x < sz.x and sp.y < sz.y:
				var rr := clampf(900.0 * g.boss.weak.radius / maxf(wp.distance_to(cam.global_position), 0.1), 10.0, 60.0)
				var pk := Color(1.0, 0.3, 0.8, 0.75 + 0.25 * sin(g.time * 8.0))
				c.draw_arc(sp, rr + 4.0 * sin(g.time * 6.0), 0, TAU, 32, pk, 2.5)
				var wt := "×2" if g.insect_army_enabled() else "WEAK SPOT ×2"
				var tw := font.get_string_size(wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
				c.draw_string_outline(font, sp + Vector2(-tw * 0.5, -rr - 10), wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.85))
				c.draw_string(font, sp + Vector2(-tw * 0.5, -rr - 10), wt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, pk)
	# Richtkruis + richtvierkant van de Pulslaser: alles binnen het vierkant wordt automatisch geraakt
	# De wereldring blijft de hoofdanimatie; een roze horizontale flits geeft de Shockwave aan.
	if g.nova_burst_t > 0.0:
		_draw_shockwave_line(c, mid, sz, g.nova_burst_t / 0.5)
	if g.overcharge_burst_t > 0.0:
		_draw_fpv_pulse(c, mid, sz, g.overcharge_burst_t / 0.6, 1.0)
	var space := g is SpaceGame
	var cc := Color(1.0, 0.25, 0.22, 0.95) if not space else Color(1.0, 0.62, 0.2, 0.95)
	for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		c.draw_line(mid + d * 6.0, mid + d * 14.0, cc, 2.0)
	c.draw_circle(mid, 1.5, cc)
	if g.weapons.has("blaster"):
		_draw_aim_box(c, cam, font, mid, sz, cc, space)
	if g.weapons.has("nova"):
		_draw_shockwave_charge(c, cam, mid, sz)
	if g.weapons.has("blades"):
		_draw_overcharge(c, cam, font, mid, sz)
	if g.passives.has("momentum"):
		_draw_momentum(c, font, mid, sz)
	_draw_numbers(c, cam, font)
	if g.insect_army_enabled():
		_draw_army_targets(c, cam, font, sz)
		_draw_siege_lock(c, font, mid, sz)
	_draw_beam_lock(c, cam, font)
	_draw_tesla_lock(c, cam)
	_draw_mine_zones(c, cam)
	# Gele richtcirkel van de Richtkop
	if g.weapons.has("smart"):
		var st := SwarmUpgrades.stats("smart", int(g.weapons.smart))
		var cone := deg_to_rad(float(st.cone) + 4.0 * int(g.passives.get("optics", 0)) + float(SwarmGame.DIFF[g.diff][5]))
		var half_v := deg_to_rad(cam.fov) * 0.5
		var r := GameState.fisheye_point(mid + Vector2(tan(cone) / tan(half_v) * sz.y * 0.5, 0), sz).x - mid.x
		c.draw_arc(mid, r, 0, TAU, 72, Color(1.0, 0.85, 0.2, 0.55), 2.0)
		for k in 4:
			var a := k * PI * 0.5 + PI * 0.25
			c.draw_line(mid + Vector2(cos(a), sin(a)) * (r - 8), mid + Vector2(cos(a), sin(a)) * (r + 8), Color(1.0, 0.85, 0.2, 0.8), 2.0)
		# Lijst kan net vernietigde vijanden bevatten: eerst controleren, dan pas typen
		for o in g.smart_targets:
			if not is_instance_valid(o):
				continue
			var e := o as SwarmEnemy
			if e != null and not cam.is_position_behind(e.position):
				var sp := _to_screen(cam, e.position + g.up_at(e.position) * e.radius * 0.4)
				var h := 14.0
				c.draw_rect(Rect2(sp - Vector2(h, h), Vector2(h, h) * 2.0), Color(1.0, 0.85, 0.2), false, 2.0)
		for shot: Dictionary in g.smart_projectile_targets:
			if shot not in g.eproj or cam.is_position_behind(shot.p):
				continue
			var sp := _to_screen(cam, shot.p)
			var rr := 10.0
			var shape := PackedVector2Array([sp + Vector2(0, -rr), sp + Vector2(rr, 0), sp + Vector2(0, rr), sp + Vector2(-rr, 0), sp + Vector2(0, -rr)])
			c.draw_polyline(shape, Color(1.0, 0.85, 0.2), 2.0)
	# Ruimte: rode hoekjes om vijanden die je ziet, zodat je ze tegen het station terugvindt
	var warn_r := 11.0 * g.s
	if space:
		warn_r = 70.0 * g.s
		_draw_enemy_corners(c, cam, sz)
	# Waarschuwingen: vijanden dichtbij die je niet ziet
	var near: Array = []
	for e in g.enemies:
		var d := e.position.distance_to(g.dpos)
		if e.objective or e.weak_of != null:
			continue
		if d < warn_r or e.boss:
			near.append([d, e])
	near.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var shown := 0
	for pair: Array in near:
		if shown >= 8:
			break
		var e: SwarmEnemy = pair[1]
		var p := e.position + g.up_at(e.position) * e.radius * 0.5
		var behind := cam.is_position_behind(p)
		var sp := _to_screen(cam, p)
		var on := not behind and sp.x > 0 and sp.y > 0 and sp.x < sz.x and sp.y < sz.y
		if on:
			continue
		var local := cam.global_transform.affine_inverse() * p
		var dir2 := Vector2(local.x, -local.y)
		if dir2.length() < 0.001:
			dir2 = Vector2(0, 1)
		dir2 = dir2.normalized()
		var kx := (mid.x - 40.0) / maxf(absf(dir2.x), 0.0001)
		var ky := (mid.y - 40.0) / maxf(absf(dir2.y), 0.0001)
		var edge := mid + dir2 * minf(kx, ky)
		var close := 1.0 - clampf(float(pair[0]) / warn_r, 0.0, 1.0)
		var col := Color(1.0, 0.25, 0.2, 0.45 + 0.55 * close) if not e.boss else Color(1.0, 0.1, 0.6, 0.95)
		var ang := dir2.angle()
		var tri := PackedVector2Array([edge + Vector2(16, 0).rotated(ang), edge + Vector2(-8, 10).rotated(ang), edge + Vector2(-8, -10).rotated(ang)])
		c.draw_colored_polygon(tri, col)
		if e.boss:
			if g.insect_army_enabled():
				# Double arrow distinguishes the boss without a caption.
				c.draw_polyline(PackedVector2Array([edge + Vector2(-15, -10).rotated(ang), edge + Vector2(-5, 0).rotated(ang), edge + Vector2(-15, 10).rotated(ang)]), col, 2.5, true)
			else:
				c.draw_string(font, edge + Vector2(-20, 26), "BOSS", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
		shown += 1


## Een roze puls trekt horizontaal vanaf het vizier naar buiten; het richtpunt blijft vrij.
func _draw_shockwave_line(c: Control, mid: Vector2, sz: Vector2, remaining: float) -> void:
	var k := 1.0 - clampf(remaining, 0.0, 1.0)
	var reach := lerpf(30.0, sz.x * 0.46, 1.0 - pow(1.0 - k, 2.0))
	var gap := lerpf(16.0, reach * 0.58, k)
	var alpha := pow(1.0 - k, 1.35)
	for side: float in [-1.0, 1.0]:
		var inner := mid + Vector2(gap * side, 0.0)
		var outer := mid + Vector2(reach * side, 0.0)
		c.draw_line(inner, outer, Color(1.0, 0.12, 0.63, alpha * 0.22), 9.0, true)
		c.draw_line(inner, outer, Color(1.0, 0.4, 0.81, alpha * 0.92), 2.5, true)
		var tip := outer.lerp(inner, 0.12)
		c.draw_line(tip, outer, Color(1.0, 0.83, 0.95, alpha), 3.0, true)


## Dunne, transparante paarse cirkel die vanuit de camera naar de beeldrand uitwaaiert.
func _draw_fpv_pulse(c: Control, mid: Vector2, sz: Vector2, remaining: float, intensity: float) -> void:
	var k := 1.0 - clampf(remaining, 0.0, 1.0)
	var radius := lerpf(22.0, sz.y * 0.59, 1.0 - pow(1.0 - k, 1.5))
	var alpha := pow(1.0 - k, 1.4) * intensity
	c.draw_arc(mid, radius, 0, TAU, 96, Color(0.68, 0.2, 1.0, alpha * 0.20), 8.0, true)
	c.draw_arc(mid, radius, 0, TAU, 96, Color(0.88, 0.47, 1.0, alpha * 0.65), 2.0, true)
	if k > 0.12:
		c.draw_arc(mid, radius * 0.82, 0, TAU, 80, Color(0.72, 0.3, 1.0, alpha * 0.32), 1.5, true)


## Momentum: actual damage ramp, subtly animated just below the crosshair.
func _draw_momentum(c: Control, font: Font, mid: Vector2, sz: Vector2) -> void:
	var g := game
	var charge := g.momentum_charge
	var col := Color(0.45, 0.88, 1.0)
	var pos := mid + Vector2(0, clampf(sz.y * 0.12, 72.0, 110.0))
	var flash := clampf(g.momentum_flash_t / 0.65, 0.0, 1.0)
	var full := charge >= 1.0
	var label := ("+%d%%" if g.insect_army_enabled() else "MOMENTUM +%d%%") % roundi(charge * 15.0 * int(g.passives["momentum"]))
	var label_col := col.lerp(Color.WHITE, 0.85 * flash) if charge > 0.0 else Color(col, 0.5)
	if full:
		label_col = col.lerp(Color.WHITE, 0.35 + flash * 0.65)
	var txt_at := pos + Vector2(-85, -8)
	if g.insect_army_enabled():
		SwarmIcons.draw(c, "momentum", pos + Vector2(-37, -13), 7.0, label_col)
	c.draw_string_outline(font, txt_at, label, HORIZONTAL_ALIGNMENT_CENTER, 170, 13, 3, Color(0, 0, 0, 0.8))
	c.draw_string(font, txt_at, label, HORIZONTAL_ALIGNMENT_CENTER, 170, 13, label_col)
	for k in 10:
		var rect := Rect2(pos + Vector2(-78.5 + k * 16.0, 0.0), Vector2(13.0, 6.0))
		var amount := clampf(charge * 10.0 - k, 0.0, 1.0)
		c.draw_rect(rect, Color(col, 0.14))
		c.draw_rect(rect, Color(col, 0.45), false, 1.0)
		if amount > 0.0:
			var sweep := maxf(0.0, 1.0 - absf(fmod(g.time * 2.5, 1.4) * 10.0 - k) * 0.6) if full else 0.0
			var tint := col.lerp(Color.WHITE, maxf(flash * 0.8, sweep * 0.6))
			c.draw_rect(Rect2(rect.position + Vector2(1, 1), Vector2((rect.size.x - 2.0) * amount, 4.0)), tint)
	if flash > 0.0:
		var grow := (1.0 - flash) * 9.0
		c.draw_rect(Rect2(pos + Vector2(-80.5, -2.0), Vector2(161, 10)).grow(grow), Color(col, flash * 0.55), false, 1.5)


## Zes laadblokjes, direct rechts naast het lock-vierkant. Dezelfde timer stuurt het wapen.
func _draw_shockwave_charge(c: Control, cam: Camera3D, mid: Vector2, sz: Vector2) -> void:
	var g := game
	var col := Color(1.0, 0.5, 0.9)
	var edge := 22.0
	if g.weapons.has("blaster"):
		var slope := tan(deg_to_rad(g.aim_box_deg()))
		edge = absf(_to_screen(cam, cam.global_transform * Vector3(slope, 0, -1.0)).x - mid.x)
	var x := minf(mid.x + edge + 20.0, sz.x - 100.0)
	var charge := g.shockwave_charge()
	var fired := g.nova_flash_t > 0.0
	var blink := (charge >= 0.9 or fired) and fmod(g.time, 0.12) < 0.06
	var block := Vector2(10.0, 11.0)
	SwarmIcons.draw(c, "nova", Vector2(x, mid.y - 56.0), 10.0, col)
	for k in 6:
		var rect := Rect2(Vector2(x - block.x * 0.5, mid.y + 35.0 - k * 15.0), block)
		# Alleen paarse blokjes; transparante leegte in plaats van een zwarte achtergrond.
		var amount := 1.0 if fired else clampf(charge * 6.0 - k, 0.0, 1.0)
		c.draw_rect(rect, Color(col, 0.12))
		c.draw_rect(rect, Color(col, 0.65), false, 1.0)
		if amount > 0.0:
			var fill := Rect2(rect.position + Vector2(1.0, block.y - 1.0 - (block.y - 2.0) * amount), Vector2(block.x - 2.0, (block.y - 2.0) * amount))
			c.draw_rect(fill, Color.WHITE if blink else col)
	if fired:
		var pulse := clampf(g.nova_flash_t / 0.18, 0.0, 1.0)
		c.draw_arc(Vector2(x, mid.y - 56.0), 10.0 + 13.0 * (1.0 - pulse), 0, TAU, 24, Color(col, pulse), 2.0)


## Links van het vizier: gestage souls-charge, daarna een echte 5s aftelbalk.
func _draw_overcharge(c: Control, cam: Camera3D, font: Font, mid: Vector2, sz: Vector2) -> void:
	var g := game
	var col := Color(0.75, 0.38, 1.0)
	var edge := 22.0
	if g.weapons.has("blaster"):
		var slope := tan(deg_to_rad(g.aim_box_deg()))
		edge = absf(_to_screen(cam, cam.global_transform * Vector3(slope, 0, -1.0)).x - mid.x)
	var x := maxf(mid.x - edge - 24.0, 75.0)
	var active := g.overcharge_pool > 0.0
	var burst := g.overcharge_burst_t > 0.0
	var ratio := clampf(g.overcharge_t / g.OVERCHARGE_SHIELD_TIME if active else g.overcharge_visual_charge, 0.0, 1.0)
	# Vanaf de halve schildtijd wit knipperen, steeds sneller naarmate de ontlading nadert.
	var blink_period := lerpf(0.12, 0.30, clampf(g.overcharge_t / (g.OVERCHARGE_SHIELD_TIME * 0.5), 0.0, 1.0))
	var hilite := (g.overcharge_warning() and fmod(g.time, blink_period) < blink_period * 0.5) or burst
	var bar_col := Color.WHITE if hilite else col.lerp(Color(0.96, 0.8, 1.0), clampf(g.overcharge_soul_flash_t / 0.22, 0.0, 1.0) * 0.75)
	var rect := Rect2(Vector2(x - 6, mid.y - 43), Vector2(12, 89))
	c.draw_rect(rect, Color(col, 0.13))
	c.draw_rect(rect, Color(col, 0.75), false, 1.5)
	var fill := Rect2(Vector2(rect.position.x + 2, rect.end.y - 2 - (rect.size.y - 4.0) * ratio), Vector2(rect.size.x - 4, (rect.size.y - 4.0) * ratio))
	if ratio > 0.0:
		c.draw_rect(fill, bar_col)
	if burst:
		var k := 1.0 - g.overcharge_burst_t / 0.6
		c.draw_rect(rect.grow(3.0 + k * 12.0), Color(col, 1.0 - k), false, 2.0)
	SwarmIcons.draw(c, "blades", Vector2(x, mid.y - 57.0), 10.0, bar_col)
	var st := g.overcharge_stats()
	var txt := "BURST!" if burst else ("%.1fs" % g.overcharge_t if active else "%d/%d SOULS" % [g.overcharge_kills, int(st.kills)])
	if g.insect_army_enabled():
		txt = "" if burst else ("%.1fs" % g.overcharge_t if active else "%d/%d" % [g.overcharge_kills, int(st.kills)])
	var at := Vector2(x - 51, mid.y + 65)
	c.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_CENTER, 102, 12, 3, Color(0, 0, 0, 0.75))
	c.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_CENTER, 102, 12, bar_col)


## Kleine, eigen markeringen: geen boss-balk; de speler ziet de elite-HP en bouwstatus.
## Enemy target computer: brackets close around the FPV crosshair as the real
## cannon charges. The aim point itself stays unobstructed.
func _draw_siege_lock(c: Control, _font: Font, mid: Vector2, sz: Vector2) -> void:
	var lock := game.siege_lock_warning()
	if lock.is_empty():
		return
	var charge := float(lock.charge)
	var remaining := float(lock.remaining)
	var danger := bool(lock.danger)
	var outer := clampf(sz.y * 0.15, 85.0, 145.0)
	var inner := clampf(sz.y * 0.065, 42.0, 64.0)
	var radius := lerpf(outer, inner, smoothstep(0.0, 1.0, charge)) if danger else outer
	var col := Color(1.0, 0.20, 0.10) if danger else Color(1.0, 0.72, 0.22)
	var imminent := danger and remaining <= 0.38
	var flash := imminent and fmod(game.time, 0.18) < 0.09
	var bright := Color.WHITE if flash else col
	# Four independent diagonal clamps pull toward the centre; no full-screen flash.
	for i in 4:
		var angle := PI * 0.25 + float(i) * PI * 0.5
		var axis := Vector2(cos(angle), sin(angle))
		var tangent := Vector2(-axis.y, axis.x)
		var tip := mid + axis * radius
		var length := lerpf(21.0, 13.0, charge)
		var direction := 1.0 if danger else -1.0
		var left := tip + axis * length * direction + tangent * length
		var right := tip + axis * length * direction - tangent * length
		var pts := PackedVector2Array([left, tip, right])
		c.draw_polyline(pts, Color(0.0, 0.0, 0.0, 0.7), 5.0, true)
		c.draw_polyline(pts, bright, 2.5, true)
	# Eight arc sectors fill from the top in perfect sync with the cannon.
	for i in 8:
		var a0 := -PI * 0.5 + float(i) * TAU / 8.0 + 0.055
		var a1 := a0 + TAU / 8.0 - 0.11
		var fill := clampf(charge * 8.0 - float(i), 0.0, 1.0)
		c.draw_arc(mid, radius - 7.0, a0, a1, 10, Color(col, 0.25), 2.0, true)
		if fill > 0.0:
			c.draw_arc(mid, radius - 7.0, a0, lerpf(a0, a1, fill), 10, Color(bright, 0.95), 3.0, true)


func _draw_army_targets(c: Control, cam: Camera3D, font: Font, sz: Vector2) -> void:
	var g := game
	for e: SwarmEnemy in g.enemies:
		if e.kind not in ["rocket_beetle", "brood_carrier", "twig_aa", "ant_catapult", "crossbow", "harpoon_launcher", "siege_laser", "castle_turret", "sniper_spider"] or e.hp <= 0.0:
			continue
		var p := e.position + Vector3.UP * e.radius * 1.5
		var marker_range := 90.0 if e.kind == "siege_laser" or e.kind == "castle_turret" else (64.0 if e.kind in ["crossbow","harpoon_launcher"] else 46.0)
		var construction := e.kind in SwarmGame.SIEGE_CONSTRUCTIONS and e.construction_progress < 1.0
		if p.distance_to(cam.global_position) > marker_range * g.s:
			continue
		var sp := _to_screen(cam, p)
		if cam.is_position_behind(p) or sp.x < 45 or sp.x > sz.x - 45 or sp.y < 55 or sp.y > sz.y - 30:
			# The distant siege cannon often starts outside the player's FOV.
			if e.kind == "siege_laser":
				_marker(c, cam, p, "beam", Color(1.0, 0.78, 0.25) if construction else Color(1.0, 0.30, 0.15), false, font, sz)
			continue
		var col := Color(1.0, 0.78, 0.25) if construction else Color(1.0, 0.52, 0.16)
		var marker := sp + Vector2(0, -21)
		var icon := "missiles" if e.kind == "rocket_beetle" else ("beam" if e.kind in ["siege_laser", "sniper_spider"] else ("wingman" if e.kind == "brood_carrier" else "blaster"))
		var tint := col
		if e.kind == "siege_laser" and e.state == 1 and not construction:
			tint = Color.WHITE if fmod(g.time, 0.22) < 0.11 else Color(1.0, 0.2, 0.1)
		SwarmIcons.draw(c, icon, marker, 10.0, tint)
		if construction:
			# Amber progress bar signals a site that's not yet operational.
			var build := Rect2(sp + Vector2(-24, -12), Vector2(48, 3))
			c.draw_rect(build, Color(0, 0, 0, 0.65))
			c.draw_rect(Rect2(build.position, Vector2(build.size.x * clampf(e.construction_progress, 0.0, 1.0), build.size.y)), Color(1.0, 0.85, 0.25))
		var bar := Rect2(sp + Vector2(-24, -6), Vector2(48, 4))
		c.draw_rect(bar.grow(1), Color(0.02, 0.02, 0.02, 0.9))
		c.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(e.hp / maxf(e.max_hp, 0.01), 0.0, 1.0), 4)), col)


## Ijs aan de randen van het beeld, in grove pixels: groeit snel aan en smelt weer weg.
const FREEZE_TOTAL := 2.4
const FREEZE_GROW := 0.8
var _frost_cells: Array = []  # [Rect2, drempel 0..1, kleur-index]
var _frost_sz := Vector2.ZERO


## Zachte gloed aan de schermranden (kleur loopt naar binnen weg).
## Flip Shield: blauwe haken in de hoeken van het beeld (dikker naarmate het schild voller is).
func _shield_corners(c: CanvasItem, sz: Vector2, g: SwarmGame) -> void:
	var k := clampf(g.shield_pool / g.SHIELD_CAP, 0.0, 1.0)
	var pulse := 0.5 + 0.5 * sin(g.time * 5.0)
	var fade := 0.25 if g.shield_t < 1.5 and fmod(g.time, 0.3) < 0.15 else 1.0
	# Smalle, zachte blauwe rand (bewust weinig gloed)
	var gw := sz.y * (0.06 + 0.03 * k)
	_edge_glow(c, sz, Color(0.35, 0.75, 1.0, (0.12 + 0.1 * k) * fade), gw)
	# Buitenaards: een rand van zeshoekige cellen die oplichten en flakkeren (een energieveld),
	# met in elke hoek een draaiende driepuntige rune.
	var hx := maxf(14.0, sz.y * 0.035)
	var band := sz.y * (0.1 + 0.06 * k)
	var dx := hx * 1.5
	var dy := hx * sqrt(3.0)
	var cols := int(sz.x / dx) + 2
	var rows := int(sz.y / dy) + 2
	for ci in cols:
		for ri in rows:
			var cx := ci * dx
			var cy := ri * dy + (dy * 0.5 if ci % 2 == 1 else 0.0)
			var edge := minf(minf(cx, sz.x - cx), minf(cy, sz.y - cy))
			if edge > band:
				continue
			var depth := 1.0 - edge / band
			# Golf die langs de rand loopt + willekeurig flakkeren per cel
			var hsh := absf(sin(ci * 12.9898 + ri * 78.233) * 43758.5453)
			hsh -= floorf(hsh)
			var wave := 0.5 + 0.5 * sin(g.time * 3.0 - (cx + cy) * 0.012 + hsh * 2.0)
			var al := depth * (0.25 + 0.55 * wave) * fade * (0.5 + 0.5 * k)
			if hsh > 0.93 and fmod(g.time * 7.0 + hsh * 10.0, 1.0) < 0.3:
				al = minf(1.0, al + 0.5)
			if al < 0.04:
				continue
			var hp := PackedVector2Array()
			for q in 7:
				var an := q * TAU / 6.0
				hp.append(Vector2(cx, cy) + Vector2(cos(an), sin(an)) * hx * 0.86)
			c.draw_polyline(hp, Color(0.55, 0.92, 1.0, al * 0.8), 1.5)
	# Hoekrunes in dezelfde hoekige alien-stijl als de lock-animaties: een hoekbeugel,
	# een draaiende driehoek en drie geknikte klauwstrepen (geen cirkels).
	var rr := sz.y * (0.06 + 0.025 * k)
	var rc := Color(0.65, 0.95, 1.0, (0.65 + 0.3 * pulse) * fade)
	var m := sz.y * 0.1
	var ci2 := 0
	for cxf: float in [0.0, 1.0]:
		for cyf: float in [0.0, 1.0]:
			var sx := 1.0 if cxf == 0.0 else -1.0
			var sy := 1.0 if cyf == 0.0 else -1.0
			var p := Vector2(m if cxf == 0.0 else sz.x - m, m if cyf == 0.0 else sz.y - m)
			var rot := g.time * (0.9 if ci2 % 2 == 0 else -0.9) + ci2
			ci2 += 1
			# Hoekbeugel naar de schermhoek toe
			var cb := p - Vector2(sx, sy) * rr * 1.1
			c.draw_polyline(PackedVector2Array([cb + Vector2(sx * rr * 0.9, 0), cb, cb + Vector2(0, sy * rr * 0.9)]), rc, 2.5)
			# Draaiende driehoek
			var tri := PackedVector2Array()
			for q in 4:
				var an := rot + q * TAU / 3.0
				tri.append(p + Vector2(cos(an), sin(an)) * rr * 0.38)
			c.draw_polyline(tri, rc, 2.0)
			# Drie geknikte klauwen (rechte stukken)
			for q in 3:
				var an := -rot * 0.7 + q * TAU / 3.0 + PI / 3.0
				var d1 := Vector2(cos(an), sin(an))
				var d2 := Vector2(cos(an + 0.6), sin(an + 0.6))
				var p0 := p + d1 * rr * 0.55
				var p1 := p + d1 * rr * 0.85
				var p2 := p1 + d2 * rr * 0.3
				c.draw_polyline(PackedVector2Array([p0, p1, p2]), rc, 2.5)


func _edge_glow(c: Control, sz: Vector2, col: Color, w: float) -> void:
	var clr := Color(col, 0.0)
	c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(sz.x, 0), Vector2(sz.x - w, w), Vector2(w, w)]), PackedColorArray([col, col, clr, clr]))
	c.draw_polygon(PackedVector2Array([Vector2(0, sz.y), Vector2(w, sz.y - w), Vector2(sz.x - w, sz.y - w), Vector2(sz.x, sz.y)]), PackedColorArray([col, clr, clr, col]))
	c.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, w), Vector2(w, sz.y - w), Vector2(0, sz.y)]), PackedColorArray([col, clr, clr, col]))
	c.draw_polygon(PackedVector2Array([Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(sz.x - w, sz.y - w), Vector2(sz.x - w, w)]), PackedColorArray([col, col, clr, clr]))


func _draw_frost(c: Control, sz: Vector2) -> void:
	var g := game
	if _frost_sz != sz:
		_frost_sz = sz
		_frost_cells.clear()
		var px := maxf(6.0, roundf(sz.y / 90.0))
		var nx := int(sz.x / px) + 1
		var ny := int(sz.y / px) + 1
		for y in ny:
			for x in nx:
				var ex := minf(float(x), float(nx - 1 - x)) / float(nx)
				var ey := minf(float(y), float(ny - 1 - y)) / float(ny)
				var d := minf(ex * 1.6, ey * 2.2)
				if d > 0.32:
					continue
				var h := absf(sin(x * 12.9898 + y * 78.233) * 43758.5453)
				h -= floorf(h)
				# Grillige maar samenhangende ijsrand: trage golven plus een beetje ruis
				var n := 0.5 + 0.5 * sin(x * 0.33 + sin(y * 0.21) * 2.0) * cos(y * 0.27 + x * 0.05)
				var th := d * 3.0 - n * 0.4 - h * 0.06
				_frost_cells.append([Rect2(x * px, y * px, px, px), th, int(h * 7.0) % 3])
	var k := clampf(g.frozen / FREEZE_GROW, 0.0, 1.0)
	var grow := minf(1.0, (FREEZE_TOTAL - g.frozen) / 0.25) if g.frozen > FREEZE_TOTAL - 0.25 else 1.0
	var lim := 0.95 * minf(k, grow)
	for cell: Array in _frost_cells:
		var th: float = cell[1]
		if th < lim:
			var depth := lim - th
			var col := Color(0.62, 0.86, 1.0, 0.5)
			if depth < 0.05:
				col = Color(1, 1, 1, 0.95)
			elif depth < 0.14:
				col = Color(0.82, 0.95, 1.0, 0.8)
			elif int(cell[2]) == 0:
				col = Color(0.72, 0.9, 1.0, 0.6)
			c.draw_rect(cell[0], col)


## Pixel-art spinnenweb: een nieuw web (willekeurige plek, spaken, doorhangende ringen) wordt
## één keer in grove blokpixels gezet. Het web trilt in hele pixels mee en valt in blokjes
## uit elkaar als je bijna los bent.
func _draw_web(c: Control, sz: Vector2) -> void:
	var g := game
	if _web_cells.is_empty():
		_build_web(sz)
	var px := _web_px
	var k := clampf(g.stuck / 1.3, 0.0, 1.0)
	var a := minf(1.0, k * 1.6)
	# Trillen in hele pixels
	var off := Vector2(roundf(sin(g.time * 9.0) * 0.6), roundf(cos(g.time * 7.0) * 0.6)) * px
	var cols := {1: Color(0.95, 0.97, 1.0, 0.8 * a), 2: Color(0.25, 0.28, 0.35, 0.45 * a),
		3: Color(0.55, 0.9, 1.0, 0.95 * a), 4: Color(1, 1, 1, a)}
	for cell: Vector2i in _web_cells:
		var kind: int = _web_cells[cell]
		# Naar de rand toe zachter
		var fall := 1.0 - 0.65 * clampf(Vector2(cell).distance_to(_web_ctr) / _web_r, 0.0, 1.0)
		# Loskomen: de buitenste en willekeurige stukjes verdwijnen eerst
		if k < 0.45 and float(posmod((cell.x * 73856093) ^ (cell.y * 19349663), 1000)) / 1000.0 > k * 2.2 - 0.1:
			continue
		var col: Color = cols[kind]
		col.a *= fall
		c.draw_rect(Rect2(Vector2(cell) * px + off, Vector2(px, px)), col)


func _build_web(sz: Vector2) -> void:
	_web_rng.randomize()
	_web_px = roundf(maxf(4.0, sz.y / 120.0))
	var px := _web_px
	var cells := {}
	var ctr := Vector2(sz.x * _web_rng.randf_range(0.3, 0.7), sz.y * _web_rng.randf_range(0.3, 0.7)) / px
	var R := sz.length() / px * 0.42
	_web_ctr = ctr
	_web_r = R
	var spokes := []
	var n := 9
	for i in n:
		spokes.append(TAU * (i + _web_rng.randf_range(-0.25, 0.25)) / n)
	# Spaken: dikker vlak bij het midden
	for an: float in spokes:
		var tip := ctr + Vector2.from_angle(an) * R
		_web_line(cells, ctr, tip, 1)
	# Klein knoopje in het midden
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			cells[Vector2i(ctr.round()) + Vector2i(dx, dy)] = 1
	# Ringen: van spaak naar spaak, doorhangend naar het midden
	var r := 6.0
	var ring := 0
	while r < R:
		for i in n:
			var a0: float = spokes[i]
			var a1: float = spokes[(i + 1) % n] + (TAU if i == n - 1 else 0.0)
			var rr0 := r * _web_rng.randf_range(0.95, 1.05)
			var rr1 := r * _web_rng.randf_range(0.95, 1.05)
			var p0 := ctr + Vector2.from_angle(a0) * rr0
			var p1 := ctr + Vector2.from_angle(a1) * rr1
			var mid := (p0 + p1) * 0.5
			mid = ctr + (mid - ctr) * 0.9
			_web_line(cells, p0, mid, 1)
			_web_line(cells, mid, p1, 1)
			# Dauwdruppels op sommige kruispunten
			if _web_rng.randf() < 0.18:
				var d := Vector2i(p0.round())
				cells[d] = 3
				cells[d + Vector2i(1, 0)] = 3
				cells[d + Vector2i(0, 1)] = 3
				cells[d + Vector2i(1, 1)] = 4
		r += 6.0 + ring * 2.5
		ring += 1
	# Schaduwpixel rechtsonder van elke draad (geeft het pixel-art diepte)
	var shade := {}
	for cell: Vector2i in cells:
		var sc := cell + Vector2i(1, 1)
		if not cells.has(sc):
			shade[sc] = 2
	shade.merge(cells, true)
	_web_cells = shade


## Lijn in grove cellen (Bresenham), alleen binnen het beeld.
func _web_line(cells: Dictionary, a: Vector2, b: Vector2, kind: int) -> void:
	var x0 := int(roundf(a.x))
	var y0 := int(roundf(a.y))
	var x1 := int(roundf(b.x))
	var y1 := int(roundf(b.y))
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	var w := int(ceil(size_px().x / _web_px)) + 2
	var h := int(ceil(size_px().y / _web_px)) + 2
	for i in 4000:
		if x0 >= -1 and y0 >= -1 and x0 <= w and y0 <= h and not cells.has(Vector2i(x0, y0)):
			cells[Vector2i(x0, y0)] = kind
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


func size_px() -> Vector2:
	return overlay.size if overlay != null else Vector2(1280, 720)


## Rode hoekjes om vijanden in beeld (ruimte). Dichtbij: groter en feller, met de afstand erbij.
func _draw_enemy_corners(c: Control, cam: Camera3D, sz: Vector2) -> void:
	var g := game
	var half_v := deg_to_rad(cam.fov) * 0.5
	var font := ThemeDB.fallback_font
	var list: Array = []
	for e in g.enemies:
		if e.objective or e.hp <= 0.0:
			continue
		var d := e.position.distance_to(cam.global_position)
		if d > 160.0 * g.s:
			continue
		list.append([d, e])
	list.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var n := 0
	for pair: Array in list:
		if n >= 24:
			break
		var e: SwarmEnemy = pair[1]
		var d := float(pair[0])
		var p := e.position + g.up_at(e.position) * e.radius * 0.3
		if cam.is_position_behind(p):
			continue
		var sp := _to_screen(cam, p)
		if sp.x < 0 or sp.y < 0 or sp.x > sz.x or sp.y > sz.y:
			continue
		n += 1
		var r := clampf(e.radius / maxf(d, 0.1) / tan(half_v) * sz.y * 0.5, 7.0, 70.0) + 5.0
		var near := 1.0 - clampf(d / (160.0 * g.s), 0.0, 1.0)
		var col := Color(1.0, 0.18, 0.12, 0.45 + 0.5 * near) if not e.boss else Color(1.0, 0.1, 0.6, 0.95)
		var l := maxf(4.0, r * 0.45)
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var corner := sp + Vector2(sx * r, sy * r)
				c.draw_line(corner, corner - Vector2(sx * l, 0), col, 2.0)
				c.draw_line(corner, corner - Vector2(0, sy * l), col, 2.0)
		if d < 60.0 * g.s:
			var txt := "%dm" % int(d / g.s)
			c.draw_string_outline(font, sp + Vector2(r + 4, -r + 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.8))
			c.draw_string(font, sp + Vector2(r + 4, -r + 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)


## Zwevende schadegetallen. Ze springen eruit (pop), zweven omhoog en vervagen.
## Kritieke treffers: groter, goud/oranje met een rode rand, een ster erachter en een "!".
func _draw_numbers(c: Control, cam: Camera3D, font: Font) -> void:
	var g := game
	for n: Dictionary in g.dmg_nums:
		var t: float = n.t
		var life: float = n.life
		var crit: bool = n.crit
		var up: Vector3 = n.up
		var rise := (0.5 + 1.4 * (1.0 - exp(-t * 3.5))) * g.s * (1.4 if crit else 1.0)
		var wp: Vector3 = (n.p as Vector3) + up * rise
		if cam.is_position_behind(wp):
			continue
		var dist := cam.global_position.distance_to(wp)
		if dist > 70.0 * g.s:
			continue
		var sp := _to_screen(cam, wp) + Vector2(float(n.side) * t * 26.0, 0)
		var shown := maxi(1, int(round(float(n.val) * 10.0)))
		var near_k := clampf(14.0 * g.s / maxf(dist, 0.01), 0.65, 1.35)
		var base := 17.0 + minf(log(float(shown)) * 2.6, 14.0)
		var pop := 1.0 + (1.3 if crit else 0.7) * exp(-t * 13.0)
		var fs := int(base * near_k * pop * (1.55 if crit else 1.0))
		var a := 1.0 - smoothstep(life * 0.6, life, t)
		var txt := str(shown) + ("!" if crit else "")
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := sp + Vector2(-tw * 0.5, fs * 0.35)
		if crit:
			var star := Color(1.0, 0.55, 0.1, 0.55 * a * clampf(1.0 - t * 2.5, 0.0, 1.0))
			SwarmIcons._star(c, sp, fs * 0.95 * pop, 10, star)
			var col := Color(1.0, 0.86, 0.2, a).lerp(Color(1.0, 0.45, 0.1, a), clampf(t * 2.0, 0.0, 1.0))
			c.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 7, Color(0.45, 0.02, 0.0, a))
			c.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		else:
			var col := Color(1, 1, 1, a).lerp(Color(1.0, 0.95, 0.6, a), clampf(float(shown) / 120.0, 0.0, 1.0))
			c.draw_string_outline(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85 * a))
			c.draw_string(font, at, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Het auto-aim-vierkant: hoeken (geen volle rand, zodat je er doorheen kijkt) en een slot
## (ruit + afstand) op het doelwit waar de Pulslaser nu op richt.
func _draw_aim_box(c: Control, cam: Camera3D, font: Font, mid: Vector2, sz: Vector2, cc: Color, space: bool) -> void:
	var g := game
	var half_v := deg_to_rad(cam.fov) * 0.5
	# Projecteer exact dezelfde camerahoek als find_target_box, onafhankelijk van FOV/beeldverhouding.
	var slope := tan(deg_to_rad(g.aim_box_deg()))
	var corner := _to_screen(cam, cam.global_transform * Vector3(slope, -slope, -1.0)) - mid
	var h := corner.y
	var hx := corner.x
	var tg: SwarmEnemy = null
	if is_instance_valid(g.aim_target):
		tg = g.aim_target
	var locked := tg != null and not cam.is_position_behind(tg.position)
	var bc := Color(cc, 0.55) if not locked else (Color(1.0, 0.25, 0.15, 0.95) if space else Color(1.0, 0.9, 0.3, 0.95))
	var L := h * 0.28
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var p := mid + Vector2(sx * hx, sy * h)
			c.draw_line(p, p - Vector2(sx * L, 0), bc, 2.5)
			c.draw_line(p, p - Vector2(0, sy * L), bc, 2.5)
	if space:
		# Doelcomputer-streepjes langs de randen
		for k in range(-3, 4):
			var o := k * h / 4.0
			c.draw_line(mid + Vector2(o * hx / h, -h - 4), mid + Vector2(o * hx / h, -h - (10 if k == 0 else 7)), Color(bc, 0.6), 1.5)
			c.draw_line(mid + Vector2(-hx - 4, o), mid + Vector2(-hx - (10 if k == 0 else 7), o), Color(bc, 0.6), 1.5)
	if not locked:
		return
	var sp := _to_screen(cam, tg.position + g.up_at(tg.position) * tg.radius * 0.3)
	var r := clampf(tg.radius / maxf(cam.global_position.distance_to(tg.position), 0.1) / tan(half_v) * sz.y * 0.5, 10.0, 60.0) + 6.0
	var pts := PackedVector2Array([sp + Vector2(0, -r), sp + Vector2(r, 0), sp + Vector2(0, r), sp + Vector2(-r, 0), sp + Vector2(0, -r)])
	c.draw_polyline(pts, bc, 2.0)
	c.draw_line(mid, sp, Color(bc, 0.25), 1.0)
	var dist := int(tg.position.distance_to(g.dpos) / g.s)
	var txt := ("%dm" % dist) if g.insect_army_enabled() else (("TARGET %dm" % dist) if not space else ("TARGET LOCKED  %dm" % dist))
	c.draw_string_outline(font, sp + Vector2(r + 6, 4), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.8))
	c.draw_string(font, sp + Vector2(r + 6, 4), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, bc)


## Wapens en upgrades linksonder, met pictogram en levelstreepjes.
func _draw_loadout(c: Control, font: Font, sz: Vector2) -> void:
	var g := game
	var rows: Array = []
	for id: String in g.weapons:
		rows.append([id, SwarmUpgrades.WEAPONS[id].name, int(g.weapons[id]), int(SwarmUpgrades.WEAPONS[id].cap), SwarmUpgrades.WEAPONS[id].color])
	for id: String in g.passives:
		var name := String(SwarmUpgrades.PASSIVES[id].name)
		if id == "momentum":
			name += " +%d%%" % roundi(g.momentum_charge * 15.0 * int(g.passives[id]))
		rows.append([id, name, int(g.passives[id]), int(SwarmUpgrades.PASSIVES[id].cap), SwarmUpgrades.color({kind = "passive", id = id})])
	for id: String in g.specials:
		if bool(SwarmUpgrades.SPECIALS[id].get("evolution", false)):
			rows.append([SwarmUpgrades.SPECIALS[id].icon, SwarmUpgrades.SPECIALS[id].name, 1, 1, Color(1.0, 0.85, 0.3)])
	var y := sz.y - 120.0 - rows.size() * 24.0
	for r: Array in rows:
		var col: Color = r[4]
		var ic := Vector2(26, y)
		c.draw_circle(ic, 11.0, Color(0, 0, 0, 0.55))
		SwarmIcons.draw(c, String(r[0]), ic, 8.0, col)
		var nx := 44.0
		if not g.insect_army_enabled():
			c.draw_string_outline(font, Vector2(44, y + 5), String(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.8))
			c.draw_string(font, Vector2(44, y + 5), String(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.TEXT)
			nx += font.get_string_size(String(r[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 8.0
		for k in int(r[3]):
			var filled := k < int(r[2])
			c.draw_rect(Rect2(nx + k * 9.0, y - 3, 6, 6), col if filled else Color(1, 1, 1, 0.18))
		y += 24.0


## Trick-abilities aan de rechterkant van het beeld: rond pictogram met een cooldown-taartpunt,
## de trick eronder en de seconden. Klaar = volle kleur en een zachte gloed.
func _draw_abilities(c: Control, font: Font, sz: Vector2) -> void:
	var g := game
	# [pictogram, kleur, cooldown 0..1, klaar, trick, status]
	var items: Array = []
	for id: String in g.abilities:
		if id == "afterimage" or not SwarmUpgrades.ability_available(id, g.insect_army_enabled()):
			continue
		var a: Dictionary = SwarmUpgrades.ABILITIES[id]
		var st := SwarmUpgrades.ability_stats(id, int(g.abilities[id]))
		var cd := float(g.ab_cd.get(id, 0.0))
		var state := "READY" if cd <= 0.0 else "%.0f" % ceil(cd)
		if g._ab_pending.get("id", "") == id:
			state = "STRAIGHT!"
		items.append([id, a.color, clampf(cd / maxf(float(st.cd), 0.1), 0.0, 1.0), cd <= 0.0, String(a.trick).to_upper(), state])
	# Throttle punch: altijd beschikbaar
	var pready: bool = g.punch_charges > 0
	var ptxt := ("READY ×%d" % g.punch_charges if g.punch_charges > 1 else "READY") if pready else "%.0f" % ceil(g.punch_cd)
	var decoy := g.insect_army_enabled() and g.abilities.has("afterimage")
	items.append(["afterimage" if decoy else "punch", Color(0.4, 1.0, 0.6), clampf(g.punch_cd / g.PUNCH_CD, 0.0, 1.0) if not pready else 0.0, pready,
		"DASH AFTERIMAGE" if decoy else "THROTTLE PUNCH", ptxt])
	# Barrel Roll-stofzuiger: kleine cooldown, onder de dash
	items.append(["vacuum", Color(0.3, 1.0, 0.85), clampf(g.vacuum_cd / g.vacuum_cd_max(), 0.0, 1.0), g.vacuum_cd <= 0.0,
		"BARREL ROLL", "READY" if g.vacuum_cd <= 0.0 else "%.0f" % ceil(g.vacuum_cd)])
	var y := sz.y * 0.5 - (items.size() - 1) * 46.0
	for it: Array in items:
		var col: Color = it[1]
		var k: float = it[2]
		var ready: bool = it[3]
		var ctr := Vector2(sz.x - 52, y)
		var R := 26.0 if not (String(it[0]) in ["punch", "afterimage", "vacuum"]) else 20.0
		if ready:
			c.draw_circle(ctr, R + 6.0 + sin(g.time * 4.0) * 2.0, Color(col, 0.18))
		c.draw_circle(ctr, R, Color(0, 0, 0, 0.6))
		# Cooldown: taartpunt die met de klok mee verdwijnt
		if not ready and k > 0.01:
			var pts := PackedVector2Array([ctr])
			var n := 32
			for i in n + 1:
				var an := -PI * 0.5 + TAU * k * float(i) / n
				pts.append(ctr + Vector2(cos(an), sin(an)) * R)
			c.draw_colored_polygon(pts, Color(col, 0.18))
		c.draw_arc(ctr, R, -PI * 0.5, -PI * 0.5 + TAU * (1.0 - k), 40, col if ready else Color(col, 0.8), 3.0)
		var icol := col if ready else Color(col, 0.45)
		if String(it[0]) == "punch":
			# Twee pijlpunten vooruit
			for dx: float in [-6.0, 3.0]:
				c.draw_polyline(PackedVector2Array([ctr + Vector2(dx - 4, -8), ctr + Vector2(dx + 4, 0), ctr + Vector2(dx - 4, 8)]), icol, 3.0)
		elif String(it[0]) == "vacuum":
			# Draaikolk: spiraal die naar binnen zuigt, met drie bolletjes
			var sp := PackedVector2Array()
			for i in 22:
				var an := -g.time * (4.0 if ready else 1.0) + i * 0.55
				sp.append(ctr + Vector2(cos(an), sin(an)) * (12.0 - i * 0.5))
			c.draw_polyline(sp, icol, 2.0)
			for q in 3:
				var an := g.time * 2.0 + q * TAU / 3.0
				c.draw_circle(ctr + Vector2(cos(an), sin(an)) * 13.0, 2.2, icol)
		else:
			SwarmIcons.draw(c, String(it[0]), ctr, 15.0, icol)
		if g.insect_army_enabled():
			if g._ab_pending.get("id", "") == String(it[0]):
				var calm := clampf(float(g._ab_pending.get("calm", 0.0)) / 0.3, 0.0, 1.0)
				var pending_col := col.lerp(Color.WHITE, 0.5 + 0.5 * sin(g.time * 16.0))
				c.draw_arc(ctr, R + 7, -PI * 0.5, -PI * 0.5 + TAU * maxf(calm, 0.02), 32, pending_col, 3.0, true)
				for dy: float in [-3.0, 3.0]:
					c.draw_line(ctr + Vector2(-R - 21, dy), ctr + Vector2(-R - 7, dy), pending_col, 2.0, true)
			elif String(it[0]) in ["punch", "afterimage"] and g.punch_charges > 1:
				for n in g.punch_charges:
					c.draw_circle(ctr + Vector2((n - (g.punch_charges - 1) * 0.5) * 7.0, R + 8), 2.0, col)
		else:
			var lab: String = it[4]
			var tw := font.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			c.draw_string_outline(font, ctr + Vector2(-tw * 0.5, R + 14), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.8))
			c.draw_string(font, ctr + Vector2(-tw * 0.5, R + 14), lab, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UI.TEXT)
			var state: String = it[5]
			var sw := font.get_string_size(state, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			var at := ctr + Vector2(-R - 12 - sw, 5)
			c.draw_string_outline(font, at, state, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 3, Color(0, 0, 0, 0.8))
			c.draw_string(font, at, state, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col if ready else UI.TEXT)
		y += 92.0


func _marker(c: Control, cam: Camera3D, p: Vector3, icon: String, col: Color, show_dist: bool, font: Font, sz: Vector2) -> void:
	var mid := sz * 0.5
	var behind := cam.is_position_behind(p)
	var sp := _to_screen(cam, p)
	var d := p.distance_to(game.dpos) / maxf(game.s, 0.001)
	var on := not behind and sp.x > 30 and sp.y > 30 and sp.x < sz.x - 30 and sp.y < sz.y - 30
	if on:
		var bob := sin(game.time * 4.0) * 3.0
		var at := sp + Vector2(0, -26 + bob)
		c.draw_circle(at, 13.0, Color(0, 0, 0, 0.5))
		SwarmIcons.draw(c, icon, at, 9.0, col)
		c.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, 13), at + Vector2(5, 13), at + Vector2(0, 19)]), col)
		if show_dist:
			var txt := "%dm" % int(d)
			c.draw_string_outline(font, at + Vector2(-14, -18), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.8))
			c.draw_string(font, at + Vector2(-14, -18), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		return
	var local := cam.global_transform.affine_inverse() * p
	var dir2 := Vector2(local.x, -local.y)
	if dir2.length() < 0.001:
		dir2 = Vector2(0, 1)
	dir2 = dir2.normalized()
	var kx := (mid.x - 70.0) / maxf(absf(dir2.x), 0.0001)
	var ky := (mid.y - 70.0) / maxf(absf(dir2.y), 0.0001)
	var edge := mid + dir2 * minf(kx, ky)
	var ang := dir2.angle()
	c.draw_colored_polygon(PackedVector2Array([edge + Vector2(30, 0).rotated(ang), edge + Vector2(18, 8).rotated(ang), edge + Vector2(18, -8).rotated(ang)]), col)
	c.draw_circle(edge, 13.0, Color(0, 0, 0, 0.5))
	SwarmIcons.draw(c, icon, edge, 9.0, col)
	if show_dist:
		var txt := "%dm" % int(d)
		c.draw_string_outline(font, edge + Vector2(-14, 30), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.8))
		c.draw_string(font, edge + Vector2(-14, 30), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)


# ------------------------------------------------------------------ level-up keuze

func _build_choices() -> void:
	choice_root = Control.new()
	choice_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	choice_root.visible = false
	choice_root.add_to_group("own_pad")  # eigen stick-besturing bij de upgrade-keuze
	add_child(choice_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.05, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	choice_root.add_child(dim)
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	vb.position = Vector2(-560, -270)
	vb.custom_minimum_size = Vector2(1120, 0)
	vb.add_theme_constant_override("separation", 18)
	choice_root.add_child(vb)
	var title := UI.neon_label("LEVEL UP!  Choose an upgrade", 40, Color(0.4, 1.0, 0.85))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	# Je uitrusting als vakjes: 5 wapens, 4 onderdelen, 2 tricks. Elk vakje heeft flapjes eronder
	# (één per level); de gekozen kaart licht zijn vakje en het nieuwe flapje alvast op.
	slot_bar = SlotBar.new()
	slot_bar.hud = self
	slot_bar.custom_minimum_size = Vector2(1120, 128)
	slot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(slot_bar)
	var row := UI.hbox(20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)
	for i in 3:
		var pc := PanelContainer.new()
		pc.custom_minimum_size = Vector2(340, 220)
		pc.mouse_filter = Control.MOUSE_FILTER_STOP
		var idx := i
		pc.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
				_pick(idx)
			elif ev is InputEventMouseMotion:
				_sel = idx
				_style_cards())
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 8)
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(cvb)
		row.add_child(pc)
		cards.append(pc)
	# Twee reroll-knoppen: elk één keer per run te gebruiken
	var rr := UI.hbox(16)
	rr.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(rr)
	for i in 2:
		var b := UI.button("🎲  REROLL", func() -> void: game.reroll_choice(), 18)
		b.custom_minimum_size = Vector2(190, 46)
		b.focus_mode = Control.FOCUS_NONE
		MainMenu._accent_button(b, Color(1.0, 0.82, 0.3), false)
		rr.add_child(b)
		reroll_btns.append(b)
	var hint := UI.label("Yaw (or roll) ← → to select, then hold the throttle stick up to choose  ·  hold pitch to reroll  ·  or 1 / 2 / 3 / R / click", 16, UI.DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)


func show_choices(ch: Array) -> void:
	_choices = ch
	_sel = 0
	_hold = 0.0
	# Eerst de sticks loslaten: zo kies je niet per ongeluk terwijl je nog aan het vliegen was
	_pitch_latch = true
	_thr_armed = false
	_roll_latch = true
	_pitch_latch = true
	for i in 3:
		var cvb := cards[i].get_child(0) as VBoxContainer
		for k in cvb.get_children():
			cvb.remove_child(k)
			k.queue_free()
		var c: Dictionary = ch[i]
		var col := SwarmUpgrades.color(c)
		var tag := ("EVOLUTION" if bool(SwarmUpgrades.SPECIALS[c.id].get("evolution", false)) else "SPECIAL") if String(c.kind) == "special" else "NEW" if int(c.lv) == 1 and String(c.kind) != "heal" and String(c.kind) != "score" else ("LV %d" % int(c.lv) if int(c.lv) > 0 else "")
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 14)
		head.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(head)
		var icon := SwarmIcons.IconView.new()
		icon.id = String(SwarmUpgrades.SPECIALS[c.id].icon) if String(c.kind) == "special" else String(c.id)
		icon.col = col
		icon.custom_minimum_size = Vector2(72, 72)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(icon)
		var tv := VBoxContainer.new()
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(tv)
		var top := UI.label("%d   %s" % [i + 1, tag], 15, col.darkened(0.1), 3)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tv.add_child(top)
		var nm := UI.neon_label(SwarmUpgrades.title(c), 24, col)
		nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.custom_minimum_size = Vector2(200, 0)
		tv.add_child(nm)
		var d := UI.label(SwarmUpgrades.describe(c), 17, UI.TEXT)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size = Vector2(300, 0)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(d)
	_yaw_hold = -1.0  # eerst yaw loslaten
	_style_cards()
	_style_rerolls()
	choice_root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Gebruikte rerolls worden grijs en zijn niet meer te klikken.
func _style_rerolls() -> void:
	for i in reroll_btns.size():
		var left := i < game.rerolls
		reroll_btns[i].disabled = not left
		reroll_btns[i].modulate = Color.WHITE if left else Color(1, 1, 1, 0.5)
		reroll_btns[i].text = "🎲  REROLL" if left else "USED"
		if left:
			# De reroll die de stick vult, kleurt mee
			var k := clampf(maxf(_yaw_hold, 0.0) / 0.7, 0.0, 1.0) if i == game.rerolls - 1 else 0.0
			reroll_btns[i].self_modulate = Color.WHITE.lerp(Color(1.6, 1.4, 0.6), k)


func _style_cards() -> void:
	for i in cards.size():
		var c: Dictionary = _choices[i] if i < _choices.size() else {kind = "heal", id = "heal", lv = 0}
		var col := SwarmUpgrades.color(c)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(col.r * 0.12, col.g * 0.12, col.b * 0.12, 0.95)
		sb.border_color = col if i == _sel else col.darkened(0.6)
		sb.set_border_width_all(4 if i == _sel else 1)
		sb.set_corner_radius_all(0)
		sb.set_content_margin_all(18)
		if i == _sel and _hold > 0.0:
			sb.bg_color = sb.bg_color.lerp(col * 0.5, _hold / 0.6)
		cards[i].add_theme_stylebox_override("panel", sb)


func _choice_input(delta: float) -> void:
	var st := Calibration.get_sticks(delta)
	var roll: float = st.get("roll", 0.0)
	var pitch: float = st.get("pitch", 0.0)
	var thr: float = st.get("throttle", 0.0)
	# Gas naar voren kiest ook, maar pas nadat hij eerst onder de helft was (een zender veert niet terug)
	if thr < 0.55:
		_thr_armed = true
	# Kiezen: yaw (linker stick) of roll links/rechts tikken
	var yaw: float = st.get("yaw", 0.0)
	var side := yaw if absf(yaw) > absf(roll) else roll
	if absf(side) > 0.6:
		if not _roll_latch:
			_sel = (_sel + (1 if side > 0.0 else -1) + 3) % 3
			_roll_latch = true
			_hold = 0.0
			Sound.play("click")
	elif absf(side) < 0.3:
		_roll_latch = false
	# Pitch vasthouden (voor of achter) = reroll
	if _yaw_hold < 0.0:
		if absf(pitch) < 0.3:
			_yaw_hold = 0.0
	elif absf(pitch) > 0.7 and game.rerolls > 0:
		_yaw_hold += delta
		_style_rerolls()
		if _yaw_hold > 0.7:
			game.reroll_choice()
			return
	elif _yaw_hold > 0.0:
		_yaw_hold = 0.0
		_style_rerolls()
	# Bevestigen alleen met de linker stick: gas naar voren vasthouden
	if _thr_armed and thr > 0.85:
		_hold += delta
		if _hold > 0.6:
			_pick(_sel)
			return
	else:
		_hold = 0.0
	_style_cards()


func _unhandled_input(event: InputEvent) -> void:
	if not choice_root.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_1, KEY_KP_1:
				_pick(0)
			KEY_2, KEY_KP_2:
				_pick(1)
			KEY_3, KEY_KP_3:
				_pick(2)
			KEY_LEFT:
				_sel = (_sel + 2) % 3
				_style_cards()
			KEY_RIGHT:
				_sel = (_sel + 1) % 3
				_style_cards()
			KEY_ENTER, KEY_SPACE:
				_pick(_sel)
			KEY_R:
				game.reroll_choice()
		get_viewport().set_input_as_handled()


func _pick(i: int) -> void:
	if not choice_root.visible or i >= _choices.size():
		return
	choice_root.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	Sound.play("ding")
	game.apply_choice(_choices[i])


## Uitrusting als vakjes in het level-up scherm. Per groep (wapens, onderdelen, tricks) een rij
## vakjes met het pictogram, en daaronder flapjes: één per level, gevuld tot het huidige level.
## De kaart die je nu kiest laat zien waar hij terechtkomt (knipperend vakje of flapje).
class SlotBar:
	extends Control
	var hud: SwarmHUD

	func _draw() -> void:
		var g := hud.game
		if g == null:
			return
		var font := ThemeDB.fallback_font
		var sel: Dictionary = hud._choices[hud._sel] if hud._sel < hud._choices.size() else {}
		var blink := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.009)
		var groups := [
			["WEAPONS", "weapon", g.weapons, SwarmUpgrades.MAX_WEAPONS, 66.0],
			["GEAR", "passive", g.passives, SwarmUpgrades.MAX_PASSIVES, 52.0],
			["TRICKS", "ability", g.abilities, SwarmUpgrades.MAX_ABILITIES, 52.0],
		]
		var gap := 10.0
		var group_gap := 44.0
		var total := 0.0
		for gr: Array in groups:
			total += int(gr[3]) * (float(gr[4]) + gap) - gap
		total += group_gap * (groups.size() - 1)
		var x := (size.x - total) * 0.5
		for gr: Array in groups:
			var kind: String = gr[1]
			var have: Dictionary = gr[2]
			var n: int = gr[3]
			var box: float = gr[4]
			var ids: Array = have.keys()
			var label := "%s  %d/%d" % [gr[0], ids.size(), n]
			draw_string(font, Vector2(x, 12), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UI.DIM)
			for i in n:
				var r := Rect2(x + i * (box + gap), 20, box, box)
				var id: String = String(ids[i]) if i < ids.size() else ""
				var lv := int(have[id]) if id != "" else 0
				var cap := 5
				var col := Color(0.6, 0.85, 1.0)
				# Komt de gekozen kaart hier terecht?
				var target := false
				if String(sel.get("kind", "")) == kind:
					if id == String(sel.id):
						target = true
					elif id == "" and i == ids.size() and not have.has(String(sel.id)):
						target = true
						id = String(sel.id)
				if id != "":
					cap = _cap(kind, id)
					col = _col(kind, id)
				var bg := Color(col.r * 0.15, col.g * 0.15, col.b * 0.15, 0.95) if lv > 0 else Color(0.05, 0.06, 0.08, 0.85)
				draw_rect(r, bg)
				var bc := col if lv > 0 else Color(1, 1, 1, 0.18)
				if target:
					bc = col.lerp(Color.WHITE, blink * 0.6)
					draw_rect(r.grow(4.0), Color(col, 0.25 + 0.2 * blink), false, 3.0)
				draw_rect(r, bc, false, 2.0)
				if id != "":
					var ic := col if lv > 0 else Color(col, 0.35 + 0.5 * blink)
					SwarmIcons.draw(self, id, r.get_center(), box * 0.3, ic)
				else:
					draw_string(font, r.get_center() + Vector2(-4, 5), "+", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.2))
				# Flapjes: één per level, als labeltjes die onder het vakje hangen
				var fw := (box - 4.0) / float(cap)
				for k in cap:
					# Elk flapje is een lintje met een inkeping onderaan; hogere levels hangen iets langer
					var fx0 := r.position.x + 2.0 + k * fw + 1.0
					var fh := 14.0 + k * 2.0
					var fy := r.end.y + 2.0 + (sin(Time.get_ticks_msec() * 0.004 + k) * 1.5 if target and k == lv else 0.0)
					var fwid := fw - 2.0
					var filled := k < lv
					var next := target and k == lv
					var fc := col if filled else Color(1, 1, 1, 0.1)
					if next:
						fc = Color(col.lerp(Color.WHITE, 0.3), 0.35 + 0.65 * blink)
					var notch := minf(5.0, fwid * 0.45)
					draw_colored_polygon(PackedVector2Array([Vector2(fx0, fy), Vector2(fx0 + fwid, fy), Vector2(fx0 + fwid, fy + fh),
						Vector2(fx0 + fwid * 0.5, fy + fh - notch), Vector2(fx0, fy + fh)]), fc)
					if filled or next:
						draw_rect(Rect2(fx0, fy, fwid, 2.0), fc.lightened(0.4))
				if lv >= cap and lv > 0:
					draw_string(font, Vector2(r.position.x, r.end.y + 38), "MAX", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
			x += n * (box + gap) - gap + group_gap

	func _cap(kind: String, id: String) -> int:
		match kind:
			"weapon":
				return int(SwarmUpgrades.WEAPONS[id].cap)
			"passive":
				return int(SwarmUpgrades.PASSIVES[id].cap)
		return int(SwarmUpgrades.ABILITIES[id].cap)

	func _col(kind: String, id: String) -> Color:
		match kind:
			"weapon":
				return SwarmUpgrades.WEAPONS[id].color
			"ability":
				return SwarmUpgrades.ABILITIES[id].color
			"passive":
				return SwarmUpgrades.color({kind = "passive", id = id})
		return Color(0.6, 0.85, 1.0)
