extends Node2D
# Jeu de conquête inspiré de Powermonger : original, dessiné par code.

const W := 1152.0
const H := 648.0
const SPEED := 90.0
const COLORS := [Color(0.8, 0.8, 0.75), Color(0.2, 0.5, 1.0), Color(0.9, 0.25, 0.2), Color(0.95, 0.75, 0.1)]
const FIRST_NAMES := ["Jean", "Pierre", "Luc", "Marc", "Hugues", "Gaspard", "Thibault", "Arnaud", "Mathieu", "Étienne", "Baptiste", "Clément", "Odon", "Guilhem", "Raoul", "Simon"]
const LAST_NAMES := ["Dupont", "Martin", "Lefèvre", "Moreau", "Fournier", "Garnier", "Roux", "Faure", "Bonnet", "Chevalier", "Lambert", "Masson", "Perrin", "Marchand", "Colin", "Girard"]
const JOBS := ["marchand", "paysan", "pêcheur", "cordonnier", "forgeron"]
const JOB_COLORS := [Color(0.9, 0.8, 0.2), Color(0.5, 0.33, 0.15), Color(0.3, 0.8, 0.9), Color(0.7, 0.4, 0.8), Color(0.55, 0.55, 0.6)]

var villages: Array = []
var armies: Array = []
var blobs: Array = []
var rng := RandomNumberGenerator.new()
var tick_t := 0.0
var sec_t := 0.0
var paused := false
var recruit_order := true
var intensity := 0.5
var over := false
var msg := ""
var msg_t := 0.0

func _ready() -> void:
	new_game()

func make_person(pos: Vector2, soldier: bool) -> Dictionary:
	var hp: float = rng.randi_range(20, 40) + (10 if soldier else 0)
	var strength: float = rng.randi_range(3, 8) + (2 if soldier else 0)
	return {
		"first": FIRST_NAMES[rng.randi() % FIRST_NAMES.size()],
		"last": LAST_NAMES[rng.randi() % LAST_NAMES.size()],
		"job": rng.randi() % JOBS.size(),
		"hp": hp, "maxhp": hp, "str": strength,
		"pos": pos, "tgt": pos, "wait": 0.0, "foe": null,
	}

func new_game() -> void:
	rng.seed = 42
	villages.clear()
	armies.clear()
	blobs.clear()
	over = false
	paused = false
	for i in 40:
		blobs.append([Vector2(rng.randf_range(0, W), rng.randf_range(0, H)), rng.randf_range(40, 130), rng.randf_range(0.0, 1.0)])
	var tries := 0
	while villages.size() < 12 and tries < 1000:
		tries += 1
		var p := Vector2(rng.randf_range(70, W - 70), rng.randf_range(90, H - 60))
		var ok := true
		for v in villages:
			if p.distance_to(v["pos"]) < 150.0:
				ok = false
		if ok:
			var folk: Array = []
			var n: int = 12 if villages.is_empty() else rng.randi_range(5, 14)
			for k in n:
				folk.append(make_person(p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20, 45), false))
			villages.append({"pos": p, "vil": folk, "food": rng.randf_range(10, 40), "owner": 0})
	villages[0]["owner"] = 1
	var far: Array = []
	for i in villages.size():
		far.append(i)
	far.sort_custom(func(a, b): return villages[a]["pos"].distance_to(villages[0]["pos"]) > villages[b]["pos"].distance_to(villages[0]["pos"]))
	villages[far[0]]["owner"] = 2
	villages[far[1]]["owner"] = 3
	for o in [1, 2, 3]:
		var idx := -1
		for i in villages.size():
			if villages[i]["owner"] == o:
				idx = i
		var apos: Vector2 = villages[idx]["pos"] + Vector2(25, 20)
		var squad: Array = []
		for k in (15 if o == 1 else 12):
			squad.append(make_person(apos + Vector2(rng.randf_range(-10, 10), rng.randf_range(-10, 10)), true))
		armies.append({"pos": apos, "dest": villages[idx]["pos"], "target": -1, "at": -1, "chase": -1, "levied": -1, "quota": 0, "sq": squad, "food": 40.0, "owner": o, "wait": 0.0})
	set_msg("Cliquez pour déplacer votre armée. Survolez un personnage pour voir sa fiche.")

func pop(v: Dictionary) -> int:
	return v["vil"].size()

func men(a: Dictionary) -> int:
	return a["sq"].size()

