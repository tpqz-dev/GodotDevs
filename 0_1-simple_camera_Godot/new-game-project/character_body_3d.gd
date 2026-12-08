extends CharacterBody3D

const SPEED = 5.0
const JUMP_VELOCITY = 4.5
@onready var camera_pivot: Node3D = $Camera_pivot

@export var mouse_sensitivity : float =  0.002
@export var min_pitch : float = -80.0
@export var max_pitch : float = 80.0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
func _unhandled_input(event):
	# Si l'utilisateur appuie sur Échap, on relâche la souris
	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			
	# Si la souris bouge et qu'elle est capturée
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		# 1. Rotation horizontale (Gauche/Droite) appliquée au corps du personnage
		rotate_y(-event.relative.x * mouse_sensitivity)
		
		# 2. Rotation verticale (Haut/Bas) appliquée uniquement au pivot de la caméra
		camera_pivot.rotate_x(-event.relative.y * mouse_sensitivity)
		
		# On limite la rotation verticale pour éviter que la caméra ne se retourne complètement
		camera_pivot.rotation.x = clamp(
			camera_pivot.rotation.x, 
			deg_to_rad(min_pitch), 
			deg_to_rad(max_pitch)
		)
func _physics_process(delta: float) -> void:
	# Add the gravity.
	#if not is_on_floor():
		#velocity += get_gravity() * delta

	# Handle jump.
	#if Input.is_action_just_pressed("ui_accept") and is_on_floor():
		#velocity.y = JUMP_VELOCITY

	# Get the input direction and handle the movement/deceleration.
	# As good practice, you should replace UI actions with custom gameplay actions.
	var input_dir := Input.get_vector("left_move", "right_move", "forward_move", "backward_move")
	# move head with mouse 
	var vectorCamera = - camera_pivot.global_transform.basis.z 
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if direction:
		velocity.x = (direction.x) * SPEED
		velocity.z = (direction.z ) * SPEED
		
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.y = move_toward(velocity.y, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	move_and_slide()
