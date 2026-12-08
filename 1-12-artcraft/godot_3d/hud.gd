extends Node2D
# Interface 2D (textes, boutons, fiches) superposée à la vue 3D.

var g

func _process(_d: float) -> void:
	queue_redraw()

func sp(p: Vector2, lift: float) -> Variant:
	var w: Vector3 = g.world_pos(p, lift)
	if g.cam.is_position_behind(w):
		return null
	return g.cam.unproject_position(w)

func bar(c: Vector2, w: float, ratio: float) -> void:
	draw_rect(Rect2(c.x - w / 2.0, c.y, w, 3), Color(0.5, 0, 0))
	draw_rect(Rect2(c.x - w / 2.0, c.y, w * clampf(ratio, 0.0, 1.0), 3), Color(0.2, 1, 0.2))

func _draw() -> void:
	var font := ThemeDB.fallback_font
	var vs: Vector2 = g.vsize()
	for v in g.villages:
		var q: Variant = sp(v["pos"], 3.6)
		if q != null:
			var s: Vector2 = q
			draw_string(font, s + Vector2(-30, 0), "%d hommes" % g.pop(v), HORIZONTAL_ALIGNMENT_CENTER, 60, 13, Color.WHITE)
		for m in v["vil"]:
			if m["hp"] < m["maxhp"]:
				var q2: Variant = sp(m["pos"], 1.3)
				if q2 != null:
					bar(q2, 10.0, m["hp"] / m["maxhp"])
	for a in g.armies:
		if g.men(a) <= 0:
			continue
		for i in range(1, g.men(a)):
			var s2: Dictionary = a["sq"][i]
			if s2["hp"] < s2["maxhp"]:
				var q3: Variant = sp(s2["pos"], 1.5)
				if q3 != null:
					bar(q3, 10.0, s2["hp"] / s2["maxhp"])
		var ld: Dictionary = a["sq"][0]
		var q4: Variant = sp(ld["pos"], 4.6)
		if q4 != null:
			var s4: Vector2 = q4
			bar(s4 + Vector2(0, 14), 24.0, ld["hp"] / ld["maxhp"])
			draw_string(font, s4 + Vector2(-16, 0), str(g.men(a)), HORIZONTAL_ALIGNMENT_CENTER, 32, 15, Color.WHITE)
	var me: Dictionary = g.armies[0]
	if g.men(me) > 0 and me["dest"].distance_to(me["pos"]) > 4.0:
		var a1: Variant = sp(me["pos"], 0.3)
		var b1: Variant = sp(me["dest"], 0.3)
		if a1 != null and b1 != null:
			draw_line(a1, b1, Color(1, 1, 1, 0.6), 1.5)
			draw_arc(b1, 6.0, 0.0, TAU, 20, Color(1, 1, 1, 0.8), 1.5)
	var owned := 0
	for v in g.villages:
		if v["owner"] == 1:
			owned += 1
	draw_rect(Rect2(0, 0, vs.x, 34), Color(0, 0, 0, 0.65))
	draw_string(font, Vector2(12, 23), "Hommes : %d    Vivres : %d    Villages : %d/%d    Ordre : %s   [Flèches] caméra [Q/E] tourner [Molette] zoom [F] centrer [B] sculpter" % [g.men(me), int(me["food"]), owned, g.villages.size(), "RECRUTER" if g.recruit_order else "ATTAQUER"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)
	if g.msg_t > 0.0 or g.paused or g.over:
		var t: String = "PAUSE" if g.paused and not g.over else g.msg
		draw_rect(Rect2(0, vs.y - 36, vs.x, 36), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(12, vs.y - 12), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.6))
	draw_buttons(font)
	draw_hover(font, vs)
	if g.sculpt:
		var mp: Vector2 = get_viewport().get_mouse_position()
		draw_string(font, mp + Vector2(16, 24), "falloff %d %%  taille %d" % [int(g.falloff * 100.0), int(g.brush_r)], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.9, 0.1))

func draw_buttons(font: Font) -> void:
	var mp: Vector2 = get_viewport().get_mouse_position()
	var vs: Vector2 = g.vsize()
	draw_rect(Rect2(vs.x - 138, 38, 134, 4 + g.BUTTONS.size() * 38), Color(0, 0, 0, 0.5))
	for i in g.BUTTONS.size():
		var r: Rect2 = g.button_rect(i)
		var active: bool = (i == 2 and g.paused) or (i == 4 and g.intensity == 0.25) or (i == 5 and g.intensity == 0.5) or (i == 6 and g.intensity == 1.0) or (i < 2 and g.flash_btn == i and g.flash_t > 0.0)
		var c := Color(0.2, 0.4, 0.8) if active else Color(0.25, 0.25, 0.3)
		if r.has_point(mp):
			c = c.lightened(0.25)
		draw_rect(r, c)
		draw_rect(r, Color.WHITE, false, 1.0)
		draw_string(font, r.position + Vector2(0, 22), g.BUTTONS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, Color.WHITE)

func draw_hover(font: Font, vs: Vector2) -> void:
	var mp: Vector2 = get_viewport().get_mouse_position()
	var found: Dictionary = {}
	var kind := ""
	var bd := 12.0
	for v in g.villages:
		for m in v["vil"]:
			var q: Variant = sp(m["pos"], 0.5)
			if q != null:
				var d: float = (q as Vector2).distance_to(mp)
				if d < bd:
					bd = d
					found = m
					kind = "Villageois"
	for a in g.armies:
		for s in a["sq"]:
			var q2: Variant = sp(s["pos"], 0.5 if s != a["sq"][0] else 1.5)
			if q2 != null:
				var d2: float = (q2 as Vector2).distance_to(mp)
				if d2 < bd:
					bd = d2
					found = s
					kind = ("Chef " if s == a["sq"][0] else "Soldat ") + g.NAMES_OWNER[a["owner"]]
	for gh in g.ghosts:
		var gq: Variant = sp(gh["pos"], 0.7 + gh["age"] / 10.0 * 8.0)
		if gq != null:
			var gd: float = (gq as Vector2).distance_to(mp)
			if gd < bd:
				bd = gd
				found = gh["info"]
				kind = "Fantôme"
	if found.is_empty():
		return
	var lines: Array = [
		"%s %s" % [found["first"], found["last"]],
		"%s - occupation : %s" % [kind, g.JOBS[found["job"]]],
		"Santé : %d / %d    Force : %d" % [int(found["hp"]), int(found["maxhp"]), int(found["str"])],
	]
	var box := Rect2(mp.x + 14, mp.y + 14, 260, 62)
	box.position.x = min(box.position.x, vs.x - 270)
	box.position.y = min(box.position.y, vs.y - 70)
	draw_rect(box, Color(0, 0, 0, 0.8))
	for i in lines.size():
		draw_string(font, box.position + Vector2(8, 18 + i * 18), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