func set_msg(t: String) -> void:
	msg = t
	msg_t = 6.0

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed:
		if e.keycode == KEY_SPACE and not over:
			paused = not paused
		elif e.keycode == KEY_1 or e.keycode == KEY_2 or e.keycode == KEY_3:
			press_button(3 + e.keycode - KEY_0)
		elif e.keycode == KEY_C:
			press_button(0)
		elif e.keycode == KEY_A:
			press_button(1)
		elif e.keycode == KEY_R:
			new_game()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for i in BUTTONS.size():
			if button_rect(i).has_point(e.position):
				press_button(i)
				get_viewport().set_input_as_handled()
				return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not over and not paused:
		var a: Dictionary = armies[0]
		if men(a) <= 0:
			return
		var p: Vector2 = e.position
		var best := -1
		for i in villages.size():
			if villages[i]["pos"].distance_to(p) < 30.0:
				best = i
		a["at"] = -1
		a["chase"] = -1
		for i in range(1, armies.size()):
			if men(armies[i]) > 0 and armies[i]["pos"].distance_to(p) < 26.0:
				a["chase"] = i
				a["target"] = -1
				a["dest"] = armies[i]["pos"]
				set_msg("Votre armée poursuit l'ennemi pour l'attaquer !")
				return
		if best >= 0:
			a["target"] = best
			a["dest"] = villages[best]["pos"]
		else:
			a["target"] = -1
			a["dest"] = p

func _process(delta: float) -> void:
	msg_t = max(0.0, msg_t - delta)
	if not paused and not over:
		step(delta)
	queue_redraw()

func step(delta: float) -> void:
	for a in armies:
		if men(a) <= 0:
			continue
		if a["owner"] != 1:
			ai_think(a, delta)
		var ch: int = a["chase"]
		if ch >= 0:
			if men(armies[ch]) > 0:
				a["dest"] = armies[ch]["pos"]
			else:
				a["chase"] = -1
				a["dest"] = a["pos"]
		var d: Vector2 = a["dest"] - a["pos"]
		if d.length() > 4.0:
			a["pos"] += d.normalized() * min(SPEED * delta, d.length())
		elif a["target"] >= 0 and a["at"] < 0:
			a["at"] = a["target"]
	tick_t += delta
	if tick_t >= 0.5:
		tick_t -= 0.5
		half_second()
	sec_t += delta
	if sec_t >= 1.0:
		sec_t -= 1.0
		one_second()
	check_end()
	update_visuals(delta)

func pair_up(att: Array, def: Array) -> void:
	for i in att.size():
		att[i]["foe"] = def[i % def.size()]
	for j in def.size():
		def[j]["foe"] = att[j % att.size()]

func clear_foes() -> void:
	for v in villages:
		for m in v["vil"]:
			m["foe"] = null
	for a in armies:
		for s in a["sq"]:
			s["foe"] = null

func assign_fights() -> void:
	clear_foes()
	for i in armies.size():
		for j in range(i + 1, armies.size()):
			var x: Dictionary = armies[i]
			var y: Dictionary = armies[j]
			if men(x) > 0 and men(y) > 0 and x["pos"].distance_to(y["pos"]) < 24.0:
				pair_up(x["sq"], y["sq"])
	for a in armies:
		if men(a) <= 0 or a["at"] < 0:
			continue
		var v: Dictionary = villages[a["at"]]
		var friendly: bool = v["owner"] == a["owner"] or (v["owner"] == 0 and a["owner"] == 1 and recruit_order)
		if not friendly and not v["vil"].is_empty():
			pair_up(a["sq"], v["vil"])

func approach(p: Dictionary, delta: float) -> void:
	var f: Dictionary = p["foe"]
	var d: Vector2 = f["pos"] - p["pos"]
	if d.length() > 7.0:
		p["pos"] += d.normalized() * min(60.0 * delta, d.length())
	else:
		p["pos"] += Vector2.from_angle(rng.randf() * TAU) * 20.0 * delta

