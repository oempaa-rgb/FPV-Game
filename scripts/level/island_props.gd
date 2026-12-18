class_name IslandProps
extends IslandKit
## Gedetailleerde props voor het Verloren Eiland: gebouwen, voertuigen, meubels, borden,
## overwoekering. Elke prop is opgebouwd uit veel kleine onderdelen (die IslandKit samenvoegt).
## Lokale coördinaten: voorkant = +Z, origin = midden op de grond.


# =================================================================== materiaal-snelkoppelingen

func wd(c: Color, moss: float = -1.0) -> StandardMaterial3D:
	return surf(c, "wood", moss)


func pt(c: Color, moss: float = -1.0) -> StandardMaterial3D:
	return surf(c, "paint", moss)


func mt(c: Color, moss: float = -1.0) -> StandardMaterial3D:
	return surf(c, "metal", moss)


func ru(c: Color = Color(0.45, 0.25, 0.14), moss: float = -1.0) -> StandardMaterial3D:
	return surf(c, "rust", moss)


func cn(c: Color = Color(0.55, 0.55, 0.52), moss: float = -1.0) -> StandardMaterial3D:
	return surf(c, "concrete", moss)


func ps(c: Color, moss: float = -1.0) -> StandardMaterial3D:
	return surf(c, "plaster", moss)


func fb(c: Color, moss: float = -1.0) -> StandardMaterial3D:
	return surf(c, "fabric", moss)


func pl(c: Color) -> StandardMaterial3D:
	return surf(c, "plastic", 0.0)


func rb() -> StandardMaterial3D:
	return surf(Color(0.09, 0.09, 0.1), "rubber", 0.0)


func stl(c: Color = Color(0.7, 0.72, 0.75)) -> StandardMaterial3D:
	return surf(c, "steel", 0.0)


func rk(c: Color = Color(0.45, 0.43, 0.4), moss: float = -1.0) -> StandardMaterial3D:
	return surf(c, "rock", moss)


func lf(c: Color) -> StandardMaterial3D:
	return surf(c, "leaf", 0.0)


func pane() -> StandardMaterial3D:
	return glass(Color(0.6, 0.75, 0.8), 0.25)


## Wereld-positie (whoop) van een lokaal punt in groep g.
func wp(g: Node3D, local: Vector3) -> Vector3:
	return (_rel_xf(g) * (local * s)) / s


func gyaw(g: Node3D) -> float:
	return rad_to_deg(_rel_xf(g).basis.get_euler().y)


## Label3D als kind van een groep (lokale coördinaten).
func lab(g: Node3D, pos: Vector3, text: String, c: Color, px: float, rot: Vector3 = Vector3.ZERO,
		font_size: int = 64, outline: bool = false) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font_size
	l.pixel_size = px * s
	l.modulate = c
	l.outline_size = 8 if outline else 0
	l.outline_modulate = Color(0, 0, 0, 0.7)
	l.double_sided = false
	l.position = pos * s
	l.rotation_degrees = rot
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	g.add_child(l)
	return l


## Cilinder (of buis) tussen twee punten.
func rod(g: Node3D, a: Vector3, b: Vector3, d: float, m: Material, collide: bool = true, kind: String = "cyl") -> void:
	var dir := b - a
	var ln := dir.length()
	if ln < 0.001:
		return
	var bas := Basis(Quaternion(Vector3.UP, dir / ln))
	part(g, kind, (a + b) * 0.5, v(d, ln, d), m, bas.get_euler() * (180.0 / PI), collide)


## Plank/balk (box) tussen twee punten, dikte t x t2.
func plank(g: Node3D, a: Vector3, b: Vector3, t: float, t2: float, m: Material, collide: bool = true) -> void:
	var dir := b - a
	var ln := dir.length()
	if ln < 0.001:
		return
	var bas := Basis(Quaternion(Vector3.UP, dir / ln))
	part(g, "box", (a + b) * 0.5, v(t, ln, t2), m, bas.get_euler() * (180.0 / PI), collide)


## Muur langs lokale X (lengte ln, hoogte h, dikte t) met openingen [[x0, x1, y0, y1], ...].
## pos = midden onderaan de muur.
func wall_x(g: Node3D, pos: Vector3, ln: float, h: float, t: float, m: Material, openings: Array = [], yaw: float = 0.0) -> void:
	var w := sub(g, pos, v(0, yaw, 0))
	var ops := openings.duplicate()
	ops.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var x := -ln * 0.5
	for o: Array in ops:
		var ox0: float = o[0]
		var ox1: float = o[1]
		var oy0: float = o[2]
		var oy1: float = o[3]
		if ox0 > x + 0.001:
			bx(w, v((x + ox0) * 0.5, h * 0.5, 0), v(ox0 - x, h, t), m)
		if oy0 > 0.001:
			bx(w, v((ox0 + ox1) * 0.5, oy0 * 0.5, 0), v(ox1 - ox0, oy0, t), m)
		if oy1 < h - 0.001:
			bx(w, v((ox0 + ox1) * 0.5, (oy1 + h) * 0.5, 0), v(ox1 - ox0, h - oy1, t), m)
		x = ox1
	if x < ln * 0.5 - 0.001:
		bx(w, v((x + ln * 0.5) * 0.5, h * 0.5, 0), v(ln * 0.5 - x, h, t), m)


## Raamkozijn met roedes en (deels kapotte) ruiten. c = midden van het raam, in vlak XY van groep g.
func window_frame(g: Node3D, c: Vector3, w: float, h: float, trim: Material, broken: float = 0.3, open: bool = false, yaw: float = 0.0) -> void:
	var f := sub(g, c, v(0, yaw, 0))
	var t := 0.08
	bx(f, v(0, h * 0.5 + t * 0.5, 0), v(w + t * 2, t, 0.22), trim, Vector3.ZERO, false)
	bx(f, v(0, -h * 0.5 - t * 0.5, 0.05), v(w + t * 3, t * 1.2, 0.34), trim, Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		bx(f, v(sx * (w * 0.5 + t * 0.5), 0, 0), v(t, h, 0.22), trim, Vector3.ZERO, false)
	if open:
		return
	bx(f, v(0, 0, 0), v(0.04, h, 0.06), trim, Vector3.ZERO, false)
	bx(f, v(0, 0, 0), v(w, 0.04, 0.06), trim, Vector3.ZERO, false)
	for px: float in [-1.0, 1.0]:
		for py: float in [-1.0, 1.0]:
			if rng.randf() < broken:
				# kapot: alleen een scherf in de hoek
				part(f, "prism", v(px * w * 0.32, py * h * 0.3, 0), v(0.02, h * 0.2, w * 0.2), pane(), v(0, 90, rng.randf_range(-30, 30)), false)
				continue
			bx(f, v(px * w * 0.25, py * h * 0.25, 0), v(w * 0.48, h * 0.48, 0.02), pane(), Vector3.ZERO, false)


## Klimop/lianen tegen een muur: verticale ranken met bladeren. pos = midden onderaan, langs lokale X.
func wall_vines(g: Node3D, pos: Vector3, width: float, h: float, density: float = 1.0, yaw: float = 0.0) -> void:
	var w := sub(g, pos, v(0, yaw, 0))
	var n := int(width * 0.8 * density) + 1
	for k in n:
		var x := rng.randf_range(-width * 0.5, width * 0.5)
		var top := h * rng.randf_range(0.4, 1.0)
		var y := 0.0
		var px := x
		while y < top:
			var ny := y + rng.randf_range(0.5, 0.9)
			var nx := px + rng.randf_range(-0.25, 0.25)
			rod(w, v(px, y, 0.06), v(nx, minf(ny, top), 0.06), 0.05, surf(Color(0.3, 0.25, 0.12), "wood", 0.6), false)
			for q in 2:
				part(w, "sphere", v(nx + rng.randf_range(-0.2, 0.2), ny - rng.randf_range(0, 0.3), 0.12),
					v(rng.randf_range(0.25, 0.45), rng.randf_range(0.2, 0.35), 0.0), lf(pick(_greens())), v(0, 0, rng.randf_range(0, 90)), false)
			px = nx
			y = ny


## Hangende liaan van a naar beneden (lengte ln), licht slingerend.
func hang_vine(g: Node3D, a: Vector3, ln: float) -> void:
	var p := a
	var steps := int(ln / 0.9) + 1
	for k in steps:
		var q := p + v(rng.randf_range(-0.15, 0.15), -ln / steps, rng.randf_range(-0.15, 0.15))
		rod(g, p, q, 0.07, surf(Color(0.32, 0.3, 0.15), "wood", 0.5), false)
		if rng.randf() < 0.7:
			part(g, "sphere", q + v(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)),
				v(0.3, 0.22, 0), lf(pick(_greens())), Vector3.ZERO, false)
		p = q


func _greens() -> Array:
	return [Color(0.2, 0.42, 0.12), Color(0.26, 0.5, 0.16), Color(0.17, 0.36, 0.1), Color(0.33, 0.55, 0.18), Color(0.22, 0.46, 0.2)]


# =================================================================== kleine props

