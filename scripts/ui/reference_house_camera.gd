extends RefCounted
## Low off-centre cutaway perspective; the owner's current single-storey house stays intact.
const VERSION:=3
const TARGET:=Vector3(-1,.88,-.5)
const OFFSET:=Vector3(-4.1,1.07,22)
const FOV:=32.5
const MIN_FOV:=16.0
const MAX_FOV:=46.0
static func overview_fov(aspect:float)->float:
	var fit:=maxf(1.0,(16.0/9.0)/maxf(aspect,.1))
	return minf(MAX_FOV,rad_to_deg(2.0*atan(tan(deg_to_rad(FOV)*.5)*fit)))

static func reset(camera:Camera3D)->void:
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE;camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.position=TARGET+OFFSET;camera.look_at(TARGET);camera.fov=overview_fov(camera.get_viewport().get_visible_rect().size.aspect())
static func focus_position(feet:Vector3)->Vector3:
	return feet+Vector3.UP*.62+OFFSET.normalized()*10.8

static func focus(camera:Camera3D,feet:Vector3)->void:
	var target:=feet+Vector3.UP*.62
	camera.position=focus_position(feet);camera.look_at(target);camera.fov=FOV
static func zoom(camera:Camera3D,direction:int)->void:
	camera.fov=clampf(camera.fov+direction*2.0,MIN_FOV,MAX_FOV)