func update_visuals(delta: float) -> void:
	assign_fights()
	for v in villages:
		for m in v["vil"]:
			if m["foe"] != null:
				approach(m, delta)
				continue
			if m["wait"] > 0.0:
				m["wait"] -= delta
				continue
			var d: Vector2 = m["tgt"] - m["pos"]
			if d.length() < 2.0:
				m["tgt"] = v["pos"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20, 50)
				m["wait"] = rng.randf_range(0.5, 3.0)
			else:
				m["pos"] += d.normalized() * min(22.0 * delta, d.length())
	for a in armies:
		var sq: Array = a["sq"]
		var moving: bool = a["dest"].distance_to(a["pos"]) > 4.0
		var dir: Vector2 = (a["dest"] - a["pos"]).normalized()
		var side: Vector2 = dir.orthogonal()
		for i in sq.size():
			if sq[i]["foe"] != null:
				approach(sq[i], delta * 1.5)
				continue
			var goal: Vector2
			if moving:
				var row: int = i / 5
				var col: int = i % 5
				goal = a["pos"] - dir * (18.0 + row * 11.0) + side * (col - 2) * 11.0
			else:
				var ring: int = i / 20
				var in_ring: int = mini(20, sq.size() - ring * 20)
				var r: float = 26.0 + ring * 16.0
				goal = a["pos"] + Vector2.from_angle((i % 20) * TAU / in_ring + ring * 0.3) * r
			var d: Vector2 = goal - sq[i]["pos"]
			if d.length() > 1.5:
				sq[i]["pos"] += d.normalized() * min((SPEED * 1.3 + d.length()) * delta, d.length())

func ai_think(a: Dictionary, delta: float) -> void:
	if a["at"] >= 0 and villages[a["at"]]["owner"] == a["owner"]:
		a["wait"] += delta
		if a["wait"] < 6.0:
			return
	elif a["target"] >= 0 and a["at"] < 0:
		return
	elif a["at"] >= 0:
		return
	a["wait"] = 0.0
	var best := -1
	var bs := 1e9
	for i in villages.size():
		var v: Dictionary = villages[i]
		if v["owner"] == a["owner"]:
			continue
		var s: float = v["pos"].distance_to(a["pos"]) + pop(v) * 15.0
		if v["owner"] == 1:
			s += 100.0
		if s < bs:
			bs = s
			best = i
	if best >= 0 and men(a) >= pop(villages[best]) * 0.8:
		a["target"] = best
		a["dest"] = villages[best]["pos"]
		a["at"] = -1
	else:
		for i in villages.size():
			if villages[i]["owner"] == a["owner"]:
				a["target"] = i
				a["dest"] = villages[i]["pos"]
				a["at"] = -1
				break

# Chaque combattant frappe un adversaire au hasard : les dégâts dépendent de sa force et de sa santé.
func hit_power(p: Dictionary) -> float:
	return p["str"] * rng.randf_range(0.3, 0.7) * (0.5 + 0.5 * p["hp"] / p["maxhp"])

func exchange(att: Array, def: Array) -> void:
	if att.is_empty() or def.is_empty():
		return
	var pa: Array = []
	var pd: Array = []
	for p in att:
		pa.append(hit_power(p))
	for p in def:
		pd.append(hit_power(p))
	for i in pa.size():
		def[i % def.size()]["hp"] -= pa[i]
	for j in pd.size():
		att[j % att.size()]["hp"] -= pd[j]
	remove_dead(att)
	remove_dead(def)

func remove_dead(list: Array) -> void:
	for i in range(list.size() - 1, -1, -1):
		if list[i]["hp"] <= 0.0:
			list.remove_at(i)

func half_second() -> void:
	for i in armies.size():
		for j in range(i + 1, armies.size()):
			var x: Dictionary = armies[i]
			var y: Dictionary = armies[j]
			if men(x) > 0 and men(y) > 0 and x["pos"].distance_to(y["pos"]) < 24.0:
				exchange(x["sq"], y["sq"])
				if x["owner"] == 1 or y["owner"] == 1:
					set_msg("Combat entre armées !")
	for a in armies:
		if a["at"] < 0:
			a["levied"] = -1
		if men(a) <= 0 or a["at"] < 0:
			continue
		var v: Dictionary = villages[a["at"]]
		var recruiting: bool = a["owner"] != 1 or recruit_order
		if v["owner"] == a["owner"] or (v["owner"] == 0 and a["owner"] == 1 and recruit_order):
			if recruiting and a["levied"] != a["at"]:
				a["levied"] = a["at"]
				var inten: float = intensity if a["owner"] == 1 else 0.25
				var n: int = mini(int(ceil(pop(v) * inten)), 60 - men(a))
				for k in maxi(n, 0):
					a["sq"].append(v["vil"].pop_back())
				if a["owner"] == 1 and n > 0:
					set_msg("%d villageois recrutés." % n)
			var take: float = min(v["food"], 4.0)
			v["food"] -= take
			a["food"] += take
		else:
			var inten2: float = intensity if a["owner"] == 1 else 0.5
			if a["levied"] != a["at"]:
				a["levied"] = a["at"]
				a["quota"] = maxi(1, int(ceil(pop(v) * inten2)))
			var before: int = pop(v)
			exchange(a["sq"], v["vil"])
			a["quota"] -= before - pop(v)
			if (a["quota"] <= 0 or v["vil"].is_empty()) and men(a) > 0:
				v["owner"] = a["owner"]
				if v["vil"].is_empty():
					for k in 3:
						v["vil"].append(make_person(v["pos"] + Vector2.from_angle(rng.randf() * TAU) * 30.0, false))
				a["food"] += v["food"] * 0.5
				v["food"] *= 0.5
				if a["owner"] == 1:
					set_msg("Village conquis !")
	if men(armies[0]) <= 0 and not over:
		over = true
		set_msg("Votre armée est anéantie... Appuyez sur R pour rejouer.")