## Houten kist met latten, randen en stencil-tekst.
func crate(p: Vector3, sz: float, yaw: float, stencil: String = "", c: Color = Color(0.55, 0.42, 0.26)) -> void:
	var g := sub(L, p, v(0, yaw, 0))
	var m := wd(c)
	var e := wd(c.darkened(0.25))
	bx(g, v(0, sz * 0.5, 0), v(sz * 0.94, sz * 0.94, sz * 0.94), m)
	var t := sz * 0.08
	for sx: float in [-1.0, 1.0]:
		for sz2: float in [-1.0, 1.0]:
			bx(g, v(sx * sz * 0.47, sz * 0.5, sz2 * sz * 0.47), v(t, sz, t), e, Vector3.ZERO, false)
			bx(g, v(0, sz * 0.5 + sx * sz * 0.47, sz2 * sz * 0.47), v(sz, t, t), e, Vector3.ZERO, false)
			bx(g, v(sz2 * sz * 0.47, sz * 0.5 + sx * sz * 0.47, 0), v(t, t, sz), e, Vector3.ZERO, false)
	# Diagonale schoren voor en achter
	for sz2: float in [-1.0, 1.0]:
		bx(g, v(0, sz * 0.5, sz2 * sz * 0.48), v(t * 0.8, sz * 1.25, t * 0.5), e, v(0, 0, 45), false)
	if stencil != "":
		lab(g, v(0, sz * 0.55, sz * 0.5 + 0.01), stencil, Color(0.1, 0.08, 0.06, 0.85), sz * 0.004, Vector3.ZERO, 48)


## Olievat (gekleurd, met ribbels). leak = groen gloeiend plasje.
func barrel(p: Vector3, c: Color, tipped: bool = false, leak: bool = false, txt: String = "") -> void:
	var g := sub(L, p, v(0, rng.randf_range(0, 360), 90.0 if tipped else 0.0))
	var y0 := 0.0 if not tipped else 0.0
	var m := mt(c)
	part(g, "cyl", v(0, 0.45 + y0, 0), v(0.6, 0.9, 0), m)
	for y: float in [0.05, 0.3, 0.6, 0.86]:
		part(g, "cyl", v(0, y + y0, 0), v(0.63, 0.04, 0), mt(c.darkened(0.2)), Vector3.ZERO, false)
	part(g, "cyl", v(0.15, 0.91 + y0, 0.1), v(0.08, 0.03, 0), mt(c.darkened(0.3)), Vector3.ZERO, false)
	if txt != "":
		lab(g, v(0, 0.48, 0.31), txt, Color(0.08, 0.08, 0.08), 0.0028, Vector3.ZERO, 40)
	if leak:
		part(L, "cyl", p + v(0.4, 0.02, 0.5), v(1.6, 0.02, 0), glo(Color(0.35, 1.0, 0.2), 1.8), Vector3.ZERO, false)


## Bord op palen. style: wood, warn, bio, corp, red, white. lines: tekst (met \n).
func signboard(p: Vector3, yaw: float, text: String, style: String = "wood", w: float = 2.4, h: float = 1.2, post_h: float = 1.4) -> Node3D:
	var pal := {
		"wood": [Color(0.5, 0.36, 0.22), Color(0.36, 0.25, 0.15), Color(0.95, 0.93, 0.85)],
		"warn": [Color(0.95, 0.78, 0.1), Color(0.08, 0.08, 0.08), Color(0.08, 0.08, 0.08)],
		"bio": [Color(0.95, 0.75, 0.05), Color(0.1, 0.1, 0.1), Color(0.1, 0.1, 0.1)],
		"corp": [Color(0.12, 0.3, 0.5), Color(0.85, 0.85, 0.85), Color(0.95, 0.97, 1.0)],
		"red": [Color(0.75, 0.1, 0.08), Color(0.9, 0.9, 0.9), Color(1.0, 0.97, 0.95)],
		"white": [Color(0.9, 0.9, 0.86), Color(0.2, 0.2, 0.2), Color(0.12, 0.12, 0.14)],
	}
	var c: Array = pal.get(style, pal["wood"])
	var g := sub(L, p, v(0, yaw, rng.randf_range(-4, 4)))
	var post_m: Material = wd(Color(0.38, 0.28, 0.18)) if style == "wood" else mt(Color(0.5, 0.5, 0.52))
	for sx: float in [-1.0, 1.0]:
		part(g, "cyl" if style != "wood" else "box", v(sx * w * 0.38, (post_h + h) * 0.5, -0.06), v(0.12, post_h + h, 0.12), post_m)
	var board := wd(c[0]) if style == "wood" else pt(c[0], 0.15)
	bx(g, v(0, post_h + h * 0.5, 0), v(w, h, 0.07), board)
	# Rand
	var fm := pt(c[1], 0.1)
	bx(g, v(0, post_h + h - 0.04, 0.04), v(w, 0.08, 0.02), fm, Vector3.ZERO, false)
	bx(g, v(0, post_h + 0.04, 0.04), v(w, 0.08, 0.02), fm, Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * (w * 0.5 - 0.04), post_h + h * 0.5, 0.04), v(0.08, h, 0.02), fm, Vector3.ZERO, false)
	if style == "wood":
		for k in 3:
			bx(g, v(0, post_h + h * (0.2 + k * 0.3), 0.04), v(w * 0.98, 0.015, 0.01), wd(c[1]), Vector3.ZERO, false)
	var lines := text.count("\n") + 1
	var px := minf(h / (lines * 60.0 + 10.0), w / (text.length() / lines * 38.0 + 10.0)) * 0.95
	lab(g, v(0, post_h + h * 0.5, 0.055), text, c[2], px, Vector3.ZERO, 64)
	return g


## Gevarendriehoek op een paal met uitroepteken (of een ander teken).
func warn_triangle(p: Vector3, yaw: float, mark: String = "!", sub_text: String = "") -> void:
	var g := sub(L, p, v(0, yaw, rng.randf_range(-6, 6)))
	part(g, "cyl", v(0, 1.0, -0.05), v(0.08, 2.0, 0), mt(Color(0.55, 0.55, 0.57)))
	part(g, "prism", v(0, 2.3, 0), v(0.04, 0.95, 1.1), pt(Color(0.1, 0.1, 0.1), 0.1), v(0, 90, 0), false)
	part(g, "prism", v(0, 2.27, 0.025), v(0.04, 0.78, 0.9), pt(Color(1.0, 0.8, 0.08), 0.1), v(0, 90, 0), false)
	lab(g, v(0, 2.2, 0.05), mark, Color(0.05, 0.05, 0.05), 0.008, Vector3.ZERO, 64)
	if sub_text != "":
		bx(g, v(0, 1.55, 0), v(1.0, 0.32, 0.04), pt(Color(0.95, 0.95, 0.92), 0.1), Vector3.ZERO, false)
		lab(g, v(0, 1.55, 0.03), sub_text, Color(0.08, 0.08, 0.08), 0.0042, Vector3.ZERO, 40)


## Wegwijzer met meerdere planken (naar locaties).
func signpost(p: Vector3, arrows: Array) -> void:
	var g := sub(L, p, v(0, 0, rng.randf_range(-3, 3)))
	part(g, "box", v(0, 1.6, 0), v(0.16, 3.2, 0.16), wd(Color(0.4, 0.3, 0.2)))
	for k in arrows.size():
		var a: Array = arrows[k]
		var yaw: float = a[1]
		var arm := sub(g, v(0, 2.8 - k * 0.42, 0), v(0, yaw, rng.randf_range(-5, 5)))
		var col: Color = [Color(0.85, 0.82, 0.72), Color(0.7, 0.55, 0.35), Color(0.6, 0.7, 0.6)][k % 3]
		bx(arm, v(0.95, 0, 0), v(1.6, 0.32, 0.05), wd(col), Vector3.ZERO, false)
		part(arm, "prism", v(1.85, 0, 0), v(0.05, 0.32, 0.4), wd(col), v(0, 90, -90), false)
		lab(arm, v(0.95, 0, 0.03), a[0], Color(0.12, 0.1, 0.08), 0.0034, Vector3.ZERO, 44)
		lab(arm, v(0.95, 0, -0.03), a[0], Color(0.12, 0.1, 0.08), 0.0034, v(0, 180, 0), 44)


## Bandrecorder met logboek: wordt opgepakt door IslandLore (de lichtzuil gaat dan uit).
func recorder(p: Vector3, yaw: float) -> Node3D:
	var g := sub(L, p, v(0, yaw, 0))
	bx(g, v(0, 0.09, 0), v(0.5, 0.18, 0.3), pl(Color(0.2, 0.2, 0.22)))
	bx(g, v(0, 0.185, 0.02), v(0.42, 0.012, 0.2), pl(Color(0.35, 0.35, 0.38)), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		part(g, "cyl", v(sx * 0.1, 0.195, 0.02), v(0.12, 0.02, 0), pl(Color(0.75, 0.72, 0.65)), Vector3.ZERO, false)
	for k in 4:
		bx(g, v(-0.15 + k * 0.1, 0.19, -0.11), v(0.07, 0.03, 0.05), pl(Color(0.6, 0.6, 0.62)), Vector3.ZERO, false)
	bx(g, v(0.18, 0.1, 0.151), v(0.08, 0.1, 0.01), pl(Color(0.05, 0.05, 0.05)), Vector3.ZERO, false)
	# Knipperend LEDje en lichtzuil (niet samengevoegd: ze veranderen)
	var led := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.03 * s
	sm.height = 0.06 * s
	sm.material = neon(Color(1, 0.1, 0.1), 5.0)
	led.mesh = sm
	led.position = v(0.2, 0.19, 0.12) * s
	led.name = "Led"
	g.add_child(led)
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02 * s
	cm.bottom_radius = 0.25 * s
	cm.height = 14.0 * s
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1.0, 0.75, 0.3, 0.22)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.material = bm
	beam.mesh = cm
	beam.position = v(0, 7.0, 0) * s
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.name = "Beam"
	g.add_child(beam)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.75, 0.35)
	ol.light_energy = 1.2
	ol.omni_range = 2.5 * s
	ol.position = v(0, 0.6, 0) * s
	ol.name = "Glow"
	g.add_child(ol)
	return g


