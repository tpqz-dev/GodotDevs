extends Node3D

const MAX_PICKUPS := 8
const RESPAWN_INTERVAL := 20.0
const PICKUP_DISTANCE := 1.4
const PICKUP_RADIUS := 0.35

var game: Node3D
var networked := false
var timer := 0.0
var spawner: MultiplayerSpawner
var items: Node3D
var initial_fill := true
var markers: Array[Marker3D] = []

func setup(owner_game: Node3D, is_networked: bool) -> void:
	game = owner_game
	networked = is_networked
	name = "HealthPickups"
	items = Node3D.new()
	items.name = "Items"
	add_child(items)
	var marker_root := game.get_node_or_null("LifeMarkers")
	if marker_root == null:
		push_error("Le groupe LifeMarkers est absent de la scène.")
		set_physics_process(false)
		return
	for marker in marker_root.get_children():
		if not marker is Marker3D or not str(marker.name).begins_with("Life"):
			push_error("LifeMarkers ne doit contenir que des Marker3D nommés Life.")
			set_physics_process(false)
			return
		markers.append(marker)
	if markers.size() != MAX_PICKUPS:
		push_error("LifeMarkers doit contenir exactement %d marqueurs." % MAX_PICKUPS)
		set_physics_process(false)
		return
	if networked:
		spawner = MultiplayerSpawner.new()
		spawner.name = "Spawner"
		spawner.spawn_path = NodePath("../Items")
		spawner.spawn_function = _create_pickup
		add_child(spawner)

func _physics_process(delta: float) -> void:
	if networked and (not multiplayer.has_multiplayer_peer() or not multiplayer.is_server() or not game.spawned or game.network.match_finished or game.network.returning_to_lobby):
		return
	timer -= delta
	if timer <= 0.0 and items.get_child_count() < MAX_PICKUPS:
		if _spawn_pickup():
			if initial_fill and items.get_child_count() >= MAX_PICKUPS:
				initial_fill = false
			timer = 0.0 if initial_fill else RESPAWN_INTERVAL
		else:
			timer = 2.0
	for pickup in items.get_children():
		var characters: Array = game.players_node.get_children() if networked else [game.player]
		for character in characters:
			if not is_instance_valid(character):
				continue
			if character.global_position.distance_to(pickup.global_position) > PICKUP_DISTANCE:
				continue
			var healed: bool = character.heal_one() if networked else game.heal_one()
			if healed:
				pickup.queue_free()
				timer = RESPAWN_INTERVAL
				break

func _spawn_pickup() -> bool:
	for marker in markers:
		var occupied := false
		for pickup in items.get_children():
			if pickup.get_meta("marker_name") == marker.name:
				occupied = true
				break
		if occupied:
			continue
		var data := {"position": to_local(marker.global_position), "marker_name": str(marker.name)}
		if networked:
			spawner.spawn(data)
		else:
			items.add_child(_create_pickup(data))
		return true
	push_warning("Aucun marqueur Life libre pour une sphère de soin.")
	return false

func _create_pickup(data: Variant) -> Node:
	var pickup := Node3D.new()
	pickup.position = data.position
	pickup.set_meta("marker_name", StringName(data.marker_name))
	var mesh := SphereMesh.new()
	mesh.radius = PICKUP_RADIUS
	mesh.height = PICKUP_RADIUS * 2.0
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("e32929")
	material.emission_enabled = true
	material.emission = Color("c41616")
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	pickup.add_child(visual)
	return pickup
