extends Node3D
# Jeu de conquête inspiré de Powermonger en 3D : original, tout est généré par code.
# La simulation reste en coordonnées plates (0..W, 0..H) ; 10 unités = 1 mètre du monde 3D.

const W := 1152.0
const H := 648.0
const S := 10.0
const SPEED := 90.0
const CELL := 16.0
const COLS := 73
const ROWS := 42
const COLORS := [Color(0.8, 0.8, 0.75), Color(0.2, 0.5, 1.0), Color(0.9, 0.25, 0.2), Color(0.95, 0.75, 0.1)]
const FIRST_NAMES := ["Jean", "Pierre", "Luc", "Marc", "Hugues", "Gaspard", "Thibault", "Arnaud", "Mathieu", "Étienne", "Baptiste", "Clément", "Odon", "Guilhem", "Raoul", "Simon"]
const LAST_NAMES := ["Dupont", "Martin", "Lefèvre", "Moreau", "Fournier", "Garnier", "Roux", "Faure", "Bonnet", "Chevalier", "Lambert", "Masson", "Perrin", "Marchand", "Colin", "Girard"]
const JOBS := ["marchand", "paysan", "pêcheur", "cordonnier", "forgeron"]
const JOB_COLORS := [Color(0.9, 0.8, 0.2), Color(0.5, 0.33, 0.15), Color(0.3, 0.8, 0.9), Color(0.7, 0.4, 0.8), Color(0.55, 0.55, 0.6)]
const NAMES_OWNER := ["neutre", "bleu", "rouge", "jaune"]
const BUTTONS := ["Recruter", "Attaquer", "Pause", "Rejouer", "1 : 25 %", "2 : 50 %", "3 : 100 %"]

var villages: Array = []
var armies: Array = []
var rng := RandomNumberGenerator.new()
var tick_t := 0.0
var sec_t := 0.0
var paused := false
var recruit_order := true
var intensity := 0.5
var flash_btn := -1
var flash_t := 0.0
var over := false
var msg := ""
var msg_t := 0.0
var sculpt := false
var brush_r := 60.0
var falloff := 0.5
var heights := PackedFloat32Array()
var base_h := PackedFloat32Array()
var terrain_dirty := true

var cam: Camera3D
var terrain_mi: MeshInstance3D
var brush_mi: MeshInstance3D
var people: Node3D
var dead: Node3D
var ghosts: Array = []
var corpse_mat: StandardMaterial3D
var ghost_mat: StandardMaterial3D
var props: Node3D
var cam_target := Vector2(576.0, 324.0)
var cam_yaw := 0.0
var cam_dist := 60.0
var cam_pitch := deg_to_rad(52.0)
var army_mats: Array = []
var job_mats: Array = []
var wall_mat: StandardMaterial3D
var person_mesh := BoxMesh.new()

func mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m

func _ready() -> void:
	rng.seed = 42
	heights.resize(COLS * ROWS)
	base_h.resize(COLS * ROWS)
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.004
	for cy in ROWS:
		for cx in COLS:
			base_h[cy * COLS + cx] = (noise.get_noise_2d(cx * CELL, cy * CELL) + 1.0) * 1.5
	for c in COLORS:
		army_mats.append(mat(c))
	for c in JOB_COLORS:
		job_mats.append(mat(c))
	wall_mat = mat(Color(0.85, 0.75, 0.55))
	person_mesh.size = Vector3(1.0, 1.4, 1.0)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.75, 0.95)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(600, 600)
	sea.mesh = pm
	sea.material_override = mat(Color(0.15, 0.35, 0.65))
	sea.position = Vector3(W / S / 2.0, -3.6, H / S / 2.0)
	add_child(sea)
	terrain_mi = MeshInstance3D.new()
	var tm := StandardMaterial3D.new()
	tm.vertex_color_use_as_albedo = true
	terrain_mi.material_override = tm
	add_child(terrain_mi)
	props = Node3D.new()
	add_child(props)
	people = Node3D.new()
	add_child(people)
	dead = Node3D.new()
	add_child(dead)
	corpse_mat = mat(Color(0.25, 0.22, 0.22))
	ghost_mat = mat(Color(1, 1, 1))
	ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	brush_mi = MeshInstance3D.new()
	brush_mi.mesh = ImmediateMesh.new()
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.vertex_color_use_as_albedo = true
	bm.no_depth_test = true
	brush_mi.material_override = bm
	brush_mi.extra_cull_margin = 1000.0
	add_child(brush_mi)
	cam = Camera3D.new()
	cam.far = 1500.0
	add_child(cam)
	var layer := CanvasLayer.new()
	var hud := Node2D.new()
	hud.set_script(load("res://hud.gd"))
	hud.set("g", self)
	layer.add_child(hud)
	add_child(layer)
	new_game()