## Lantaarnpaal (werkend = flikkerend licht).
func lamp_post(p: Vector3, yaw: float, working: bool, c: Color = Color(1.0, 0.78, 0.45), h: float = 5.0) -> void:
	var g := sub(L, p, v(rng.randf_range(-3, 3), yaw, rng.randf_range(-3, 3)))
	part(g, "cyl", v(0, 0.3, 0), v(0.4, 0.6, 0), cn())
	part(g, "cyl", v(0, h * 0.5, 0), v(0.14, h, 0), mt(Color(0.25, 0.3, 0.28)))
	plank(g, v(0, h - 0.2, 0), v(0.9, h + 0.1, 0), 0.08, 0.08, mt(Color(0.25, 0.3, 0.28)), false)
	bx(g, v(1.0, h, 0), v(0.6, 0.14, 0.3), mt(Color(0.22, 0.26, 0.24)), Vector3.ZERO, false)
	bx(g, v(1.0, h - 0.09, 0), v(0.46, 0.04, 0.2), glo(c, 2.5) if working else pane(), Vector3.ZERO, false)
	if working:
		var l := OmniLight3D.new()
		l.light_color = c
		l.light_energy = 1.6
		l.omni_range = 9.0 * s
		l.position = v(1.0, h - 0.3, 0) * s
		g.add_child(l)
	for k in 3:
		hang_vine(g, v(rng.randf_range(-0.1, 0.9), h, rng.randf_range(-0.1, 0.1)), rng.randf_range(1.0, 3.5))


## Houten elektriciteitspaal met dwarsbalk en isolatoren. Geeft de draad-ophangpunten terug.
func power_pole(p: Vector3, yaw: float, lean: float = 0.0) -> Array:
	var g := sub(L, p, v(lean, yaw, rng.randf_range(-2, 2)))
	var h := 9.0
	part(g, "cyl", v(0, h * 0.5, 0), v(0.32, h, 0), wd(Color(0.36, 0.27, 0.18)))
	bx(g, v(0, h - 0.6, 0), v(2.6, 0.18, 0.18), wd(Color(0.34, 0.25, 0.16)), Vector3.ZERO, false)
	for k in 2:
		plank(g, v((k * 2 - 1) * 0.9, h - 0.7, 0), v(0, h - 1.5, 0), 0.07, 0.07, mt(Color(0.4, 0.4, 0.4)), false)
	var out: Array = []
	for x: float in [-1.1, 0.0, 1.1]:
		part(g, "cyl", v(x, h - 0.4, 0), v(0.12, 0.22, 0), pl(Color(0.35, 0.55, 0.4)), Vector3.ZERO, false)
		out.append(wp(g, v(x, h - 0.3, 0)))
	# Transformator op sommige palen
	if rng.randf() < 0.35:
		part(g, "cyl", v(0, h - 2.6, 0.35), v(0.6, 0.9, 0), mt(Color(0.5, 0.52, 0.5)), Vector3.ZERO, false)
	for k in 2:
		hang_vine(g, v(rng.randf_range(-1.2, 1.2), h - 0.6, 0), rng.randf_range(1.5, 4.0))
	return out


## Elektriciteitsleiding langs punten (paal elke ~22 eenheden), doorhangende draden.
func power_line(pts: Array) -> void:
	var prev: Array = []
	for k in pts.size():
		var p: Vector3 = pts[k]
		var nxt: Vector3 = pts[mini(k + 1, pts.size() - 1)]
		var prv: Vector3 = pts[maxi(k - 1, 0)]
		var yaw := rad_to_deg(atan2(nxt.x - prv.x, nxt.z - prv.z)) + 90.0
		var broken := rng.randf() < 0.12
		var tops := power_pole(p, yaw, rng.randf_range(10, 25) if broken else rng.randf_range(-3, 3))
		if not prev.is_empty() and not broken:
			for w in 3:
				var a: Vector3 = prev[w]
				var b: Vector3 = tops[w]
				var segs := 5
				var sag := a.distance_to(b) * 0.04
				var last := a
				for q in range(1, segs + 1):
					var t := float(q) / segs
					var pnt := a.lerp(b, t) - v(0, sag * 4.0 * t * (1.0 - t), 0)
					rod(L, last, pnt, 0.035, mt(Color(0.08, 0.08, 0.08), 0.0), false)
					last = pnt
		prev = tops if not broken else []


## Gaashek met palen, bovenbuis en prikkeldraad. a en b op de grond (y wordt door de aanroeper gezet).
func fence(a: Vector3, b: Vector3, h: float = 2.4, broken_p: float = 0.15) -> void:
	var dir := b - a
	var ln := Vector2(dir.x, dir.z).length()
	var n := maxi(1, int(ln / 3.0))
	var mesh_m := glass(Color(0.25, 0.27, 0.27), 0.45)
	var post_m := mt(Color(0.5, 0.52, 0.5))
	for k in n:
		var p0 := a.lerp(b, float(k) / n)
		var p1 := a.lerp(b, float(k + 1) / n)
		part(L, "cyl", p0 + v(0, h * 0.5, 0), v(0.1, h, 0), post_m)
		var yaw := rad_to_deg(atan2(p1.x - p0.x, p1.z - p0.z)) + 90.0
		var mid := (p0 + p1) * 0.5
		if rng.randf() < broken_p:
			# omgevallen paneel
			bx(L, mid + v(0, 0.06, 0), v(p0.distance_to(p1), 0.04, h * 0.9), mesh_m, v(0, yaw, 0), false)
			continue
		bx(L, mid + v(0, h * 0.5, 0), v(p0.distance_to(p1), h * 0.95, 0.03), mesh_m, v(0, yaw, 0))
		rod(L, p0 + v(0, h, 0), p1 + v(0, h, 0), 0.06, post_m, false)
		for wy: float in [0.15, 0.3, 0.45]:
			rod(L, p0 + v(0, h + wy, 0), p1 + v(0, h + wy, 0), 0.02, mt(Color(0.3, 0.3, 0.3), 0.0), false)
	part(L, "cyl", b + v(0, h * 0.5, 0), v(0.1, h, 0), post_m)


# =================================================================== voertuigen

## Jeep (open terreinwagen), verlaten: lekke banden, overwoekerd.
func jeep(p: Vector3, yaw: float, c: Color = Color(0.82, 0.8, 0.7), roll: float = 0.0) -> Node3D:
	var g := sub(L, p, v(0, yaw, roll))
	var body := pt(c, 0.35)
	var dark := mt(Color(0.18, 0.18, 0.18), 0.2)
	bx(g, v(0, 0.75, 0), v(1.7, 0.55, 3.6), body)
	bx(g, v(0, 1.05, 1.15), v(1.6, 0.18, 1.2), body)  # motorkap
	bx(g, v(0, 0.75, 1.82), v(1.5, 0.45, 0.06), dark, Vector3.ZERO, false)  # grille
	for k in 7:
		bx(g, v(-0.6 + k * 0.2, 0.75, 1.86), v(0.04, 0.4, 0.03), stl(), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		part(g, "cyl", v(sx * 0.62, 0.95, 1.84), v(0.22, 0.06, 0), stl(), v(90, 0, 0), false)
		part(g, "cyl", v(sx * 0.62, 0.95, 1.875), v(0.16, 0.01, 0), glass(Color(0.9, 0.9, 0.8), 0.5), v(90, 0, 0), false)
		# spatborden
		bx(g, v(sx * 0.82, 1.0, 1.15), v(0.32, 0.06, 1.0), body, Vector3.ZERO, false)
		bx(g, v(sx * 0.82, 1.0, -1.15), v(0.32, 0.06, 1.0), body, Vector3.ZERO, false)
	bx(g, v(0, 0.48, 1.92), v(1.9, 0.14, 0.14), stl(Color(0.4, 0.4, 0.4)), Vector3.ZERO, false)  # bumper
	bx(g, v(0, 0.48, -1.86), v(1.8, 0.14, 0.14), stl(Color(0.4, 0.4, 0.4)), Vector3.ZERO, false)
	# Ruitframe (geen glas), stoelen, stuur, rolbeugel
	plank(g, v(-0.75, 1.1, 0.5), v(-0.75, 1.75, 0.35), 0.06, 0.06, body, false)
	plank(g, v(0.75, 1.1, 0.5), v(0.75, 1.75, 0.35), 0.06, 0.06, body, false)
	plank(g, v(-0.75, 1.75, 0.35), v(0.75, 1.75, 0.35), 0.06, 0.06, body, false)
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * 0.4, 1.1, -0.2), v(0.55, 0.14, 0.55), fb(Color(0.3, 0.22, 0.15)), Vector3.ZERO, false)
		bx(g, v(sx * 0.4, 1.45, -0.45), v(0.55, 0.6, 0.12), fb(Color(0.3, 0.22, 0.15)), v(-10, 0, 0), false)
	part(g, "torus", v(-0.4, 1.4, 0.25), v(0.4, 0, 0.04), dark, v(60, 0, 0), false)
	rod(g, v(-0.4, 1.1, 0.45), v(-0.4, 1.35, 0.28), 0.04, dark, false)
	for sx: float in [-1.0, 1.0]:
		rod(g, v(sx * 0.78, 1.0, -0.8), v(sx * 0.78, 2.1, -0.8), 0.07, dark, false)
	rod(g, v(-0.78, 2.1, -0.8), v(0.78, 2.1, -0.8), 0.07, dark, false)
	# Wielen (lekke banden: iets ingezakt) en reservewiel
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			part(g, "cyl", v(sx * 0.8, 0.36, sz * 1.15), v(0.78, 0.3, 0), rb(), v(0, 0, 90))
			part(g, "cyl", v(sx * 0.95, 0.36, sz * 1.15), v(0.4, 0.04, 0), mt(Color(0.6, 0.6, 0.58)), v(0, 0, 90), false)
	part(g, "cyl", v(0, 1.0, -1.95), v(0.78, 0.3, 0), rb(), v(90, 0, 0), false)
	# Overwoekering
	for k in 3:
		part(g, "sphere", v(rng.randf_range(-0.8, 0.8), 1.25, rng.randf_range(-1.6, 1.6)), v(0.6, 0.35, 0), lf(pick(_greens())), Vector3.ZERO, false)
	return g