func one_second() -> void:
	for v in villages:
		v["food"] = min(80.0, v["food"] + 0.6)
		if v["owner"] != 0 and pop(v) < 25 and rng.randf() < 0.35:
			v["vil"].append(make_person(v["pos"] + Vector2.from_angle(rng.randf() * TAU) * 30.0, false))
		for p in v["vil"]:
			p["hp"] = min(p["maxhp"], p["hp"] + 0.5)
	for a in armies:
		if men(a) <= 0:
			continue
		for p in a["sq"]:
			p["hp"] = min(p["maxhp"], p["hp"] + 0.3)
		a["food"] -= men(a) * 0.04
		if a["food"] < 0:
			a["food"] = 0.0
			a["sq"].remove_at(rng.randi() % men(a))
			if a["owner"] == 1:
				set_msg("Votre armée a faim : des hommes désertent !")

func check_end() -> void:
	if over:
		return
	var mine := 0
	for v in villages:
		if v["owner"] == 1:
			mine += 1
	if mine == villages.size():
		over = true
		set_msg("VICTOIRE ! Toutes les terres sont à vous. Appuyez sur R pour rejouer.")

func draw_person(p: Dictionary, col: Color, soldier: bool) -> void:
	var pp: Vector2 = p["pos"]
	if soldier:
		draw_rect(Rect2(pp.x - 4, pp.y - 4, 8, 8), Color.BLACK)
		draw_rect(Rect2(pp.x - 3, pp.y - 3, 6, 6), col)
	else:
		draw_rect(Rect2(pp.x - 3, pp.y - 3, 6, 6), col)
	if p["hp"] < p["maxhp"]:
		draw_rect(Rect2(pp.x - 5, pp.y - 8, 10, 2), Color(0.5, 0, 0))
		draw_rect(Rect2(pp.x - 5, pp.y - 8, 10.0 * p["hp"] / p["maxhp"], 2), Color(0.2, 1, 0.2))

