class_name SwarmIcons
extends RefCounted
## Kleine getekende pictogrammen voor de wapens en upgrades (keuzescherm en wapenlijst).
## Alles met lijnen en vlakken, zodat het op elke grootte scherp is.


## Teken pictogram `id` rond middelpunt c met straal r in kleur col.
static func draw(ci: CanvasItem, id: String, c: Vector2, r: float, col: Color) -> void:
	var w := maxf(1.5, r * 0.14)
	match id:
		"blaster":
			# Drie laserschoten schuin omhoog en een mondingsflits
			for k in 3:
				var o := Vector2(-0.25 + k * 0.25, 0.25 - k * 0.25) * r
				var a := c + o + Vector2(-0.55, 0.55) * r * 0.6
				var b := c + o + Vector2(0.55, -0.55) * r * 0.6
				ci.draw_line(a, b, col.lightened(0.4), w * 1.4)
				ci.draw_line(a, b, Color(1, 1, 1, col.a), w * 0.5)
			_star(ci, c + Vector2(-0.6, 0.6) * r, r * 0.32, 6, col)
		"smart":
			ci.draw_arc(c, r * 0.78, 0, TAU, 32, col, w)
			ci.draw_arc(c, r * 0.36, 0, TAU, 24, col, w * 0.8)
			for k in 4:
				var d := Vector2.from_angle(k * PI * 0.5)
				ci.draw_line(c + d * r * 0.5, c + d * r * 1.02, col, w)
			ci.draw_circle(c, r * 0.12, Color(1, 0.3, 0.2, col.a))
		"bombs":
			var bc := c + Vector2(-0.12, 0.15) * r
			ci.draw_circle(bc, r * 0.62, Color(0.12, 0.12, 0.14, col.a))
			ci.draw_arc(bc, r * 0.62, 0, TAU, 28, col, w * 0.8)
			ci.draw_circle(bc + Vector2(-0.22, -0.22) * r, r * 0.13, Color(1, 1, 1, 0.6 * col.a))
			ci.draw_rect(Rect2(bc + Vector2(0.25, -0.72) * r, Vector2(0.24, 0.22) * r), col)
			var fuse := PackedVector2Array([bc + Vector2(0.37, -0.7) * r, bc + Vector2(0.55, -0.95) * r, bc + Vector2(0.75, -0.9) * r])
			ci.draw_polyline(fuse, Color(0.9, 0.8, 0.6, col.a), w * 0.7)
			_star(ci, bc + Vector2(0.8, -0.95) * r, r * 0.28, 5, Color(1.0, 0.85, 0.2, col.a))
		"tractor":
			# Hoefijzermagneet met twee bolletjes die naar elkaar toe vliegen
			var mc := c + Vector2(0, 0.1) * r
			ci.draw_arc(mc, r * 0.45, 0, PI, 20, col, w * 2.2)
			for sx: float in [-1.0, 1.0]:
				var top := mc + Vector2(sx * 0.45, 0) * r
				ci.draw_line(top, top + Vector2(0, -0.45) * r, col, w * 2.2)
				ci.draw_line(top + Vector2(-0.12, -0.45) * r, top + Vector2(0.12, -0.45) * r, Color(1, 1, 1, col.a), w * 1.6)
				ci.draw_circle(c + Vector2(sx * 0.82, -0.62) * r, r * 0.14, Color(1.0, 0.45, 0.3, col.a))
				ci.draw_line(c + Vector2(sx * 0.62, -0.62) * r, c + Vector2(sx * 0.3, -0.62) * r, Color(col, col.a * 0.7), w * 0.6)
		"missiles":
			var d := Vector2(0.7071, -0.7071)
			var n := Vector2(0.7071, 0.7071)
			var tip := c + d * r * 0.95
			var back := c - d * r * 0.55
			ci.draw_colored_polygon(PackedVector2Array([back - n * r * 0.4 - d * r * 0.15, back + n * r * 0.4 - d * r * 0.15, back + n * r * 0.18 + d * r * 0.3, back - n * r * 0.18 + d * r * 0.3]), col.darkened(0.3))
			ci.draw_colored_polygon(PackedVector2Array([tip, back + n * r * 0.2 + d * r * 0.5, back + n * r * 0.2, back - n * r * 0.2, back - n * r * 0.2 + d * r * 0.5]), Color(0.9, 0.9, 0.95, col.a))
			ci.draw_colored_polygon(PackedVector2Array([tip, tip - d * r * 0.35 + n * r * 0.2, tip - d * r * 0.35 - n * r * 0.2]), col)
			ci.draw_colored_polygon(PackedVector2Array([back - d * r * 0.05 + n * r * 0.14, back - d * r * 0.05 - n * r * 0.14, back - d * r * 0.55]), Color(1.0, 0.6, 0.1, col.a))
		"blades":
			var outline := PackedVector2Array([c + Vector2(-0.88, -0.75) * r, c + Vector2(0.88, -0.75) * r, c + Vector2(0.68, 0.35) * r, c + Vector2(0, 1.0) * r, c + Vector2(-0.68, 0.35) * r])
			ci.draw_colored_polygon(outline, col.darkened(0.62))
			outline.append(outline[0])
			ci.draw_polyline(outline, col, w)
			var bolt := PackedVector2Array([c + Vector2(0.14, -0.65) * r, c + Vector2(-0.38, 0.05) * r, c + Vector2(0.02, 0.05) * r, c + Vector2(-0.13, 0.64) * r, c + Vector2(0.45, -0.13) * r, c + Vector2(0.06, -0.13) * r])
			ci.draw_colored_polygon(bolt, col)
		"tesla":
			var pts := PackedVector2Array([c + Vector2(0.15, -1.0) * r, c + Vector2(-0.45, 0.1) * r, c + Vector2(-0.02, 0.1) * r,
				c + Vector2(-0.25, 1.0) * r, c + Vector2(0.5, -0.2) * r, c + Vector2(0.06, -0.2) * r])
			ci.draw_colored_polygon(pts, col)
			pts.append(pts[0])
			ci.draw_polyline(pts, Color(1, 1, 1, col.a), w * 0.5)
		"flip_blast":
			# Pijl in een rondje (flip) met een explosie-ster
			ci.draw_arc(c, r * 0.6, PI * 0.2, PI * 1.8, 24, col, w)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.55, -0.45) * r, c + Vector2(0.85, -0.05) * r, c + Vector2(0.35, -0.05) * r]), col)
			_star(ci, c, r * 0.38, 8, Color(1.0, 0.85, 0.3, col.a))
		"spin_storm":
			ci.draw_arc(c, r * 0.75, 0, PI * 1.5, 24, col, w * 0.8)
			var zz := PackedVector2Array([c + Vector2(0.1, -0.7) * r, c + Vector2(-0.25, 0.0) * r, c + Vector2(0.15, 0.0) * r, c + Vector2(-0.15, 0.7) * r])
			ci.draw_polyline(zz, Color(1, 1, 1, col.a), w * 1.3)
		"momentum":
			for k in 3:
				var x := -0.65 + k * 0.46
				ci.draw_line(c + Vector2(x, 0.55) * r, c + Vector2(x + 0.22, 0.15 - k * 0.35) * r, Color(col, 0.65 + k * 0.15), w * 1.7)
		"afterimage":
			# Zelfde groene dubbele dash-pijl, met een transparante zijwaartse afdruk.
			for dx: float in [-0.36, 0.20]:
				ci.draw_polyline(PackedVector2Array([c + Vector2(dx - 0.25, -0.45) * r, c + Vector2(dx + 0.25, 0) * r, c + Vector2(dx - 0.25, 0.45) * r]), col, w * 1.5)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-0.74, -0.78) * r, c + Vector2(-0.20, -0.78) * r, c + Vector2(-0.42, -0.35) * r]), Color(col, col.a * 0.45), w)
		"split_boost":
			for k in 3:
				var o := Vector2(-0.45 + k * 0.35, 0)
				ci.draw_polyline(PackedVector2Array([c + (o + Vector2(-0.15, -0.45)) * r, c + (o + Vector2(0.2, 0)) * r, c + (o + Vector2(-0.15, 0.45)) * r]),
					Color(col, col.a * (0.4 + k * 0.3)), w * 1.3)
		"flip_shield", "roll_shield":
			var sh := PackedVector2Array([c + Vector2(0, -0.85) * r, c + Vector2(0.7, -0.55) * r, c + Vector2(0.6, 0.25) * r,
				c + Vector2(0, 0.85) * r, c + Vector2(-0.6, 0.25) * r, c + Vector2(-0.7, -0.55) * r, c + Vector2(0, -0.85) * r])
			ci.draw_polyline(sh, col, w * 1.2)
			ci.draw_arc(c, r * 0.3, PI * 0.2, PI * 1.8, 16, Color(1, 1, 1, col.a), w * 0.8)
		"backdraft":
			# Een centrale vonk en één duidelijke bliksemschicht.
			ci.draw_arc(c, r * 0.88, 0.2 * PI, 1.8 * PI, 24, Color(col, col.a * 0.65), w)
			var bolt := PackedVector2Array([c + Vector2(0.15, -1.0) * r, c + Vector2(-0.45, 0.08) * r, c + Vector2(-0.02, 0.08) * r,
				c + Vector2(-0.18, 0.94) * r, c + Vector2(0.52, -0.15) * r, c + Vector2(0.08, -0.15) * r])
			ci.draw_colored_polygon(bolt, col)
			ci.draw_circle(c + Vector2(-0.63, -0.58) * r, r * 0.09, Color.WHITE)
		"nova":
			for k in 3:
				ci.draw_arc(c, r * (0.35 + k * 0.3), 0, TAU, 32, Color(col.r, col.g, col.b, col.a * (1.0 - k * 0.28)), w * (1.2 - k * 0.25))
			ci.draw_circle(c, r * 0.16, Color(1, 1, 1, col.a))
		"power":
			# Krachtcel: batterij met bliksem
			ci.draw_rect(Rect2(c + Vector2(-0.45, -0.75) * r, Vector2(0.9, 1.55) * r), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-0.18, -0.95) * r, Vector2(0.36, 0.2) * r), col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.08, -0.55) * r, c + Vector2(-0.25, 0.08) * r, c + Vector2(0.0, 0.08) * r,
				c + Vector2(-0.1, 0.6) * r, c + Vector2(0.25, -0.08) * r, c + Vector2(0.0, -0.08) * r]), Color(1.0, 0.9, 0.3, col.a))
		"cooling":
			for k in 3:
				var d := Vector2.from_angle(k * PI / 3.0 + PI * 0.5)
				ci.draw_line(c - d * r * 0.95, c + d * r * 0.95, col, w)
				for sgn: float in [-1.0, 1.0]:
					var q := c + d * sgn * r * 0.6
					ci.draw_line(q, q + (d * sgn).rotated(0.8) * r * 0.3, col, w * 0.8)
					ci.draw_line(q, q + (d * sgn).rotated(-0.8) * r * 0.3, col, w * 0.8)
		"magnet":
			# Hoefijzermagneet: U-vorm met rode en witte poten
			var mc := c + Vector2(0, 0.05) * r
			ci.draw_arc(mc, r * 0.55, 0, PI, 24, Color(0.9, 0.2, 0.2, col.a), r * 0.36)
			ci.draw_rect(Rect2(mc + Vector2(-0.73, -0.75) * r, Vector2(0.36, 0.75) * r), Color(0.9, 0.2, 0.2, col.a))
			ci.draw_rect(Rect2(mc + Vector2(0.37, -0.75) * r, Vector2(0.36, 0.75) * r), Color(0.9, 0.2, 0.2, col.a))
			ci.draw_rect(Rect2(mc + Vector2(-0.73, -0.95) * r, Vector2(0.36, 0.25) * r), Color(0.9, 0.92, 0.95, col.a))
			ci.draw_rect(Rect2(mc + Vector2(0.37, -0.95) * r, Vector2(0.36, 0.25) * r), Color(0.9, 0.92, 0.95, col.a))
			for k in 3:
				var y := (-0.95 - 0.12 - k * 0.0) * r
				ci.draw_line(mc + Vector2(-0.55 + k * 0.55, y - 0.08 * r), mc + Vector2(-0.55 + k * 0.55, y - 0.22 * r), Color(0.4, 1.0, 0.85, col.a), w * 0.8)
		"armor":
			var pts := PackedVector2Array([c + Vector2(0, -0.95) * r, c + Vector2(0.78, -0.65) * r, c + Vector2(0.7, 0.1) * r,
				c + Vector2(0, 0.95) * r, c + Vector2(-0.7, 0.1) * r, c + Vector2(-0.78, -0.65) * r])
			ci.draw_colored_polygon(pts, col.darkened(0.45))
			pts.append(pts[0])
			ci.draw_polyline(pts, col, w)
			ci.draw_line(c + Vector2(0, -0.6) * r, c + Vector2(0, 0.55) * r, col, w * 0.8)
			ci.draw_line(c + Vector2(-0.45, -0.25) * r, c + Vector2(0.45, -0.25) * r, col, w * 0.8)
		"nano":
			var pts := PackedVector2Array()
			for k in 7:
				pts.append(c + Vector2.from_angle(k * TAU / 6.0 + PI / 6.0) * r * 0.9)
			ci.draw_polyline(pts, col, w)
			ci.draw_rect(Rect2(c + Vector2(-0.12, -0.5) * r, Vector2(0.24, 1.0) * r), Color(0.4, 1.0, 0.5, col.a))
			ci.draw_rect(Rect2(c + Vector2(-0.5, -0.12) * r, Vector2(1.0, 0.24) * r), Color(0.4, 1.0, 0.5, col.a))
		"crit":
			# Kritiek: richtkruis met een felle ster en een uitroepteken
			ci.draw_arc(c, r * 0.72, 0, TAU, 32, col, w)
			for k in 4:
				var d := Vector2.from_angle(k * PI * 0.5)
				ci.draw_line(c + d * r * 0.5, c + d * r * 0.98, col, w)
			_star(ci, c, r * 0.42, 8, Color(1.0, 0.8, 0.25, col.a))
			ci.draw_rect(Rect2(c + Vector2(-0.07, -0.3) * r, Vector2(0.14, 0.38) * r), Color(0.6, 0.1, 0.05, col.a))
			ci.draw_rect(Rect2(c + Vector2(-0.07, 0.16) * r, Vector2(0.14, 0.13) * r), Color(0.6, 0.1, 0.05, col.a))
		"optics":
			var top := PackedVector2Array()
			var bot := PackedVector2Array()
			for k in 17:
				var x := -1.0 + k / 8.0
				top.append(c + Vector2(x, -cos(x * PI * 0.5) * 0.55) * r)
				bot.append(c + Vector2(x, cos(x * PI * 0.5) * 0.55) * r)
			ci.draw_polyline(top, col, w)
			ci.draw_polyline(bot, col, w)
			ci.draw_circle(c, r * 0.36, col)
			ci.draw_circle(c, r * 0.16, Color(0.05, 0.05, 0.08, col.a))
			ci.draw_circle(c + Vector2(-0.1, -0.1) * r, r * 0.07, Color(1, 1, 1, col.a))
		"heal":
			ci.draw_rect(Rect2(c + Vector2(-0.22, -0.75) * r, Vector2(0.44, 1.5) * r), col)
			ci.draw_rect(Rect2(c + Vector2(-0.75, -0.22) * r, Vector2(1.5, 0.44) * r), col)
		"score":
			_star(ci, c, r * 0.95, 5, col)
		"coin":
			ci.draw_circle(c, r * 0.9, Color(1.0, 0.75, 0.15, col.a))
			ci.draw_arc(c, r * 0.9, 0, TAU, 24, Color(0.6, 0.38, 0.05, col.a), w * 0.7)
			ci.draw_arc(c, r * 0.6, 0, TAU, 20, Color(1.0, 0.92, 0.55, col.a), w * 0.6)
		"chest":
			ci.draw_rect(Rect2(c + Vector2(-0.85, -0.2) * r, Vector2(1.7, 0.95) * r), Color(0.5, 0.27, 0.1, col.a))
			ci.draw_rect(Rect2(c + Vector2(-0.85, -0.7) * r, Vector2(1.7, 0.5) * r), Color(0.6, 0.33, 0.14, col.a))
			ci.draw_rect(Rect2(c + Vector2(-0.85, -0.7) * r, Vector2(1.7, 1.45) * r), col, false, w * 0.7)
			ci.draw_rect(Rect2(c + Vector2(-0.15, -0.35) * r, Vector2(0.3, 0.35) * r), col)
		"caterpillar":
			# Dikke larve op zijn rug: pootjes omhoog en een rood kruis op de buik
			for k in 3:
				var lx := (-0.35 + k * 0.35) * r
				ci.draw_line(c + Vector2(lx, -0.25 * r), c + Vector2(lx + 0.06 * r, -0.62 * r), Color(0.3, 0.65, 0.18, col.a), w)
			ci.draw_circle(c + Vector2(-0.35, 0.05) * r, r * 0.42, Color(0.42, 0.9, 0.25, col.a))
			ci.draw_circle(c + Vector2(0.25, 0.05) * r, r * 0.45, Color(0.42, 0.9, 0.25, col.a))
			ci.draw_circle(c + Vector2(0.8, 0.0) * r, r * 0.24, Color(0.55, 0.95, 0.35, col.a))
			ci.draw_circle(c + Vector2(0.86, -0.06) * r, r * 0.06, Color(0, 0, 0, col.a))
			ci.draw_rect(Rect2(c + Vector2(-0.13, -0.32) * r, Vector2(0.18, 0.56) * r), Color(0.95, 0.08, 0.08, col.a))
			ci.draw_rect(Rect2(c + Vector2(-0.32, -0.13) * r, Vector2(0.56, 0.18) * r), Color(0.95, 0.08, 0.08, col.a))
		"gust":
			# Drie golvende windstrepen met een propje links
			for k in 3:
				var y := (-0.45 + k * 0.45) * r
				var pts := PackedVector2Array()
				for j in 9:
					var x := (-0.35 + j * 0.15) * r
					pts.append(c + Vector2(x, y + sin(j * 0.9 + k) * 0.12 * r))
				ci.draw_polyline(pts, col, w)
			ci.draw_line(c + Vector2(-0.85, -0.45) * r, c + Vector2(-0.55, 0.45) * r, col.lightened(0.3), w * 1.4)
			ci.draw_line(c + Vector2(-0.55, -0.45) * r, c + Vector2(-0.85, 0.45) * r, col.lightened(0.3), w * 1.4)
		"beam":
			# Dikke rode straal met een witte kern en een flits aan het eind
			var a := c + Vector2(-0.85, 0.55) * r
			var b := c + Vector2(0.8, -0.5) * r
			ci.draw_line(a, b, Color(col, col.a * 0.45), w * 3.4)
			ci.draw_line(a, b, col, w * 1.8)
			ci.draw_line(a, b, Color(1, 0.95, 0.95, col.a), w * 0.6)
			_star(ci, b, r * 0.34, 6, Color(1.0, 0.85, 0.8, col.a))
		"cryo":
			# Mijn met een sneeuwvlok erop
			ci.draw_circle(c + Vector2(0, 0.35) * r, r * 0.55, Color(0.1, 0.16, 0.22, col.a))
			ci.draw_arc(c + Vector2(0, 0.35) * r, r * 0.55, PI, TAU, 16, col, w * 0.8)
			ci.draw_line(c + Vector2(-0.8, 0.35) * r, c + Vector2(0.8, 0.35) * r, col, w)
			for k in 3:
				var d := Vector2.from_angle(k * PI / 3.0) * r * 0.45
				var fc := c + Vector2(0, -0.35) * r
				ci.draw_line(fc - d, fc + d, Color(1, 1, 1, col.a), w * 0.8)
		"disc":
			var shape := PackedVector2Array([c + Vector2(-1.0, -0.75) * r, c + Vector2(-0.15, -0.27) * r,
				c + Vector2(0.9, -0.65) * r, c + Vector2(0.68, -0.10) * r, c + Vector2(0, 0.48) * r, c + Vector2(-0.68, -0.12) * r])
			ci.draw_colored_polygon(shape, col)
			shape.append(shape[0])
			ci.draw_polyline(shape, Color(1.0, 0.85, 0.45, col.a), w * 0.7)
			ci.draw_arc(c, 0.93 * r, 0.15 * PI, 0.85 * PI, 16, Color(col, col.a * 0.8), w * 0.65)
		"wingman":
			# Klein droneje van boven met vier propjes en een oog
			ci.draw_line(c + Vector2(-0.55, -0.55) * r, c + Vector2(0.55, 0.55) * r, col, w * 1.2)
			ci.draw_line(c + Vector2(0.55, -0.55) * r, c + Vector2(-0.55, 0.55) * r, col, w * 1.2)
			for d: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				ci.draw_arc(c + d * 0.55 * r, r * 0.3, 0, TAU, 14, col, w * 0.8)
			ci.draw_rect(Rect2(c - Vector2(0.25, 0.25) * r, Vector2(0.5, 0.5) * r), Color(0.12, 0.16, 0.13, col.a))
			ci.draw_circle(c, r * 0.13, col.lightened(0.4))
		"clock":
			ci.draw_arc(c, r * 0.85, 0, TAU, 28, col, w * 1.2)
			ci.draw_line(c, c + Vector2(0, -0.6) * r, col, w * 1.1)
			ci.draw_line(c, c + Vector2(0.42, 0.1) * r, col, w * 1.1)
			for k in 4:
				var d := Vector2.from_angle(k * PI * 0.5)
				ci.draw_line(c + d * r * 0.65, c + d * r * 0.8, col, w)
		"wave":
			for k in 3:
				var pts := PackedVector2Array()
				for j in 11:
					var x := (-0.9 + j * 0.18) * r
					pts.append(c + Vector2(x, (-0.4 + k * 0.4) * r + sin(j * 0.8 + k * 0.7) * 0.18 * r))
				ci.draw_polyline(pts, col, w * 1.1)
		"combo":
			# x-teken met twee kleine flitsen
			ci.draw_line(c + Vector2(-0.5, -0.5) * r, c + Vector2(0.5, 0.5) * r, col, w * 1.6)
			ci.draw_line(c + Vector2(0.5, -0.5) * r, c + Vector2(-0.5, 0.5) * r, col, w * 1.6)
			_star(ci, c + Vector2(0.75, -0.7) * r, r * 0.28, 4, col.lightened(0.3))
			_star(ci, c + Vector2(-0.75, 0.7) * r, r * 0.22, 4, col.lightened(0.3))
		_:
			ci.draw_circle(c, r * 0.5, col)


static func _star(ci: CanvasItem, c: Vector2, r: float, n: int, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in n * 2:
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2.from_angle(-PI * 0.5 + k * PI / n) * rr)
	ci.draw_colored_polygon(pts, col)


## Een Control die één pictogram tekent (voor in de keuzekaarten).
class IconView:
	extends Control
	var id := ""
	var col := Color.WHITE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(col.r * 0.18, col.g * 0.18, col.b * 0.18, 0.95))
		draw_arc(c, r - 1.5, 0, TAU, 40, col.darkened(0.2), 2.5)
		SwarmIcons.draw(self, id, c, r * 0.68, col)
