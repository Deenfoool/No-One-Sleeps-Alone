extends SceneTree

const Lighting=preload("res://scripts/house/cottage_lighting.gd")
const Camera=preload("res://scripts/ui/reference_house_camera.gd")
const Atmosphere=preload("res://scripts/house/winter_atmosphere.gd")
var failures:=0
func check(ok:bool,label:String)->void:
	if not ok:
		failures+=1
		push_error(label)

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var stage:=Node3D.new()
	root.add_child(stage)
	var room:=Node3D.new()
	stage.add_child(room)
	var rig:=Lighting.new()
	rig.build(stage,room)
	check(rig.bulbs.size()==7,"one fixture per room and level")
	check(Lighting.daylight(0)==0 and Lighting.daylight(720)==1,"noon and midnight")
	check(is_equal_approx(Lighting.daylight(480),.5) and is_equal_approx(Lighting.daylight(1020),.5),"twilight")
	check(Lighting.daylight(480)==Lighting.daylight(1920),"repeatable day")
	rig.update(0,1)
	var dark:=rig.environment.ambient_light_energy
	var lamp:=rig.bulbs[1].light_energy
	rig.update(0,.5)
	check(is_equal_approx(rig.bulbs[1].light_energy,lamp*.5),"brownout")
	rig.update(0,0)
	check(rig.bulbs.all(func(b):return not b.visible),"no electric light without supply")
	rig.update(720,1)
	check(rig.bulbs[0].visible and rig.environment.ambient_light_energy>dark,"daylight and restored grid")
	var clear:=Atmosphere.sample(720,{"cloud":0,"snowfall":0,"wind":0})
	var storm:=Atmosphere.sample(720,{"cloud":1,"snowfall":1,"wind":1})
	check(storm["key"]<clear["key"] and storm["fog"]>clear["fog"],"blizzard reduces light and increases haze")
	rig.update(720,1,{"cloud":1,"snowfall":1,"wind":1},{1:0.0})
	check(not rig.bulbs[1].visible and rig.bulbs[0].visible,"individual light supply")
	check(rig.environment.fog_density>0,"weather drives cottage haze")
	var fx:=Atmosphere.new()
	fx.build_snow(stage,Vector3.ZERO,10,-8,-4,2,8)
	check(fx.snow.size()==3,"bounded exterior emitters")
	fx.update(0,{"snowfall":1,"wind":.9},true,4)
	check(fx.snow[0].emitting and fx.snow[0].speed_scale==0,"paused snow")
	fx.update(0,{"snowfall":0},false,1)
	check(not fx.snow[0].emitting,"clear skies stop emission")
	check(Camera.overview_fov(4.0/3)>Camera.overview_fov(16.0/9),"narrow display fits house")
	check(Camera.overview_fov(.4)<=Camera.MAX_FOV,"zoom limits")
	var view:=SubViewport.new()
	root.add_child(view)
	view.size=Vector2i(1920,1080)
	var camera:=Camera3D.new()
	view.add_child(camera)
	Camera.reset(camera)
	for point in [Vector3(-10,.6,1.55),Vector3(8,.6,2.3),Vector3(-7.8,-1.65,2.35),Vector3(.1,6.65,2.2)]:
		var pixel:=camera.unproject_position(point)
		check(pixel.x>0 and pixel.x<1920 and pixel.y>=0 and pixel.y<848,"visible above HUD "+str(pixel))
	stage.free()
	view.free()
	print("Cottage lighting tests failures=",failures)
	quit(1 if failures else 0)