func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.32, 0.55, 0.28))
	for b in blobs:
		var c := Color(0.25, 0.45, 0.22) if b[2] < 0.6 else Color(0.5, 0.6, 0.3)
		c.a = 0.5
		draw_circle(b[0], b[1], c)
	var font := ThemeDB.fallback_font
	for v in villages:
		var p: Vector2 = v["pos"]
		var col: Color = COLORS[v["owner"]]
		draw_rect(Rect2(p.x - 14, p.y - 8, 28, 18), col.darkened(0.2))
		draw_colored_polygon(PackedVector2Array([Vector2(p.x - 18, p.y - 8), Vector2(p.x + 18, p.y - 8), Vector2(p.x, p.y - 26)]), col)
		draw_string(font, p + Vector2(-20, 30), "%d hommes" % pop(v), HORIZONTAL_ALIGNMENT_CENTER, 40, 13, Color.WHITE)
		for m in v["vil"]:
			draw_person(m, JOB_COLORS[m["job"]], false)
	for a in armies:
		var acol: Color = COLORS[a["owner"]]
		for s in a["sq"]:
			draw_person(s, acol, true)
	for a in armies:
		if men(a) <= 0:
			continue
		var p: Vector2 = a["pos"]
		var col: Color = COLORS[a["owner"]]
		draw_circle(p, 11, Color.BLACK)
		draw_circle(p, 9, col)
		draw_line(p, p + Vector2(0, -22), Color.BLACK, 2)
		draw_rect(Rect2(p.x, p.y - 22, 12, 7), col)
		draw_string(font, p + Vector2(-16, 26), str(men(a)), HORIZONTAL_ALIGNMENT_CENTER, 32, 14, Color.WHITE)
		if a["owner"] == 1 and a["dest"].distance_to(p) > 4.0:
			draw_line(p, a["dest"], Color(1, 1, 1, 0.4), 1)
	var me: Dictionary = armies[0]
	var owned := 0
	for v in villages:
		if v["owner"] == 1:
			owned += 1
	draw_rect(Rect2(0, 0, W, 34), Color(0, 0, 0, 0.65))
	draw_string(font, Vector2(12, 23), "Hommes : %d    Vivres : %d    Villages : %d/%d    Ordre : %s   [1-3] Violence [C] Recruter [A] Attaquer [Espace] pause [R] rejouer" % [men(me), int(me["food"]), owned, villages.size(), "RECRUTER" if recruit_order else "ATTAQUER"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
	if msg_t > 0.0 or paused or over:
		var t := "PAUSE" if paused and not over else msg
		draw_rect(Rect2(0, H - 36, W, 36), Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(12, H - 12), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 0.95, 0.6))
	draw_hover(font)

const BUTTONS := ["Recruter", "Attaquer", "Pause", "Rejouer", "1 : 25 %", "2 : 50 %", "3 : 100 %"]

func button_rect(i: int) -> Rect2:
	return Rect2(W - 130, 44 + i * 38, 118, 32)

func press_button(i: int) -> void:
	if i == 0:
		recruit_order = true
		set_msg("Ordre : RECRUTER (les volontaires des villages neutres et alliés vous rejoignent).")
	elif i == 1:
		recruit_order = false
		set_msg("Ordre : ATTAQUER (les villages neutres sont pris par la force).")
	elif i == 2:
		if not over:
			paused = not paused
	elif i == 3:
		new_game()
	else:
		intensity = [0.25, 0.5, 1.0][i - 4]
		set_msg("Violence : %d %% des personnes visées." % int(intensity * 100))

func draw_buttons(font: Font) -> void:
	var mp: Vector2 = get_local_mouse_position()
	draw_rect(Rect2(W - 138, 38, 134, 4 + BUTTONS.size() * 38), Color(0, 0, 0, 0.5))
	for i in BUTTONS.size():
		var r: Rect2 = button_rect(i)
		var active: bool = (i == 0 and recruit_order) or (i == 1 and not recruit_order) or (i == 2 and paused) or (i == 4 and intensity == 0.25) or (i == 5 and intensity == 0.5) or (i == 6 and intensity == 1.0)
		var c := Color(0.2, 0.4, 0.8) if active else Color(0.25, 0.25, 0.3)
		if r.has_point(mp):
			c = c.lightened(0.25)
		draw_rect(r, c)
		draw_rect(r, Color.WHITE, false, 1.0)
		draw_string(font, r.position + Vector2(0, 22), BUTTONS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16, Color.WHITE)

func draw_hover(font: Font) -> void:
	draw_buttons(font)
	var mp: Vector2 = get_local_mouse_position()
	var found: Dictionary = {}
	var kind := ""
	var bd := 10.0
	for v in villages:
		for m in v["vil"]:
			var d: float = m["pos"].distance_to(mp)
			if d < bd:
				bd = d
				found = m
				kind = "Villageois"
	for a in armies:
		for s in a["sq"]:
			var d: float = s["pos"].distance_to(mp)
			if d < bd:
				bd = d
				found = s
				kind = "Soldat " + NAMES_OWNER[a["owner"]]
	if found.is_empty():
		return
	var lines: Array = [
		"%s %s" % [found["first"], found["last"]],
		"%s - occupation : %s" % [kind, JOBS[found["job"]]],
		"Santé : %d / %d    Force : %d" % [int(found["hp"]), int(found["maxhp"]), int(found["str"])],
	]
	var box := Rect2(mp.x + 14, mp.y + 14, 260, 62)
	box.position.x = min(box.position.x, W - 270)
	box.position.y = min(box.position.y, H - 70)
	draw_rect(box, Color(0, 0, 0, 0.8))
	for i in lines.size():
		draw_string(font, box.position + Vector2(8, 18 + i * 18), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)

const NAMES_OWNER := ["neutre", "bleu", "rouge", "jaune"]
