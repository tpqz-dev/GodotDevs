extends RefCounted

static func at_marker(game: Node3D, pickup: Node3D) -> bool:
	var marker_name: StringName = pickup.get_meta("marker_name")
	var marker := game.get_node_or_null(NodePath("LifeMarkers/" + str(marker_name))) as Marker3D
	return marker != null and pickup.global_position.distance_to(marker.global_position) < 0.001

static func on_arena(game: Node3D, pickup: Node3D) -> bool:
	var arena: MeshInstance3D = game.get_node("Arena")
	var origin := pickup.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.1, origin + Vector3.DOWN * 1.0, 1)
	var hit := game.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not arena.is_ancestor_of(hit.collider):
		return false
	var separation: Vector3 = origin - hit.position
	if absf(separation.dot(hit.normal) - 0.35) >= 0.015 or hit.normal.y < 0.9:
		return false
	var sphere := SphereShape3D.new()
	sphere.radius = 0.35
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform.origin = origin
	query.collision_mask = 1
	query.exclude = [hit.rid]
	return game.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