func vsize() -> Vector2:
	return get_viewport().get_visible_rect().size

func ground_y(p: Vector2) -> float:
	var fx: float = clampf(p.x / CELL, 0.0, COLS - 1.001)
	var fy: float = clampf(p.y / CELL, 0.0, ROWS - 1.001)
	var x0: int = int(fx)
	var y0: int = int(fy)
	var tx: float = fx - x0
	var ty: float = fy - y0
	var h00: float = vertex_h(x0, y0)
	var h10: float = vertex_h(x0 + 1, y0)
	var h01: float = vertex_h(x0, y0 + 1)
	var h11: float = vertex_h(x0 + 1, y0 + 1)
	return lerpf(lerpf(h00, h10, tx), lerpf(h01, h11, tx), ty)

func vertex_h(cx: int, cy: int) -> float:
	var i: int = cy * COLS + cx
	return base_h[i] + heights[i] * 3.0

func world_pos(p: Vector2, lift: float = 0.0) -> Vector3:
	return Vector3(p.x / S, ground_y(p) + lift, p.y / S)

func height_color(h: float) -> Color:
	if h < 0.2:
		return Color(0.76, 0.7, 0.5)
	if h < 2.4:
		return Color(0.3, 0.55, 0.25)
	if h < 4.2:
		return Color(0.42, 0.5, 0.28)
	return Color(0.55, 0.5, 0.45)

func build_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cy in ROWS - 1:
		for cx in COLS - 1:
			var pts: Array = []
			for o in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var x: int = cx + o.x
				var y: int = cy + o.y
				pts.append(Vector3(x * CELL / S, vertex_h(x, y), y * CELL / S))
			for t in [[0, 1, 2], [1, 3, 2]]:
				for k in t:
					var v: Vector3 = pts[k]
					st.set_color(height_color(v.y))
					st.add_vertex(v)
	st.generate_normals()
	terrain_mi.mesh = st.commit()
	terrain_dirty = false

func paint(pos: Vector2, dir: float) -> void:
	var inner: float = brush_r * (1.0 - falloff)
	for cy in ROWS:
		for cx in COLS:
			var d: float = Vector2(cx * CELL, cy * CELL).distance_to(pos)
			if d > brush_r:
				continue
			var k := 1.0
			if d > inner:
				k = 1.0 - (d - inner) / maxf(brush_r - inner, 0.001)
			var i: int = cy * COLS + cx
			heights[i] = clampf(heights[i] + dir * 0.08 * k, -1.0, 1.0)
	terrain_dirty = true

func pick_ground(s: Vector2) -> Variant:
	var o: Vector3 = cam.project_ray_origin(s)
	var d: Vector3 = cam.project_ray_normal(s)
	var t := 0.0
	while t < 500.0:
		var p: Vector3 = o + d * t
		if p.x >= 0.0 and p.x <= W / S and p.z >= 0.0 and p.z <= H / S:
			if p.y <= ground_y(Vector2(p.x * S, p.z * S)):
				return Vector2(p.x * S, p.z * S)
		t += 0.5
	return null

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

