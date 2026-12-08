extends RefCounted

const MAX_STEP_HEIGHT := 0.32
const PLAYER_RADIUS := 0.34
const VISUAL_STEP_SPEED := 4.8

var visual_offset := 0.0

func smooth_visual_step(height: float, delta: float) -> float:
	visual_offset -= height
	visual_offset = move_toward(visual_offset, 0.0, VISUAL_STEP_SPEED * delta)
	return visual_offset

static func try_step_up(player: CharacterBody3D, motion: Vector3) -> float:
	if motion.length_squared() < 0.000001:
		return 0.0
	var probe_motion := motion.normalized() * (PLAYER_RADIUS + 0.015)
	var origin := player.global_transform
	var raised := origin.translated(Vector3.UP * MAX_STEP_HEIGHT)
	if player.test_move(origin, Vector3.UP * MAX_STEP_HEIGHT):
		return 0.0
	if player.test_move(raised, probe_motion):
		return 0.0
	var ray_start := raised.origin + probe_motion
	var ray_query := PhysicsRayQueryParameters3D.create(ray_start, ray_start + Vector3.DOWN * (MAX_STEP_HEIGHT + 0.05), player.collision_mask, [player.get_rid()])
	var ground := player.get_world_3d().direct_space_state.intersect_ray(ray_query)
	if ground.is_empty() or ground.normal.dot(Vector3.UP) < cos(player.floor_max_angle):
		return 0.0
	var down_result := KinematicCollision3D.new()
	if not player.test_move(raised.translated(probe_motion), Vector3.DOWN * (MAX_STEP_HEIGHT + 0.05), down_result):
		return 0.0
	var step_motion := Vector3.UP * MAX_STEP_HEIGHT + motion + down_result.get_travel()
	if step_motion.y <= 0.01 or step_motion.y > MAX_STEP_HEIGHT:
		return 0.0
	player.global_position += step_motion
	player.apply_floor_snap()
	return step_motion.y
