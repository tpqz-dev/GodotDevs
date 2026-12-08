extends SceneTree

const TEST_ARENA = preload("res://tests/test_arena.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_test")

func _check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _make_stairs(game: Node3D) -> StaticBody3D:
	var stairs := StaticBody3D.new()
	stairs.position = game.get_node("PlayerSpawn").position + Vector3(0, 0, -20)
	stairs.position.y = TEST_ARENA.floor_height(game)
	for i in range(6):
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.5, float(i + 1) * 0.3, 3.0)
		collision.shape = shape
		collision.position = Vector3(float(i) * 0.5 + 0.25, shape.size.y * 0.5, 0)
		stairs.add_child(collision)
	game.add_child(stairs)
	return stairs

func _test() -> void:
	var game = load("res://Main.tscn").instantiate()
	TEST_ARENA.prepare(game)
	root.add_child(game)
	current_scene = game
	var stairs := _make_stairs(game)
	for sprint in [false, true]:
		game.player.global_position = stairs.global_position + Vector3(-1, 0.02, -1)
		game.player.velocity = Vector3.ZERO
		await create_timer(0.5).timeout
		if sprint:
			Input.action_press("sprint")
		Input.action_press("move_right")
		var previous_model_y: float = game.character_model.global_position.y
		var previous_camera_y: float = game.camera_pivot.global_position.y
		var previous_body_y: float = game.player.global_position.y
		var max_model_step := 0.0
		var max_camera_step := 0.0
		var max_body_step := 0.0
		var saw_jump := false
		for i in range(240):
			await physics_frame
			var body_y: float = game.player.global_position.y
			var model_y: float = game.character_model.global_position.y
			var camera_y: float = game.camera_pivot.global_position.y
			max_body_step = maxf(max_body_step, body_y - previous_body_y)
			max_model_step = maxf(max_model_step, model_y - previous_model_y)
			max_camera_step = maxf(max_camera_step, camera_y - previous_camera_y)
			saw_jump = saw_jump or game.current_animation == "Jump"
			previous_body_y = body_y
			previous_model_y = model_y
			previous_camera_y = camera_y
			if game.player.global_position.x > stairs.global_position.x + 2.5 and body_y > stairs.global_position.y + 1.7:
				break
		Input.action_release("move_right")
		Input.action_release("sprint")
		_check(game.player.global_position.y > stairs.global_position.y + 1.7, "Solo character did not climb the stairs.")
		_check(max_body_step > 0.15, "Test did not encounter a discrete stair step.")
		_check(max_model_step < 0.13 and max_camera_step < 0.13, "Solo stair ascent was not smoothed: body %.3f, model %.3f, camera %.3f." % [max_body_step, max_model_step, max_camera_step])
		_check(not saw_jump, "Solo stair ascent played the jump animation.")
		await create_timer(0.3).timeout
		_check(absf(game.character_model.position.y) < 0.001 and absf(game.camera_pivot.position.y - 1.25) < 0.001, "Solo stair smoothing did not settle.")
		Input.action_press("move_left")
		for i in range(180):
			await physics_frame
			if game.player.global_position.x < stairs.global_position.x - 0.6:
				break
		Input.action_release("move_left")
		_check(game.player.global_position.y < stairs.global_position.y + 0.12, "Solo character did not descend the stairs.")
		await create_timer(0.3).timeout
		var jump_start_y: float = game.player.global_position.y
		Input.action_press("jump")
		var jumped := false
		for i in range(40):
			await physics_frame
			if game.player.global_position.y > jump_start_y + 0.3 and game.current_animation == "Jump":
				jumped = true
				break
		Input.action_release("jump")
		_check(jumped, "Solo jump did not work after descending.")
		await create_timer(1.0).timeout
	game.queue_free()
	await process_frame
	await _test_scene_stairs()
	print("Solo stair checks: %d failures" % failures)
	quit(1 if failures else 0)

func _test_scene_stairs() -> void:
	var game = load("res://Main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.get_node("HealthPickups").set_physics_process(false)
	var stairs: MeshInstance3D = game.get_node("Stairs")
	var start := stairs.global_position + Vector3(3.8, 8.0, 0)
	await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(start, start + Vector3.DOWN * 16.0)
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty(), "Could not find the ground in front of the scene staircase.")
	if hit.is_empty():
		return
	game.player.global_position = hit.position + Vector3.UP * 0.05
	game.player.velocity = Vector3.ZERO
	await create_timer(0.5).timeout
	var start_height: float = game.player.global_position.y
	var previous_model_y: float = game.character_model.global_position.y
	var max_model_step := 0.0
	Input.action_press("move_left")
	for i in range(240):
		await physics_frame
		max_model_step = maxf(max_model_step, game.character_model.global_position.y - previous_model_y)
		previous_model_y = game.character_model.global_position.y
		if game.player.global_position.x < stairs.global_position.x - 2.0:
			break
	Input.action_release("move_left")
	_check(game.player.global_position.y > start_height + 1.5, "Solo character did not climb the scene staircase.")
	_check(max_model_step < 0.13, "Scene staircase ascent was not smoothed: model %.3f." % max_model_step)