func make_village_node(owner: int) -> Dictionary:
	var root := Node3D.new()
	var house := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(2.8, 1.6, 1.8)
	house.mesh = bx
	house.material_override = wall_mat
	house.position.y = 0.8
	root.add_child(house)
	var roof := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 2.2
	cone.height = 1.5
	cone.radial_segments = 4
	roof.mesh = cone
	roof.rotation.y = PI / 4.0
	roof.position.y = 2.3
	roof.material_override = army_mats[owner]
	root.add_child(roof)
	props.add_child(root)
	return {"root": root, "roof": roof}

func make_leader_node(owner: int) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.6
	cap.height = 2.0
	body.mesh = cap
	body.material_override = army_mats[owner]
	body.position.y = 1.0
	root.add_child(body)
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.06
	cyl.bottom_radius = 0.06
	cyl.height = 3.0
	pole.mesh = cyl
	pole.material_override = mat(Color(0.1, 0.1, 0.1))
	pole.position.y = 2.5
	root.add_child(pole)
	var flag := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(1.2, 0.7, 0.05)
	flag.mesh = fb
	flag.material_override = army_mats[owner]
	flag.position = Vector3(0.6, 3.7, 0)
	root.add_child(flag)
	props.add_child(root)
	return root

func new_game() -> void:
	rng.seed = 42
	villages.clear()
	armies.clear()
	for n in props.get_children():
		n.queue_free()
	for n in people.get_children():
		n.queue_free()
	for n in dead.get_children():
		n.queue_free()
	ghosts.clear()
	heights.fill(0.0)
	terrain_dirty = true
	over = false
	paused = false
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
			var vn: Dictionary = make_village_node(0)
			villages.append({"pos": p, "vil": folk, "food": rng.randf_range(10, 40), "owner": 0, "root": vn["root"], "roof": vn["roof"]})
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
			squad[squad.size() - 1]["home"] = idx
		squad[0]["hp"] += 25.0
		squad[0]["maxhp"] += 25.0
		squad[0]["str"] += 4.0
		armies.append({"pos": apos, "dest": villages[idx]["pos"], "target": -1, "at": -1, "chase": -1, "levied": -1, "quota": 0, "sq": squad, "food": 40.0, "owner": o, "wait": 0.0, "chief": squad[0], "node": make_leader_node(o)})
	cam_target = armies[0]["pos"]
	set_msg("Cliquez sur le terrain 3D pour déplacer votre armée. Flèches : caméra, Q/E : tourner, molette : zoom, F : centrer.")

func pop(v: Dictionary) -> int:
	return v["vil"].size()

func men(a: Dictionary) -> int:
	return a["sq"].size()