## Vrachtwagen met laadbak (of container). Kapot, verroest.
func truck(p: Vector3, yaw: float, c: Color, container: bool = false) -> void:
	var g := sub(L, p, v(0, yaw, rng.randf_range(-2, 2)))
	var body := pt(c, 0.3)
	# Cabine
	bx(g, v(0, 1.6, 3.0), v(2.3, 2.0, 1.9), body)
	bx(g, v(0, 1.0, 4.1), v(2.3, 0.9, 0.5), body)
	bx(g, v(0, 2.15, 3.96), v(2.0, 0.8, 0.04), glass(Color(0.3, 0.35, 0.35), 0.4), v(-8, 0, 0), false)
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * 1.16, 2.1, 3.1), v(0.04, 0.7, 1.0), glass(Color(0.3, 0.35, 0.35), 0.4), Vector3.ZERO, false)
		part(g, "cyl", v(sx * 0.85, 1.0, 4.36), v(0.26, 0.05, 0), stl(), v(90, 0, 0), false)
		bx(g, v(sx * 1.3, 2.4, 3.8), v(0.08, 0.35, 0.22), stl(Color(0.3, 0.3, 0.3)), Vector3.ZERO, false)  # spiegel
	bx(g, v(0, 0.9, 4.38), v(1.6, 0.4, 0.04), mt(Color(0.15, 0.15, 0.15)), Vector3.ZERO, false)
	# Chassis + laadbak
	bx(g, v(0, 0.75, -1.0), v(1.9, 0.3, 7.5), mt(Color(0.15, 0.15, 0.15)))
	if container:
		bx(g, v(0, 2.3, -1.2), v(2.4, 2.6, 6.8), ru(c.darkened(0.2)))
		for k in 14:
			bx(g, v(0, 2.3, -4.5 + k * 0.5), v(2.46, 2.5, 0.06), ru(c.darkened(0.3)), Vector3.ZERO, false)
	else:
		bx(g, v(0, 1.05, -1.2), v(2.3, 0.15, 6.6), wd(Color(0.45, 0.35, 0.22)))
		for sx: float in [-1.0, 1.0]:
			bx(g, v(sx * 1.12, 1.45, -1.2), v(0.08, 0.7, 6.6), mt(c.darkened(0.15)), Vector3.ZERO, false)
	for z: float in [3.0, -2.5, -3.7]:
		for sx: float in [-1.0, 1.0]:
			part(g, "cyl", v(sx * 1.0, 0.55, z), v(1.1, 0.4, 0), rb(), v(0, 0, 90))
			part(g, "cyl", v(sx * 1.2, 0.55, z), v(0.55, 0.05, 0), mt(Color(0.55, 0.55, 0.52)), v(0, 0, 90), false)


## Vorkheftruck.
func forklift(p: Vector3, yaw: float) -> void:
	var g := sub(L, p, v(0, yaw, 0))
	var y := pt(Color(0.95, 0.68, 0.08), 0.25)
	bx(g, v(0, 0.75, 0), v(1.2, 0.9, 2.0), y)
	bx(g, v(0, 0.9, -0.85), v(1.15, 0.8, 0.5), mt(Color(0.2, 0.2, 0.2)))  # contragewicht
	for sx: float in [-1.0, 1.0]:
		rod(g, v(sx * 0.5, 1.2, -0.5), v(sx * 0.5, 2.6, -0.3), 0.08, mt(Color(0.15, 0.15, 0.15)), false)
		rod(g, v(sx * 0.5, 1.2, 0.7), v(sx * 0.5, 2.6, 0.6), 0.08, mt(Color(0.15, 0.15, 0.15)), false)
		bx(g, v(sx * 0.35, 3.2, 1.05), v(0.12, 3.3, 0.12), mt(Color(0.2, 0.2, 0.2)))  # mast
		bx(g, v(sx * 0.35, 0.25, 1.75), v(0.14, 0.08, 1.3), stl(Color(0.4, 0.4, 0.4)), Vector3.ZERO, false)  # vorken
	bx(g, v(0, 2.6, 0.1), v(1.2, 0.06, 1.4), mt(Color(0.15, 0.15, 0.15)), Vector3.ZERO, false)
	bx(g, v(0, 1.35, -0.2), v(0.6, 0.15, 0.5), fb(Color(0.15, 0.15, 0.15)), Vector3.ZERO, false)
	for sz: float in [-0.6, 0.6]:
		for sx: float in [-1.0, 1.0]:
			part(g, "cyl", v(sx * 0.6, 0.32, sz), v(0.64, 0.28, 0), rb(), v(0, 0, 90))


## Helikopter (neergestort of op de grond).
func helicopter(p: Vector3, yaw: float, crashed: bool, c: Color = Color(0.92, 0.92, 0.9)) -> void:
	var g := sub(L, p, v(0, yaw, 12.0 if crashed else 0.0))
	var body := pt(c, 0.3)
	part(g, "sphere", v(0, 1.6, 0.6), v(2.4, 2.2, 0), body, v(90, 0, 0))
	bx(g, v(0, 1.4, -0.6), v(2.2, 1.8, 2.4), body)
	part(g, "sphere", v(0, 1.75, 1.55), v(2.0, 1.6, 0), glass(Color(0.35, 0.45, 0.5), 0.45), v(90, 0, 0), false)
	part(g, "cone", v(0, 1.9, -3.8), v(0.8, 5.0, 0), body, v(-90, 0, 0))
	bx(g, v(0, 2.7, -6.0), v(0.12, 1.3, 0.9), body, v(-10, 0, 0), false)
	part(g, "cyl", v(0.12, 2.9, -6.1), v(1.3, 0.04, 0), mt(Color(0.2, 0.2, 0.2)), v(0, 0, 90), false)
	# rode kruis
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * 1.11, 1.5, -0.6), v(0.02, 0.8, 0.25), pt(Color(0.85, 0.1, 0.1), 0.1), Vector3.ZERO, false)
		bx(g, v(sx * 1.11, 1.5, -0.6), v(0.02, 0.25, 0.8), pt(Color(0.85, 0.1, 0.1), 0.1), Vector3.ZERO, false)
		rod(g, v(sx * 0.9, 0.05, 1.2), v(sx * 0.9, 0.05, -2.0), 0.1, mt(Color(0.3, 0.3, 0.3)), false)
		rod(g, v(sx * 0.9, 0.05, 0.6), v(sx * 0.8, 0.6, 0.6), 0.07, mt(Color(0.3, 0.3, 0.3)), false)
		rod(g, v(sx * 0.9, 0.05, -1.4), v(sx * 0.8, 0.6, -1.4), 0.07, mt(Color(0.3, 0.3, 0.3)), false)
	part(g, "cyl", v(0, 2.6, -0.5), v(0.6, 0.5, 0), mt(Color(0.3, 0.3, 0.32)))
	part(g, "cyl", v(0, 2.95, -0.5), v(0.2, 0.3, 0), mt(Color(0.2, 0.2, 0.2)), Vector3.ZERO, false)
	for k in 4:
		var a := k * 90.0 + 20.0
		var bend := rng.randf_range(-25, -5) if crashed and k % 2 == 0 else 0.0
		var blade := sub(g, v(0, 3.1, -0.5), v(0, a, 0))
		bx(blade, v(2.6, 0, 0), v(5.2, 0.04, 0.32), mt(Color(0.15, 0.15, 0.15)), v(0, 0, bend), false)


# =================================================================== meubels en binnen-props

func table(g: Node3D, p: Vector3, yaw: float, w: float = 1.4, d: float = 0.8, c: Color = Color(0.5, 0.36, 0.22), tipped: bool = false) -> void:
	var t := sub(g, p, v(0, yaw, 80.0 if tipped else 0.0))
	bx(t, v(0, 0.75, 0), v(w, 0.06, d), wd(c))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			bx(t, v(sx * (w * 0.5 - 0.06), 0.37, sz * (d * 0.5 - 0.06)), v(0.06, 0.74, 0.06), wd(c.darkened(0.2)), Vector3.ZERO, false)


