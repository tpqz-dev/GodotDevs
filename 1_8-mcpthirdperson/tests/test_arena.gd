extends RefCounted

static func prepare(game: Node3D) -> void:
	var arena: MeshInstance3D = game.get_node("Arena")
	arena.basis = Basis.from_scale(arena.scale)
	for child in game.get_children():
		if child is MeshInstance3D and child != arena:
			for body in child.find_children("*", "StaticBody3D", true, false):
				body.collision_layer = 0

static func floor_height(game: Node3D) -> float:
	var arena: MeshInstance3D = game.get_node("Arena")
	var bounds := arena.get_aabb()
	return arena.to_global(bounds.position + Vector3(bounds.size.x * 0.5, bounds.size.y, bounds.size.z * 0.5)).y