func set_msg(t: String) -> void:
	msg = t
	msg_t = 6.0

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		for i in BUTTONS.size():
			if button_rect(i).has_point(e.position):
				press_button(i)
				get_viewport().set_input_as_handled()
				return
	if e is InputEventMouseButton and e.pressed and (e.button_index == MOUSE_BUTTON_WHEEL_UP or e.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		var st: float = 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
		if sculpt and Input.is_key_pressed(KEY_I):
			falloff = clampf(falloff + st * 0.05, 0.0, 1.0)
		elif sculpt:
			brush_r = clampf(brush_r + st * 5.0, 10.0, 200.0)
		else:
			cam_dist = clampf(cam_dist - st * 4.0, 15.0, 140.0)
		return
	if e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0:
		var k: float = cam_dist * 0.0237
		var fwd := Vector2(-sin(cam_yaw), -cos(cam_yaw))
		var right := Vector2(cos(cam_yaw), -sin(cam_yaw))
		cam_target += -right * e.relative.x * k + fwd * e.relative.y * k / sin(cam_pitch)
		cam_target = Vector2(clampf(cam_target.x, 0.0, W), clampf(cam_target.y, 0.0, H))
		return
	if sculpt and e is InputEventMouseMotion and (e.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var hp: Variant = pick_ground(e.position)
		if hp != null:
			paint(hp, -1.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		return
	if e is InputEventKey and e.pressed:
		if e.keycode == KEY_B:
			sculpt = not sculpt
			set_msg("Sculpture du terrain : clic = relever, Maj+clic = creuser, I+molette = falloff, molette = taille." if sculpt else "Sculpture désactivée.")
		elif e.keycode == KEY_I:
			if sculpt:
				falloff = 0.0 if falloff >= 0.99 else minf(falloff + 0.25, 1.0)
				set_msg("Falloff : %d %%" % int(falloff * 100.0))
		elif e.keycode == KEY_F:
			cam_target = armies[0]["pos"]
		elif e.keycode == KEY_SPACE and not over:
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
		if sculpt:
			var hp2: Variant = pick_ground(e.position)
			if hp2 != null:
				paint(hp2, -1.0 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
			return
		if over or paused:
			return
		var a: Dictionary = armies[0]
		if men(a) <= 0:
			return
		var sp: Vector2 = e.position
		a["at"] = -1
		a["chase"] = -1
		for i in range(1, armies.size()):
			if men(armies[i]) <= 0:
				continue
			var w: Vector3 = world_pos(armies[i]["pos"], 1.5)
			if not cam.is_position_behind(w) and cam.unproject_position(w).distance_to(sp) < 28.0:
				a["chase"] = i
				a["target"] = -1
				a["dest"] = armies[i]["pos"]
				set_msg("Votre armée poursuit l'ennemi pour l'attaquer !")
				return
		var hit: Variant = pick_ground(sp)
		if hit == null:
			return
		var p: Vector2 = hit
		var best := -1
		for i in villages.size():
			if villages[i]["pos"].distance_to(p) < 30.0:
				best = i
		if best >= 0:
			a["target"] = best
			a["dest"] = villages[best]["pos"]
		else:
			a["target"] = -1
			a["dest"] = p

func update_camera(delta: float) -> void:
	if Input.is_key_pressed(KEY_Q):
		cam_yaw -= delta * 1.5
	if Input.is_key_pressed(KEY_E):
		cam_yaw += delta * 1.5
	if Input.is_key_pressed(KEY_PAGEUP):
		cam_dist = maxf(15.0, cam_dist - delta * 40.0)
	if Input.is_key_pressed(KEY_PAGEDOWN):
		cam_dist = minf(140.0, cam_dist + delta * 40.0)
	var fwd := Vector2(-sin(cam_yaw), -cos(cam_yaw))
	var right := Vector2(cos(cam_yaw), -sin(cam_yaw))
	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_UP):
		mv += fwd
	if Input.is_key_pressed(KEY_DOWN):
		mv -= fwd
	if Input.is_key_pressed(KEY_RIGHT):
		mv += right
	if Input.is_key_pressed(KEY_LEFT):
		mv -= right
	cam_target += mv * delta * cam_dist * 12.0
	cam_target = Vector2(clampf(cam_target.x, 0.0, W), clampf(cam_target.y, 0.0, H))
	var t3: Vector3 = world_pos(cam_target)
	var off := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), cos(cam_yaw) * cos(cam_pitch)) * cam_dist
	cam.position = t3 + off
	cam.look_at(t3, Vector3.UP)

func person_node(p: Dictionary) -> MeshInstance3D:
	var n = p.get("node")
	if n == null or not is_instance_valid(n):
		var mi := MeshInstance3D.new()
		mi.mesh = person_mesh
		people.add_child(mi)
		p["node"] = mi
		n = mi
	return n

func sync_entities() -> void:
	var seen: Dictionary = {}
	for v in villages:
		var vr: Node3D = v["root"]
		vr.position = world_pos(v["pos"])
		var roof: MeshInstance3D = v["roof"]
		roof.material_override = army_mats[v["owner"]]
		for m in v["vil"]:
			var n: MeshInstance3D = person_node(m)
			n.position = world_pos(m["pos"], 0.5)
			n.scale = Vector3.ONE * 0.55
			n.material_override = job_mats[m["job"]]
			seen[n.get_instance_id()] = true
	for a in armies:
		var ln: Node3D = a["node"]
		ln.visible = men(a) > 0
		if men(a) > 0:
			ln.position = world_pos(a["sq"][0]["pos"])
		for i in range(1, men(a)):
			var s: Dictionary = a["sq"][i]
			var n2: MeshInstance3D = person_node(s)
			n2.position = world_pos(s["pos"], 0.5)
			n2.scale = Vector3.ONE * 0.75
			n2.material_override = army_mats[a["owner"]]
			seen[n2.get_instance_id()] = true
	for c in people.get_children():
		if not seen.has(c.get_instance_id()):
			c.queue_free()

func ring(im: ImmediateMesh, c: Vector2, r: float, col: Color) -> void:
	im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 65:
		var ang: float = i * TAU / 64.0
		var q: Vector2 = c + Vector2(cos(ang), sin(ang)) * r
		im.surface_set_color(col)
		im.surface_add_vertex(world_pos(q, 0.25))
	im.surface_end()

func update_brush() -> void:
	var im: ImmediateMesh = brush_mi.mesh
	im.clear_surfaces()
	if not sculpt:
		return
	var hit: Variant = pick_ground(get_viewport().get_mouse_position())
	if hit == null:
		return
	var c: Vector2 = hit
	ring(im, c, brush_r, Color.WHITE)
	ring(im, c, maxf(brush_r * (1.0 - falloff), 1.0), Color(1.0, 0.9, 0.1))

func _process(delta: float) -> void:
	msg_t = max(0.0, msg_t - delta)
	if not paused and not over:
		step(delta)
	update_camera(delta)
	if terrain_dirty:
		build_terrain()
	sync_entities()
	update_brush()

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
		if d.length() > 1.0:
			a["pos"] += d.normalized() * min(SPEED * delta, d.length())
		if d.length() <= 4.0 and a["target"] >= 0 and a["at"] < 0:
			a["at"] = a["target"]
	update_ghosts(delta)
	tick_t += delta
	flash_t = maxf(flash_t - delta, 0.0)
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
			if x["owner"] != y["owner"] and men(x) > 0 and men(y) > 0 and x["pos"].distance_to(y["pos"]) < 10.0:
				pair_up(x["sq"], y["sq"])
	for a in armies:
		if men(a) <= 0 or a["at"] < 0:
			continue
		var v: Dictionary = villages[a["at"]]
		var neutral_ok: bool = v["owner"] == 0 and (a["owner"] != 1 or recruit_order)
		var friendly: bool = v["owner"] == a["owner"] or neutral_ok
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
		var dist_d: float = a["dest"].distance_to(a["pos"])
		var was: bool = a.get("mv", false)
		var moving: bool = dist_d > 1.5 if was else dist_d > 8.0
		a["mv"] = moving
		var dir: Vector2 = (a["dest"] - a["pos"]).normalized()
		var side: Vector2 = dir.orthogonal()
		for i in sq.size():
			if sq[i]["foe"] != null:
				approach(sq[i], delta * 1.5)
				continue
			var goal: Vector2
			if i == 0:
				goal = a["pos"]
			elif moving:
				var row: int = (i - 1) / 5
				var col: int = (i - 1) % 5
				goal = a["pos"] - dir * (18.0 + row * 11.0) + side * (col - 2) * 11.0
			else:
				var k: int = i - 1
				var rg: int = k / 20
				var in_ring: int = mini(20, sq.size() - 1 - rg * 20)
				var r: float = 26.0 + rg * 16.0
				goal = a["pos"] + Vector2.from_angle((k % 20) * TAU / in_ring + rg * 0.3) * r
			var d: Vector2 = goal - sq[i]["pos"]
			if d.length() > 1.5:
				sq[i]["pos"] += d.normalized() * min((SPEED * 1.1) * delta, d.length())

func power(a: Dictionary) -> float:
	var t := 0.0
	for p in a["sq"]:
		t += p["str"] * (0.5 + 0.5 * p["hp"] / p["maxhp"])
	return t

func go_village(a: Dictionary, i: int) -> void:
	a["target"] = i
	a["dest"] = villages[i]["pos"]
	a["at"] = -1
	a["chase"] = -1

func ai_think(a: Dictionary, delta: float) -> void:
	var mine: float = power(a)
	var ft: float = a.get("flee_t", 0.0)
	if ft > 0.0:
		a["flee_t"] = ft - delta
		if a["dest"].distance_to(a["pos"]) > 4.0:
			return
	# 1. Fuir si un ennemi proche est trop fort
	var danger: Dictionary = {}
	var dd := 1e9
	for o in armies:
		if o["owner"] == a["owner"] or men(o) <= 0:
			continue
		var dist: float = o["pos"].distance_to(a["pos"])
		if dist < 200.0 and power(o) > mine * 1.3 and dist < dd:
			dd = dist
			danger = o
	if not danger.is_empty():
		var away: Vector2 = (a["pos"] - danger["pos"]).normalized()
		if away == Vector2.ZERO:
			away = Vector2.RIGHT
		var fp: Vector2 = a["pos"] + away * 160.0
		a["dest"] = Vector2(clampf(fp.x, 20.0, W - 20.0), clampf(fp.y, 50.0, H - 50.0))
		a["target"] = -1
		a["at"] = -1
		a["chase"] = -1
		a["flee_t"] = 4.0
		return
	if a["chase"] >= 0:
		return
	var here: int = a["at"]
	if here >= 0 and (villages[here]["owner"] == a["owner"] or villages[here]["owner"] == 0):
		a["wait"] += delta
		if a["wait"] < (6.0 if villages[here]["owner"] == a["owner"] else 1.5):
			return
	elif a["target"] >= 0 and here < 0:
		return
	elif here >= 0:
		return
	a["wait"] = 0.0
	# 2. Recruter un maximum de soldats dans les villages neutres
	if men(a) < 50:
		var nb := -1
		var ns := 1e9
		for i in villages.size():
			var v: Dictionary = villages[i]
			if v["owner"] != 0 or pop(v) <= 0:
				continue
			var s: float = v["pos"].distance_to(a["pos"]) - pop(v) * 10.0
			if s < ns:
				ns = s
				nb = i
		if nb >= 0:
			go_village(a, nb)
			return
	# 3. Un ennemi faible tout près : l'attaquer
	var weak: int = -1
	var ws := 1e9
	for i in armies.size():
		var o: Dictionary = armies[i]
		if o["owner"] == a["owner"] or men(o) <= 0:
			continue
		var p: float = power(o)
		if p < mine * 0.8 and p < ws:
			ws = p
			weak = i
	if weak >= 0 and armies[weak]["pos"].distance_to(a["pos"]) < 220.0:
		a["chase"] = weak
		a["target"] = -1
		a["at"] = -1
		return
	# 4. Attaquer en priorité les villages moins peuplés que ses troupes
	var best := -1
	var bs := 1e9
	for i in villages.size():
		var v: Dictionary = villages[i]
		if v["owner"] == a["owner"] or v["owner"] == 0 or pop(v) >= men(a):
			continue
		var s: float = v["pos"].distance_to(a["pos"]) + pop(v) * 15.0
		if s < bs:
			bs = s
			best = i
	if best >= 0:
		go_village(a, best)
		return
	# 5. Sinon, l'ennemi le plus faible
	if weak >= 0:
		a["chase"] = weak
		a["target"] = -1
		a["at"] = -1
		return
	for i in villages.size():
		if villages[i]["owner"] == a["owner"]:
			go_village(a, i)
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
			spawn_ghost(list[i])
			list.remove_at(i)

func spawn_ghost(p: Dictionary) -> void:
	var corpse := MeshInstance3D.new()
	corpse.mesh = person_mesh
	corpse.material_override = corpse_mat
	corpse.scale = Vector3(0.7, 0.4, 0.7)
	corpse.position = world_pos(p["pos"], 0.3)
	dead.add_child(corpse)
	var gm := MeshInstance3D.new()
	gm.mesh = person_mesh
	var m: StandardMaterial3D = ghost_mat.duplicate()
	gm.material_override = m
	gm.scale = Vector3.ONE * 0.7
	dead.add_child(gm)
	var info: Dictionary = {}
	for k in ["first", "last", "job", "hp", "maxhp", "str"]:
		info[k] = p[k]
	info["hp"] = 0.0
	ghosts.append({"pos": p["pos"], "age": 0.0, "node": gm, "mat": m, "info": info})

func update_ghosts(delta: float) -> void:
	for i in range(ghosts.size() - 1, -1, -1):
		var g: Dictionary = ghosts[i]
		g["age"] += delta
		var t: float = g["age"] / 10.0
		if t >= 1.0:
			g["node"].queue_free()
			ghosts.remove_at(i)
			continue
		var n: MeshInstance3D = g["node"]
		n.position = world_pos(g["pos"], 0.7 + t * 8.0)
		var m: StandardMaterial3D = g["mat"]
		m.albedo_color = Color(1, 1, 1, 1.0 - maxf(0.0, t - 0.6) / 0.4)

func half_second() -> void:
	for i in armies.size():
		for j in range(i + 1, armies.size()):
			var x: Dictionary = armies[i]
			var y: Dictionary = armies[j]
			if x["owner"] != y["owner"] and men(x) > 0 and men(y) > 0 and x["pos"].distance_to(y["pos"]) < 10.0:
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
		if v["owner"] == a["owner"] or (v["owner"] == 0 and (a["owner"] != 1 or recruit_order)):
			if recruiting and a["levied"] != a["at"]:
				a["levied"] = a["at"]
				var inten: float = intensity if a["owner"] == 1 else (1.0 if v["owner"] == 0 else 0.25)
				var n: int = mini(int(ceil(pop(v) * inten)), 60 - men(a))
				for k in maxi(n, 0):
					var rec: Dictionary = v["vil"].pop_back()
					rec["home"] = a["at"]
					a["sq"].append(rec)
				if a["owner"] == 1:
					if n > 0:
						set_msg("%d villageois recrutés." % n)
					elif men(a) >= 60:
						set_msg("Armée au complet (60 hommes max).")
					else:
						set_msg("Plus aucun villageois à recruter ici.")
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
	rout_defeated()
	if men(armies[0]) <= 0 and not over:
		over = true
		set_msg("Votre armée est anéantie... Appuyez sur R pour rejouer.")

func has_chief(a: Dictionary) -> bool:
	for s in a["sq"]:
		if is_same(s, a["chief"]):
			return true
	return false

func send_home(p: Dictionary) -> void:
	var hv: int = p.get("home", -1)
	if hv < 0 or hv >= villages.size():
		hv = 0
		for i in villages.size():
			if villages[i]["pos"].distance_to(p["pos"]) < villages[hv]["pos"].distance_to(p["pos"]):
				hv = i
	p["foe"] = null
	p["tgt"] = villages[hv]["pos"]
	p["wait"] = 0.0
	villages[hv]["vil"].append(p)

func rout_defeated() -> void:
	for a in armies:
		if men(a) > 0 and not has_chief(a):
			var rest: Array = a["sq"].duplicate()
			a["sq"].clear()
			a["at"] = -1
			a["chase"] = -1
			a["target"] = -1
			for p in rest:
				send_home(p)
			if a["owner"] == 1:
				set_msg("Votre chef est tombé : l'armée se disperse et les survivants rentrent chez eux.")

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
			var di: int = 1 + rng.randi() % (men(a) - 1) if men(a) > 1 else 0
			var dp: Dictionary = a["sq"][di]
			a["sq"].remove_at(di)
			var hv: int = dp.get("home", -1)
			if hv >= 0 and hv < villages.size():
				dp["foe"] = null
				dp["tgt"] = villages[hv]["pos"]
				dp["wait"] = 0.0
				villages[hv]["vil"].append(dp)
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

func button_rect(i: int) -> Rect2:
	return Rect2(vsize().x - 130, 44 + i * 38, 118, 32)

func press_button(i: int) -> void:
	flash_btn = i
	flash_t = 0.2
	if i <= 1 and not armies.is_empty():
		armies[0]["levied"] = -1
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