func chair(g: Node3D, p: Vector3, yaw: float, c: Color = Color(0.45, 0.32, 0.2), tipped: bool = false) -> void:
	var t := sub(g, p, v(90.0 if tipped else 0.0, yaw, 0))
	bx(t, v(0, 0.45, 0), v(0.45, 0.05, 0.45), wd(c), Vector3.ZERO, false)
	bx(t, v(0, 0.75, -0.21), v(0.45, 0.55, 0.04), wd(c), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			bx(t, v(sx * 0.19, 0.22, sz * 0.19), v(0.04, 0.45, 0.04), wd(c.darkened(0.2)), Vector3.ZERO, false)


## Bureau met (oude) computer, papieren en mok. screen = kleur van het scherm (zwart = uit).
func desk(g: Node3D, p: Vector3, yaw: float, screen: Color = Color(0.2, 1.0, 0.4), txt: String = "") -> void:
	var t := sub(g, p, v(0, yaw, 0))
	bx(t, v(0, 0.75, 0), v(1.6, 0.05, 0.8), wd(Color(0.42, 0.36, 0.3)))
	bx(t, v(0.55, 0.38, 0), v(0.45, 0.72, 0.75), wd(Color(0.38, 0.32, 0.26)), Vector3.ZERO, false)
	for k in 3:
		bx(t, v(0.55, 0.15 + k * 0.24, 0.38), v(0.38, 0.18, 0.02), wd(Color(0.45, 0.38, 0.3)), Vector3.ZERO, false)
	for sz: float in [-1.0, 1.0]:
		bx(t, v(-0.75, 0.37, sz * 0.34), v(0.05, 0.74, 0.05), mt(Color(0.3, 0.3, 0.3)), Vector3.ZERO, false)
	# CRT-monitor
	bx(t, v(-0.15, 1.05, -0.1), v(0.55, 0.45, 0.45), pl(Color(0.78, 0.76, 0.68)), Vector3.ZERO, false)
	bx(t, v(-0.15, 1.02, -0.38), v(0.4, 0.35, 0.2), pl(Color(0.72, 0.7, 0.62)), Vector3.ZERO, false)
	var scr: Material = glo(screen, 1.6) if screen.v > 0.05 else pl(Color(0.05, 0.06, 0.06))
	bx(t, v(-0.15, 1.06, 0.13), v(0.42, 0.32, 0.01), scr, Vector3.ZERO, false)
	if txt != "" and screen.v > 0.05:
		lab(t, v(-0.15, 1.06, 0.14), txt, screen.lightened(0.5), 0.0011, Vector3.ZERO, 32)
	bx(t, v(-0.15, 0.79, 0.25), v(0.5, 0.03, 0.17), pl(Color(0.75, 0.73, 0.66)), v(0, rng.randf_range(-8, 8), 0), false)
	# Papieren en mok
	for k in 4:
		bx(t, v(rng.randf_range(-0.7, 0.6), 0.785 + k * 0.004, rng.randf_range(-0.3, 0.3)), v(0.21, 0.004, 0.29),
			pt(Color(0.92, 0.9, 0.82), 0.0), v(0, rng.randf_range(0, 180), 0), false)
	part(t, "cyl", v(0.45, 0.83, 0.15), v(0.09, 0.11, 0), pl(pick([Color(0.8, 0.2, 0.15), Color(0.2, 0.4, 0.8), Color(0.9, 0.9, 0.88)])), Vector3.ZERO, false)
	chair(g, p + Basis.from_euler(v(0, deg_to_rad(yaw), 0)) * v(-0.15, 0, 0.75), yaw + 180.0 + rng.randf_range(-30, 30), Color(0.25, 0.25, 0.28), rng.randf() < 0.3)


## Bed (ziekenhuisbed of gewoon). hospital = metalen frame met reling, infuuspaal.
func bed(g: Node3D, p: Vector3, yaw: float, hospital: bool, blanket: Color = Color(0.55, 0.65, 0.75)) -> void:
	var t := sub(g, p, v(0, yaw, 0))
	var fr: Material = mt(Color(0.75, 0.77, 0.78)) if hospital else wd(Color(0.42, 0.3, 0.2))
	bx(t, v(0, 0.5, 0), v(0.95, 0.08, 2.0), fr)
	bx(t, v(0, 0.62, 0), v(0.9, 0.16, 1.95), fb(Color(0.85, 0.85, 0.8), 0.2), Vector3.ZERO, false)
	bx(t, v(0, 0.72, -0.75), v(0.6, 0.12, 0.35), fb(Color(0.95, 0.95, 0.92), 0.1), Vector3.ZERO, false)
	bx(t, v(0, 0.72, 0.25), v(0.92, 0.06, 1.3), fb(blanket, 0.2), v(0, rng.randf_range(-6, 6), 0), false)
	bx(t, v(0, 0.85, -1.0), v(0.95, 0.75, 0.05), fr, Vector3.ZERO, false)
	bx(t, v(0, 0.75, 1.0), v(0.95, 0.5, 0.05), fr, Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			bx(t, v(sx * 0.44, 0.25, sz * 0.95), v(0.05, 0.5, 0.05), fr, Vector3.ZERO, false)
			if hospital:
				part(t, "cyl", v(sx * 0.44, 0.06, sz * 0.95), v(0.12, 0.05, 0), rb(), v(0, 0, 90), false)
		if hospital:
			bx(t, v(sx * 0.5, 0.85, 0), v(0.03, 0.03, 1.2), fr, Vector3.ZERO, false)
	if hospital:
		part(t, "cyl", v(0.75, 1.0, -0.8), v(0.04, 2.0, 0), stl(), Vector3.ZERO, false)
		part(t, "cyl", v(0.75, 0.02, -0.8), v(0.4, 0.03, 0), stl(), Vector3.ZERO, false)
		bx(t, v(0.75, 1.85, -0.8), v(0.15, 0.25, 0.06), glass(Color(0.7, 0.9, 0.7), 0.5), Vector3.ZERO, false)


## Stellingkast met potten, dozen en mappen. lab = glazen potten met gloeiende inhoud.
func shelf(g: Node3D, p: Vector3, yaw: float, lab_jars: bool = false, w: float = 1.8, h: float = 2.0) -> void:
	var t := sub(g, p, v(0, yaw, 0))
	var m := mt(Color(0.5, 0.52, 0.5))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			bx(t, v(sx * w * 0.5, h * 0.5, sz * 0.22), v(0.05, h, 0.05), m, Vector3.ZERO, false)
	for k in 4:
		var y := 0.15 + k * (h - 0.2) / 3.0
		bx(t, v(0, y, 0), v(w, 0.03, 0.5), m, Vector3.ZERO, false)
		if k == 3:
			continue
		var x := -w * 0.45
		while x < w * 0.42:
			var r := rng.randf()
			if lab_jars and r < 0.6:
				var c: Color = pick([Color(0.3, 1.0, 0.4), Color(0.3, 0.8, 1.0), Color(1.0, 0.5, 0.9), Color(0.9, 1.0, 0.3)])
				var jh := rng.randf_range(0.18, 0.35)
				part(t, "cyl", v(x + 0.07, y + jh * 0.5 + 0.02, 0), v(0.13, jh, 0), glass(Color(0.8, 0.9, 0.9), 0.3), Vector3.ZERO, false)
				part(t, "cyl", v(x + 0.07, y + jh * 0.35 + 0.02, 0), v(0.1, jh * 0.6, 0), glo(c, 1.2), Vector3.ZERO, false)
				x += 0.18
			elif r < 0.75:
				var bw := rng.randf_range(0.25, 0.45)
				bx(t, v(x + bw * 0.5, y + 0.15, 0), v(bw, 0.28, 0.38), pt(Color(0.65, 0.55, 0.4), 0.1), v(0, rng.randf_range(-8, 8), 0), false)
				x += bw + 0.03
			else:
				for q in rng.randi_range(3, 7):
					bx(t, v(x + 0.03, y + 0.17, 0), v(0.05, 0.3, 0.25), pl(pick([Color(0.7, 0.15, 0.1), Color(0.15, 0.3, 0.6), Color(0.2, 0.5, 0.25), Color(0.85, 0.75, 0.3)])),
						v(0, 0, rng.randf_range(-6, 6)), false)
					x += 0.06
				x += 0.05


## Specimen-tank: glazen buis met gloeiende vloeistof en een plant erin.
func specimen_tank(g: Node3D, p: Vector3, c: Color, h: float = 2.4, broken: bool = false) -> void:
	var t := sub(g, p, Vector3.ZERO)
	part(t, "cyl", v(0, 0.25, 0), v(1.3, 0.5, 0), mt(Color(0.35, 0.38, 0.4)))
	part(t, "cyl", v(0, h + 0.65, 0), v(1.3, 0.3, 0), mt(Color(0.35, 0.38, 0.4)), Vector3.ZERO, false)
	if not broken:
		part(t, "cyl", v(0, 0.5 + h * 0.5, 0), v(1.1, h, 0), glass(c.lightened(0.4), 0.18), Vector3.ZERO, false)
		part(t, "cyl", v(0, 0.5 + h * 0.4, 0), v(1.0, h * 0.8, 0), glass(c, 0.35), Vector3.ZERO, false)
	else:
		for k in 5:
			var a := k * 72.0
			bx(t, v(cos(deg_to_rad(a)) * 0.5, 0.5 + rng.randf_range(0.2, 0.5), sin(deg_to_rad(a)) * 0.5), v(0.3, rng.randf_range(0.3, 0.8), 0.02),
				glass(c.lightened(0.4), 0.25), v(0, -a + 90, rng.randf_range(-20, 20)), false)
		part(L, "cyl", wp(t, v(0.6, 0.02, 0.8)), v(2.4, 0.02, 0), glo(c, 1.2), Vector3.ZERO, false)
	# plant / organisme
	var y := 0.6
	var x := 0.0
	for k in 6:
		var nx := x + rng.randf_range(-0.12, 0.12)
		rod(t, v(x, y, 0), v(nx, y + h * 0.12, 0.05), 0.08, lf(Color(0.3, 0.6, 0.25)), false)
		part(t, "sphere", v(nx, y + h * 0.12, 0), v(0.25, 0.18, 0), glo(c.lightened(0.2), 1.0) if k % 2 == 0 else lf(Color(0.35, 0.7, 0.3)), Vector3.ZERO, false)
		x = nx
		y += h * 0.12
	for sx: float in [-1.0, 1.0]:
		rod(t, v(sx * 0.4, h + 0.8, 0), v(sx * 0.4, h + 2.2, 0), 0.1, mt(Color(0.4, 0.4, 0.42)), false)
	light(wp(t, v(0, 1.4, 0)), c, 1.2, 3.5)


## Grote opslagtank met koepeldak, banden, ladder, kijkglas.
func vat(p: Vector3, r: float, h: float, c: Color, liquid: Color, label_txt: String = "") -> void:
	var g := sub(L, p, Vector3.ZERO)
	var m := mt(c)
	part(g, "cyl", v(0, h * 0.5, 0), v(r * 2, h, 0), m)
	part(g, "hemi", v(0, h, 0), v(r * 2, r * 0.8, 0), m)
	for k in int(h / 2.5):
		part(g, "torus", v(0, 1.2 + k * 2.5, 0), v(r * 2 + 0.12, 0, 0.08), mt(c.darkened(0.25)), Vector3.ZERO, false)
	# Kijkglas (gloeit)
	bx(g, v(0, h * 0.45, r + 0.02), v(0.3, h * 0.7, 0.06), glo(liquid, 1.5), Vector3.ZERO, false)
	bx(g, v(0, h * 0.45, r + 0.04), v(0.45, h * 0.72, 0.03), glass(Color(0.7, 0.8, 0.8), 0.2), Vector3.ZERO, false)
	# Ladder aan de zijkant
	var lx := r + 0.25
	for sz: float in [-0.25, 0.25]:
		rod(g, v(lx, 0, sz), v(lx, h + 0.5, sz), 0.06, ru(), false)
	for k in int(h / 0.4):
		rod(g, v(lx, 0.3 + k * 0.4, -0.25), v(lx, 0.3 + k * 0.4, 0.25), 0.04, ru(), false)
	# Reling bovenop
	part(g, "torus", v(0, h + 1.0, 0), v(r * 1.6, 0, 0.05), mt(Color(0.85, 0.7, 0.1)), Vector3.ZERO, false)
	for k in 8:
		var a := TAU * k / 8.0
		rod(g, v(cos(a) * r * 0.8, h + 0.2, sin(a) * r * 0.8), v(cos(a) * r * 0.8, h + 1.0, sin(a) * r * 0.8), 0.05, mt(Color(0.85, 0.7, 0.1)), false)
	if label_txt != "":
		for a: float in [0.0, 180.0]:
			lab(g, v(sin(deg_to_rad(a)) * (r + 0.05), h * 0.75, cos(deg_to_rad(a)) * (r + 0.05)), label_txt, Color(0.08, 0.08, 0.08), r * 0.006, v(0, a, 0), 64)


## Pijp tussen twee punten met flenzen aan de uiteinden.
func pipe(a: Vector3, b: Vector3, d: float, m: Material, flanges: bool = true) -> void:
	rod(L, a, b, d, m, true)
	if flanges:
		var dir := (b - a).normalized()
		for q: Vector3 in [a + dir * 0.1, b - dir * 0.1]:
			rod(L, q - dir * 0.06, q + dir * 0.06, d * 1.35, m, false)


## Lopende band met rollen en poten.
func conveyor(a: Vector3, b: Vector3, h: float = 1.0, w: float = 1.0) -> void:
	var dir := b - a
	var ln := Vector2(dir.x, dir.z).length()
	var yaw := rad_to_deg(atan2(dir.x, dir.z))
	var g := sub(L, (a + b) * 0.5, v(0, yaw, 0))
	bx(g, v(0, h, 0), v(w, 0.08, ln), rb())
	for sx: float in [-1.0, 1.0]:
		bx(g, v(sx * (w * 0.5 + 0.06), h, 0), v(0.08, 0.25, ln), mt(Color(0.85, 0.65, 0.1)), Vector3.ZERO, false)
	var n := int(ln / 1.8)
	for k in n + 1:
		var z := -ln * 0.5 + k * ln / maxf(n, 1)
		for sx: float in [-1.0, 1.0]:
			bx(g, v(sx * w * 0.45, h * 0.5, z), v(0.08, h, 0.08), mt(Color(0.3, 0.3, 0.32)), Vector3.ZERO, false)
		part(g, "cyl", v(0, h - 0.08, z), v(0.12, w, 0), stl(), v(0, 0, 90), false)
	# Dozen op de band
	for k in int(ln / 3.0):
		bx(g, v(rng.randf_range(-0.15, 0.15), h + 0.25, -ln * 0.4 + k * 3.0), v(0.5, 0.4, 0.5), pt(Color(0.65, 0.52, 0.35), 0.2), v(0, rng.randf_range(-15, 15), 0), false)


## Generator (diesel), met uitlaat.
func generator(p: Vector3, yaw: float) -> void:
	var g := sub(L, p, v(0, yaw, 0))
	bx(g, v(0, 0.15, 0), v(1.4, 0.3, 2.4), mt(Color(0.2, 0.2, 0.2)))
	bx(g, v(0, 0.85, 0), v(1.2, 1.1, 2.2), pt(Color(0.85, 0.55, 0.1), 0.25))
	for k in 6:
		bx(g, v(0.61, 0.9, -0.8 + k * 0.3), v(0.02, 0.7, 0.08), mt(Color(0.2, 0.2, 0.2)), Vector3.ZERO, false)
	rod(g, v(-0.3, 1.4, -0.8), v(-0.3, 2.4, -0.8), 0.15, ru(), false)
	bx(g, v(0, 1.2, 1.12), v(0.6, 0.4, 0.04), pt(Color(0.2, 0.2, 0.22), 0.0), Vector3.ZERO, false)


## Zonnepaneel op een frame.
func solar_panel(p: Vector3, yaw: float, tilt: float = 30.0) -> void:
	var g := sub(L, p, v(0, yaw, 0))
	for sx: float in [-1.0, 1.0]:
		rod(g, v(sx * 0.8, 0, 0.4), v(sx * 0.8, 0.9, 0.4), 0.06, mt(Color(0.5, 0.5, 0.5)), false)
		rod(g, v(sx * 0.8, 0, -0.4), v(sx * 0.8, 1.6, -0.4), 0.06, mt(Color(0.5, 0.5, 0.5)), false)
	var pnl := sub(g, v(0, 1.25, 0), v(-tilt, 0, 0))
	bx(pnl, v(0, 0, 0), v(2.0, 0.05, 1.2), stl(Color(0.1, 0.15, 0.3)))
	for k in 4:
		bx(pnl, v(-0.75 + k * 0.5, 0.03, 0), v(0.02, 0.01, 1.18), stl(Color(0.6, 0.6, 0.65)), Vector3.ZERO, false)


## Schommel (kapot: één schommel hangt aan één touw).
func swing_set(p: Vector3, yaw: float) -> void:
	var g := sub(L, p, v(0, yaw, 0))
	var m := mt(Color(0.85, 0.3, 0.2))
	for sx: float in [-1.0, 1.0]:
		rod(g, v(sx * 2.0, 0, -0.9), v(sx * 2.0, 2.5, 0), 0.1, m)
		rod(g, v(sx * 2.0, 0, 0.9), v(sx * 2.0, 2.5, 0), 0.1, m)
	rod(g, v(-2.0, 2.5, 0), v(2.0, 2.5, 0), 0.12, m)
	for k in 2:
		var x := -0.9 + k * 1.8
		if k == 1:
			rod(g, v(x - 0.25, 2.5, 0), v(x - 0.15, 0.45, 0.1), 0.02, mt(Color(0.3, 0.3, 0.3)), false)
			bx(g, v(x, 0.35, 0.1), v(0.6, 0.04, 0.22), rb(), v(0, 0, 70), false)
		else:
			for sx: float in [-0.25, 0.25]:
				rod(g, v(x + sx, 2.5, 0), v(x + sx, 0.55, 0), 0.02, mt(Color(0.3, 0.3, 0.3)), false)
			bx(g, v(x, 0.53, 0), v(0.6, 0.04, 0.22), rb(), Vector3.ZERO, false)


## Waslijn tussen twee palen met wapperende was (vaal).
func laundry_line(a: Vector3, b: Vector3) -> void:
	for q: Vector3 in [a, b]:
		part(L, "cyl", q + v(0, 1.1, 0), v(0.08, 2.2, 0), wd(Color(0.45, 0.35, 0.25)))
	rod(L, a + v(0, 2.1, 0), b + v(0, 2.1, 0), 0.02, fb(Color(0.8, 0.8, 0.75), 0.0), false)
	var n := int(a.distance_to(b) / 0.8)
	for k in n:
		if rng.randf() < 0.3:
			continue
		var p := a.lerp(b, (k + 0.5) / n) + v(0, 1.75, 0)
		var c: Color = pick([Color(0.75, 0.55, 0.55), Color(0.55, 0.65, 0.75), Color(0.85, 0.82, 0.7), Color(0.6, 0.7, 0.55)])
		var yaw := rad_to_deg(atan2(b.x - a.x, b.z - a.z)) + 90.0
		bx(L, p, v(0.55, rng.randf_range(0.5, 0.8), 0.02), fb(c.darkened(0.15), 0.2), v(rng.randf_range(-12, 12), yaw, rng.randf_range(-8, 8)), false)


## Picknicktafel met banken.
func picnic_table(p: Vector3, yaw: float) -> void:
	var g := sub(L, p, v(0, yaw, 0))
	var m := wd(Color(0.5, 0.4, 0.28))
	for k in 4:
		bx(g, v(0, 0.75, -0.3 + k * 0.2), v(2.0, 0.05, 0.18), m)
	for sz: float in [-1.0, 1.0]:
		for k in 2:
			bx(g, v(0, 0.45, sz * (0.65 + k * 0.15)), v(2.0, 0.05, 0.14), m, Vector3.ZERO, false)
		for sx: float in [-1.0, 1.0]:
			rod(g, v(sx * 0.75, 0, sz * 0.75), v(sx * 0.75, 0.75, 0), 0.08, m, false)


## Waterreservoir op poten (vlieg tussen de poten door).
func water_tower(p: Vector3, h: float, gap_name: String) -> void:
	var g := sub(L, p, Vector3.ZERO)
	var m := ru(Color(0.5, 0.35, 0.22))
	var r := 3.0
	for k in 4:
		var a := TAU * k / 4.0 + PI * 0.25
		rod(g, v(cos(a) * r * 1.2, 0, sin(a) * r * 1.2), v(cos(a) * r * 0.8, h, sin(a) * r * 0.8), 0.3, m)
	for y: float in [h * 0.33, h * 0.66]:
		for k in 4:
			var a0 := TAU * k / 4.0 + PI * 0.25
			var a1 := TAU * (k + 1) / 4.0 + PI * 0.25
			var rr := lerpf(r * 1.2, r * 0.8, y / h)
			rod(g, v(cos(a0) * rr, y, sin(a0) * rr), v(cos(a1) * rr, y, sin(a1) * rr), 0.15, m, false)
	part(g, "cyl", v(0, h + 2.0, 0), v(r * 2.2, 4.0, 0), wd(Color(0.45, 0.35, 0.25)))
	for k in 3:
		part(g, "torus", v(0, h + 0.7 + k * 1.3, 0), v(r * 2.2 + 0.1, 0, 0.06), m, Vector3.ZERO, false)
	part(g, "cone", v(0, h + 4.6, 0), v(r * 2.4, 1.3, 0), m)
	lab(g, v(0, h + 2.5, r * 1.1 + 0.02), "M-2", Color(0.95, 0.93, 0.85), 0.02, Vector3.ZERO, 64)
	gapr(gap_name, 400, p + v(0, h * 0.45, 0), v(r * 1.4, h * 0.7, r * 1.4), Vector3.ZERO, true)


# =================================================================== gebouwen

## Bungalow op palen, met veranda, puntdak, ramen, deur op een kier, inrichting en overwoekering.
## Deur (voor) en achterraam liggen op één lijn: erdoorheen vliegen = gap.
func bungalow(p: Vector3, yaw: float, wall: Color, roof: Color, trim: Color, num: String, state: String = "") -> Node3D:
	var g := sub(L, p, v(0, yaw, 0))
	var W2 := 8.0
	var D := 6.0
	var FH := 0.7
	var WH := 3.0
	var T := 0.18
	var wm := wd(wall, 0.45)
	var tm := pt(trim, 0.2)
	# Palen en vloer
	for sx: float in [-1.0, 0.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			# Palen lopen ver de grond in: ook op een helling staat het huisje nergens los
			bx(g, v(sx * (W2 * 0.5 - 0.3), FH * 0.5 - 1.3, sz * (D * 0.5 - 0.3)), v(0.45, FH + 2.6, 0.45), cn())
	bx(g, v(0, FH - 0.08, 0), v(W2 + 0.1, 0.16, D + 0.1), wd(Color(0.45, 0.35, 0.25)))
	bx(g, v(0, FH + 0.01, 0), v(W2 - 0.3, 0.02, D - 0.3), wd(Color(0.55, 0.42, 0.28), 0.1), Vector3.ZERO, false)
	# Muren met openingen
	var door := [-1.6, -0.5, 0.0, 2.2]
	var win_f := [1.0, 2.8, 0.9, 2.1]
	wall_x(g, v(0, FH, D * 0.5), W2, WH, T, wm, [door, win_f])
	wall_x(g, v(0, FH, -D * 0.5), W2, WH, T, wm, [[-1.85, -0.25, 0.8, 2.2], [1.2, 2.6, 0.9, 2.1]])
	wall_x(g, v(W2 * 0.5, FH, 0), D, WH, T, wm, [[-0.7, 0.7, 0.9, 2.1]], 90.0)
	wall_x(g, v(-W2 * 0.5, FH, 0), D, WH, T, wm, [[-0.7, 0.7, 0.9, 2.1]], 90.0)
	# Kozijnen
	window_frame(g, v(1.9, FH + 1.5, D * 0.5), 1.8, 1.2, tm, 0.4)
	window_frame(g, v(-1.05, FH + 1.5, -D * 0.5), 1.6, 1.4, tm, 0.0, true)
	window_frame(g, v(1.9, FH + 1.5, -D * 0.5), 1.4, 1.2, tm, 0.5)
	window_frame(g, v(W2 * 0.5, FH + 1.5, 0), 1.4, 1.2, tm, 0.3, false, 90.0)
	window_frame(g, v(-W2 * 0.5, FH + 1.5, 0), 1.4, 1.2, tm, 0.6, false, 90.0)
	# Luiken (één hangt scheef)
	for sx: float in [-1.0, 1.0]:
		var sk := 25.0 if sx > 0 and rng.randf() < 0.6 else 0.0
		var lp := v(1.9 + sx * 1.35, FH + 1.5 - sk * 0.01, D * 0.5 + 0.12)
		bx(g, lp, v(0.6, 1.3, 0.05), pt(trim.darkened(0.35), 0.3), v(0, 0, sk), false)
		for k in 5:
			bx(g, lp + v(0, -0.5 + k * 0.25, 0.03), v(0.55, 0.04, 0.02), pt(trim.darkened(0.45), 0.2), v(0, 0, sk), false)
	# Deurkozijn + deur op een kier
	for sx: float in [-1.0, 1.0]:
		bx(g, v(-1.05 + sx * 0.6, FH + 1.1, D * 0.5), v(0.1, 2.25, 0.24), tm, Vector3.ZERO, false)
	bx(g, v(-1.05, FH + 2.25, D * 0.5), v(1.3, 0.1, 0.24), tm, Vector3.ZERO, false)
	var hinge := sub(g, v(-1.6, FH, D * 0.5 - 0.05), v(0, -75, 0))
	bx(hinge, v(0.5, 1.1, 0), v(1.0, 2.15, 0.06), pt(trim.darkened(0.2), 0.3))
	part(hinge, "sphere", v(0.88, 1.05, 0.06), v(0.07, 0.07, 0), stl(Color(0.75, 0.65, 0.3)), Vector3.ZERO, false)
	# Veranda
	var pz := D * 0.5 + 1.2
	bx(g, v(0, FH - 0.08, pz), v(W2, 0.14, 2.3), wd(Color(0.5, 0.4, 0.28)))
	for k in 10:
		bx(g, v(-W2 * 0.5 + 0.4 + k * 0.8, FH, pz), v(0.02, 0.01, 2.3), wd(Color(0.35, 0.26, 0.16)), Vector3.ZERO, false)
	for k in 3:
		bx(g, v(-1.05, FH - 0.25 - k * 0.22, D * 0.5 + 2.55 + k * 0.32), v(1.4, 0.1, 0.32), wd(Color(0.48, 0.38, 0.26)))
	# Trapboom tot in de grond
	for sx: float in [-1.0, 1.0]:
		bx(g, v(-1.05 + sx * 0.72, FH * 0.5 - 1.2, D * 0.5 + 2.9), v(0.12, FH + 2.2, 0.12), wd(Color(0.4, 0.3, 0.2)))
	for sx: float in [-1.0, -0.35, 0.35, 1.0]:
		part(g, "box", v(sx * (W2 * 0.5 - 0.15), FH + WH * 0.5, pz + 1.05), v(0.14, WH, 0.14), tm)
	# Reling met spijlen (gat bij de trap)
	for seg: Array in [[-W2 * 0.5 + 0.1, -1.85], [-0.25, W2 * 0.5 - 0.1]]:
		var x0: float = seg[0]
		var x1: float = seg[1]
		bx(g, v((x0 + x1) * 0.5, FH + 0.9, pz + 1.05), v(x1 - x0, 0.07, 0.1), tm, Vector3.ZERO, false)
		var x := x0 + 0.2
		while x < x1:
			bx(g, v(x, FH + 0.45, pz + 1.05), v(0.05, 0.85, 0.05), tm, Vector3.ZERO, false)
			x += 0.32
	# Verandadak
	bx(g, v(0, FH + WH + 0.05, pz + 0.1), v(W2 + 0.3, 0.1, 2.6), pt(roof, 0.6), v(-8, 0, 0))
	# Puntdak (met overstek, nok, gevels, dakpannen-rijen)
	var pitch := 26.0
	var rh := (D * 0.5 + 0.6) * tan(deg_to_rad(pitch))
	var slab_w := (D * 0.5 + 0.7) / cos(deg_to_rad(pitch))
	var roof_m := pt(roof, 0.7)
	var collapsed := state == "collapsed"
	for sz: float in [-1.0, 1.0]:
		if state == "tree" and sz > 0:
			continue
		var tilt := sz * pitch
		var c := v(0, FH + WH + rh * 0.5, sz * (D * 0.25 + 0.3))
		if collapsed and sz < 0:
			c = v(0, FH + WH * 0.55, -D * 0.2)
			tilt = -pitch - 22.0
		var slab := sub(g, c, v(tilt, 0, 0))
		bx(slab, v(0, 0, 0), v(W2 + 1.0, 0.14, slab_w), roof_m)
		for k in int(slab_w / 0.45):
			bx(slab, v(0, 0.09, -slab_w * 0.5 + 0.25 + k * 0.45), v(W2 + 1.0, 0.04, 0.06), pt(roof.darkened(0.25), 0.8), Vector3.ZERO, false)
		bx(slab, v(0, -0.1, sz * slab_w * 0.5), v(W2 + 1.05, 0.2, 0.06), tm, Vector3.ZERO, false)
	bx(g, v(0, FH + WH + rh + 0.05, 0), v(W2 + 1.05, 0.16, 0.3), pt(roof.darkened(0.3), 0.5), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		part(g, "prism", v(sx * W2 * 0.5, FH + WH + rh * 0.5 - 0.15, 0), v(T, rh, D), wm, Vector3.ZERO, true)
		part(g, "box", v(sx * (W2 * 0.5 + 0.08), FH + WH + rh * 0.55, 0), v(0.06, 0.35, 0.5), glass(Color(0.2, 0.2, 0.2), 0.6), Vector3.ZERO, false)
	# Dakgoot + regenpijp, schoorsteenpijp, airco
	bx(g, v(0, FH + WH - 0.05, D * 0.5 + 0.75), v(W2 + 0.8, 0.12, 0.14), mt(Color(0.6, 0.6, 0.58)), Vector3.ZERO, false)
	rod(g, v(W2 * 0.5 + 0.3, FH + WH - 0.05, D * 0.5 + 0.75), v(W2 * 0.5 + 0.3, 0.1, D * 0.5 + 0.75), 0.1, mt(Color(0.6, 0.6, 0.58)), false)
	part(g, "cyl", v(2.5, FH + WH + rh * 0.6 + 0.5, -1.0), v(0.25, 1.4, 0), ru(), Vector3.ZERO, false)
	part(g, "cone", v(2.5, FH + WH + rh * 0.6 + 1.3, -1.0), v(0.45, 0.25, 0), ru(), Vector3.ZERO, false)
	var ac := sub(g, v(W2 * 0.5 + 0.45, FH + 0.6, -1.6), v(0, 90, 0))
	bx(ac, v(0, 0, 0), v(1.0, 0.8, 0.6), pt(Color(0.85, 0.85, 0.8), 0.3))
	part(ac, "cyl", v(0, 0, 0.31), v(0.55, 0.02, 0), mt(Color(0.25, 0.25, 0.25)), v(90, 0, 0), false)
	for k in 5:
		bx(ac, v(0, -0.25 + k * 0.12, 0.32), v(0.6, 0.02, 0.02), mt(Color(0.5, 0.5, 0.5)), Vector3.ZERO, false)
	# Huisnummer en lampje
	bx(g, v(0.0, FH + 2.6, D * 0.5 + 0.11), v(0.7, 0.3, 0.03), pt(Color(0.95, 0.95, 0.9), 0.1), Vector3.ZERO, false)
	lab(g, v(0.0, FH + 2.6, D * 0.5 + 0.13), num, Color(0.1, 0.1, 0.1), 0.0045, Vector3.ZERO, 48)
	part(g, "sphere", v(-0.2, FH + 2.45, D * 0.5 + 0.2), v(0.18, 0.18, 0), glass(Color(1.0, 0.9, 0.6), 0.5), Vector3.ZERO, false)
	# Inrichting
	bed(g, v(2.4, FH, -1.4), 90.0, false, pick([Color(0.75, 0.45, 0.4), Color(0.4, 0.55, 0.7), Color(0.6, 0.65, 0.45)]))
	table(g, v(-1.2, FH, -0.6), 0.0, 1.2, 0.8, Color(0.55, 0.4, 0.25), rng.randf() < 0.3)
	chair(g, v(-1.9, FH, -0.6), 90.0, Color(0.5, 0.35, 0.22), rng.randf() < 0.5)
	chair(g, v(-0.5, FH, -0.4), -100.0)
	bx(g, v(-3.3, FH + 0.45, -2.4), v(1.2, 0.9, 0.6), wd(Color(0.6, 0.55, 0.45)), Vector3.ZERO, false)  # aanrecht
	bx(g, v(-3.3, FH + 0.92, -2.4), v(1.25, 0.05, 0.65), pt(Color(0.8, 0.8, 0.75), 0.1), Vector3.ZERO, false)
	bx(g, v(0.5, FH + 0.01, -0.2), v(2.0, 0.015, 1.4), fb(pick([Color(0.6, 0.25, 0.2), Color(0.25, 0.35, 0.55), Color(0.5, 0.45, 0.2)]), 0.1), Vector3.ZERO, false)
	shelf(g, v(3.3, FH, 1.9), -90.0, false, 1.4, 1.8)
	# Overwoekering
	wall_vines(g, v(0, FH, D * 0.5 + 0.12), W2, WH * 0.9, 0.8)
	wall_vines(g, v(W2 * 0.5 + 0.1, FH, 0), D, WH, 0.6, 90.0)
	wall_vines(g, v(0, FH, -D * 0.5 - 0.12), W2, WH * 0.8, 0.6, 180.0)
	if state == "tree":
		var tp := wp(g, v(0, 0, 1.4))
		giant_tree(tp, 22.0, 1.0, 0.8, false)
	gapr("Bungalow Run", 600, wp(g, v(-1.05, FH + 1.5, 0)), v(1.0, 1.2, 0.6), v(0, gyaw(g), 0), true)
	return g


# =================================================================== bomen (los, groot)

## Reuzenboom: taps toelopende, licht kronkelende stam, grote takken (ruimte om tussendoor te
## vliegen), wortels, lianen en bladerdekken. scale ~1 = 40 hoog.
func giant_tree(p: Vector3, height: float, girth: float, leaf: float, roots: bool = true) -> Array:
	var segs := 7
	var r0 := height * 0.06 * girth
	var pos := p + v(0, -1.0, 0)
	var dir := Vector3.UP
	var bark := surf(Color(0.42, 0.33, 0.24), "bark", 0.65)
	var branch_tips: Array = []
	var trunk_pts: Array = [pos]
	for k in segs:
		var t := float(k) / segs
		var r := r0 * (1.0 - t * 0.65)
		var ln := height / segs
		dir = (dir + v(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))).normalized()
		var np := pos + dir * ln
		rod(L, pos, np + dir * r * 0.3, r * 2.0, bark, true)
		part(L, "sphere", np, v(r * 1.9, r * 1.2, 0), bark, Vector3.ZERO, false)
		trunk_pts.append(np)
		# Takken vanaf 35% hoogte
		if t > 0.3:
			var nb := 2 if t < 0.85 else 3
			for b in nb:
				var a := rng.randf() * TAU
				var bd := v(cos(a), rng.randf_range(0.25, 0.7), sin(a)).normalized()
				var bl := height * rng.randf_range(0.22, 0.38) * (1.15 - t * 0.5)
				var br := r * rng.randf_range(0.35, 0.5)
				var bp := np
				var bseg := 3
				for q in bseg:
					var bn := bp + bd * (bl / bseg)
					rod(L, bp, bn, br * 2.0 * (1.0 - q * 0.25), bark, true)
					bd = (bd + v(rng.randf_range(-0.2, 0.2), -0.08, rng.randf_range(-0.2, 0.2))).normalized()
					bp = bn
					# zijtakjes
					if q > 0:
						var sd := (bd + v(rng.randf_range(-0.8, 0.8), 0.4, rng.randf_range(-0.8, 0.8))).normalized()
						rod(L, bp, bp + sd * bl * 0.25, br * 0.8, bark, false)
						branch_tips.append(bp + sd * bl * 0.25)
				branch_tips.append(bp)
				# lianen van de tak
				for vq in 2:
					var hp := np.lerp(bp, rng.randf_range(0.3, 0.9))
					hang_vine(L, hp, rng.randf_range(3.0, minf(hp.y - p.y - 1.0, 14.0)))
		pos = np
	# Bladerdekken bij de takpunten
	for tip: Vector3 in branch_tips:
		var cr := height * 0.09 * leaf * rng.randf_range(0.8, 1.3)
		inst("gleaf%d" % (rng.randi() % 4), blob_mesh(rng.randi() % 4, 1, 0.45), Transform3D(
			Basis.from_euler(v(0, rng.randf() * TAU, 0)).scaled(v(cr * 2.0, cr * 1.1, cr * 2.0)), tip + v(0, cr * 0.3, 0)),
			pick(_canopy_colors()), foliage_mat(0.02, 0.3))
	inst("gleaf0", blob_mesh(0, 1, 0.45), Transform3D(Basis.IDENTITY.scaled(v(height * 0.25, height * 0.13, height * 0.25) * leaf), pos + v(0, height * 0.04, 0)),
		pick(_canopy_colors()), foliage_mat(0.02, 0.3))
	# Wortels (plankwortels) waar je onder door kunt
	if roots:
		for k in 6:
			var a := TAU * k / 6.0 + rng.randf_range(-0.2, 0.2)
			var d := v(cos(a), 0, sin(a))
			var top := p + d * r0 * 0.7 + v(0, r0 * 2.5, 0)
			var mid := p + d * r0 * 2.2 + v(0, r0 * 1.4, 0)
			var foot := p + d * r0 * 3.6 + v(0, -0.5, 0)
			rod(L, top, mid, r0 * 0.55, bark, true)
			rod(L, mid, foot, r0 * 0.4, bark, true)
	return trunk_pts


func _canopy_colors() -> Array:
	return [Color(0.2, 0.45, 0.14), Color(0.27, 0.52, 0.16), Color(0.16, 0.38, 0.12), Color(0.32, 0.55, 0.2),
		Color(0.22, 0.48, 0.24), Color(0.38, 0.5, 0.15)]
