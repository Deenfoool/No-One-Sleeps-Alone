extends RefCounted
## Low, nearly frontal perspective matching the approved cutaway reference.
## Simulation remains on its original XZ plane until the Blender house is integrated.
const DEFAULT_POSITION := Vector3(-2.8,3.0,17.4)
const DEFAULT_TARGET := Vector3(0,0.8,0)
const DEFAULT_FOV := 30.0
const MIN_FOV := 24.0
const MAX_FOV := 46.0

static func reset(camera: Camera3D) -> void:
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.position = DEFAULT_POSITION
	camera.look_at(DEFAULT_TARGET)
	camera.fov = DEFAULT_FOV

static func compatible_rotation(rotation: Vector3) -> bool:
	return absf(rotation.x - (-atan2(2.2,Vector2(2.8,17.4).length()))) < deg_to_rad(2.0) and absf(rotation.z) < deg_to_rad(1.0)

static func pan(camera: Camera3D,direction: Vector2,delta: float) -> void:
	if direction.is_zero_approx(): return
	var axes := camera.transform.basis
	var movement := direction.normalized()
	camera.position += (axes.x*movement.x+axes.y*movement.y)*delta*4.0
	camera.position.x = clampf(camera.position.x,DEFAULT_POSITION.x-6.0,DEFAULT_POSITION.x+6.0)
	camera.position.y = clampf(camera.position.y,1.5,5.5)
	camera.position.z = clampf(camera.position.z,DEFAULT_POSITION.z-5.0,DEFAULT_POSITION.z+5.0)

static func focus(camera: Camera3D,target: Vector3) -> void:
	var offset := DEFAULT_POSITION-DEFAULT_TARGET
	camera.position = target+offset
	camera.look_at(target)

static func zoom(camera: Camera3D,direction: int) -> void:
	camera.fov = clampf(camera.fov+float(direction)*2.0,MIN_FOV,MAX_FOV)
