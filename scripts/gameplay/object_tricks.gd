class_name ObjectTricks
extends Node
## Tricks die bij een object horen (zoals in Tony Hawk een trick op een specifieke rail):
##
## - **Trick-borden**: een verkeersbord vóór een obstakel toont een trick. Doe die trick
##   bij dat obstakel = bonuspunten + extra multiplier.
## - **Palen**: Trippy Spin / 360 Yaw vlak langs een paal = "Barber Pole" (omhoog of omlaag).
##   Een heel rondje óm de paal vliegen = "Orbit".
## - **Raam-ladder**: ramen boven elkaar. Door een raam, Split-S, door het raam eronder,
##   Split-S, ... (of omhoog met een Reverse Split-S). Elke trede telt op.

var level: Level
var combo: ComboSystem
var drone: Drone
var hud: HUD

## Lopende ladder-ketens: ladder_id -> {index, time, dir, count, tricks_since}
var _ladders: Dictionary = {}
const LADDER_WINDOW := 4.0  # max seconden tussen twee treden


func setup(l: Level, c: ComboSystem, d: Drone, h: HUD) -> void:
	level = l
	combo = c
	drone = d
	hud = h
	combo.trick_performed.connect(_on_trick)
	level.ladder_window.connect(_on_ladder_window)


func _physics_process(delta: float) -> void:
	if drone == null:
		return
	for z in level.trick_zones:
		var tz := z as TrickZone
		if tz.kind == "pole":
			_track_orbit(tz, delta)


# ------------------------------------------------------------------ borden & palen

func _on_trick(n: String, _p: int) -> void:
	if n.begins_with("Gap: ") or n.begins_with("★") or n in ["Orbit", "Stone Dodge"] or n.begins_with("Barber") \
			or n.begins_with("Split-S Ladder") or n == "LADDER MASTER":
		return
	for ladder_id in _ladders:
		(_ladders[ladder_id].tricks_since as Array).append(n)
	for z in level.trick_zones:
		var tz := z as TrickZone
		if not tz.is_active() or not (n in tz.tricks):
			continue
		match tz.kind:
			"sign":
				if tz.used:
					continue
				tz.used = true
				combo.add_trick("★ " + tz.label, tz.points)
				combo.multiplier += 1  # bord-bonus: één extra multiplier
				hud.show_message("SIGN BONUS: %s!  +1×" % tz.label.to_upper(), UI.YELLOW, 1.4)
				Sound.play("ding", 1.2)
				tz.light_up()
			"pole":
				var vy := drone.linear_velocity.y
				var up := vy > drone.build.size_m() * 4.0
				var down := vy < -drone.build.size_m() * 4.0
				var nm := "Barber Pole ↑" if up else ("Barber Pole ↓" if down else "Pole Spin")
				combo.add_trick(nm, tz.points + (300 if up or down else 0))
				hud.show_message(nm.to_upper() + "!", UI.ACCENT, 1.0)


func _track_orbit(tz: TrickZone, _delta: float) -> void:
	var rel := drone.global_position - tz.global_position
	var flat := Vector2(rel.x, rel.z)
	if flat.length() > tz.orbit_radius or flat.length() < 0.01 or not drone.armed or drone.recovering > 0.0:
		tz.orbit_acc = 0.0
		tz.orbit_prev = INF
		return
	var a := atan2(flat.y, flat.x)
	if tz.orbit_prev != INF:
		tz.orbit_acc += wrapf(a - tz.orbit_prev, -PI, PI)
	tz.orbit_prev = a
	if absf(tz.orbit_acc) >= TAU:
		tz.orbit_acc = 0.0
		combo.add_trick("Orbit", 500)
		hud.show_message("ORBIT!", UI.BLUE, 1.0)


# ------------------------------------------------------------------ raam-ladder

func _on_ladder_window(ladder_id: int, index: int, total: int) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var st: Dictionary = _ladders.get(ladder_id, {})
	var chained := false
	if not st.is_empty() and now - float(st.time) < LADDER_WINDOW:
		var step := index - int(st.index)
		var tr: Array = st.tricks_since
		# Omlaag: Split-S. Omhoog: Reverse Split-S. (Andere tricks ertussen mag.)
		if step == -1 and ("Split-S" in tr or "Matty Flip" in tr):
			chained = true
			st.dir = -1
		elif step == 1 and ("Reverse Split-S" in tr or "Power Loop" in tr):
			chained = true
			st.dir = 1
	if chained:
		st.count = int(st.count) + 1
		var c: int = st.count
		combo.add_trick("Split-S Ladder ×%d" % c if int(st.dir) < 0 else "Reverse Ladder ×%d" % c, 300 * c)
		hud.show_message("LADDER ×%d" % c, UI.YELLOW, 1.0)
		Sound.play("ding", 1.0 + c * 0.06)
		if c >= total - 1:
			combo.add_trick("LADDER MASTER", 3000)
			hud.show_message("LADDER MASTER!  all %d windows" % total, UI.GOOD, 2.5)
			Sound.play("fanfare")
	else:
		st = {count = 0, dir = 0}
	st.index = index
	st.time = now
	st.tricks_since = []
	_ladders[ladder_id] = st
