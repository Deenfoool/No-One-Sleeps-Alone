extends RefCounted

const SKY_SHADER=preload("res://scripts/house/winter_sky.gdshader")
const Atmosphere=preload("res://scripts/house/winter_atmosphere.gd")
# Measured centres just below the five shades, cellar and attic wall lights.
const FIXTURES=[
	[Vector3(-8.9,2.61,-.2),1.25,3.3,"ffca8e"],
	[Vector3(-6,2.43,-.7),2.3,4.7,"ffca91"],
	[Vector3(-1.4,2.56,-.75),3.0,5.6,"ffbd7e"],
	[Vector3(4,2.46,-.4),1.75,4.4,"ffbd83"],
	[Vector3(6.9,2.86,.1),1.3,3.6,"ffe2c2"],
	[Vector3(-5.55,-.15,-2.14),.88,3.4,"ffb56f"],
	[Vector3(.35,4.36,-3.04),.82,3.6,"ffb574"]
]
const WINDOWS=[Vector3(-6,2,-3),Vector3(-1,2,-2.3),Vector3(4,2,-2.7),Vector3(6.9,2.3,-1.84)]
var environment:=Environment.new()
var sky_mat:=ShaderMaterial.new()
var fill:=DirectionalLight3D.new()
var key:=DirectionalLight3D.new()
var bulbs:Array[OmniLight3D]=[]
var bounce:Array[OmniLight3D]=[]
var pane:=StandardMaterial3D.new()
var shades:Array[StandardMaterial3D]=[]
var shade_fixtures:Array[int]=[]
var last_minute:=-1
var last_power:=-1.0
var last_weather:Dictionary={}
var last_fixture_power:Dictionary={}
var last_configured:=false

static func daylight(minutes:int)->float:
	var t:=posmod(minutes,1440)
	return smoothstep(450,510,t)*(1.0-smoothstep(990,1050,t))

func build(parent:Node3D,house:Node3D)->void:
	var env:=environment
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.radiance_size=Sky.RADIANCE_SIZE_32
	sky_mat.shader=SKY_SHADER
	env.sky.sky_material=sky_mat
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source=Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=1.15
	env.tonemap_white=4.0
	env.ssao_enabled=true
	env.ssao_radius=.48
	env.ssao_intensity=1.65
	env.ssao_power=1.45
	env.ssao_detail=.72
	env.ssao_light_affect=.43
	env.ssao_sharpness=.87
	env.glow_enabled=true
	env.glow_intensity=.34
	env.glow_bloom=.025
	env.glow_hdr_threshold=1.2
	env.adjustment_enabled=true
	env.adjustment_contrast=1.04
	env.adjustment_saturation=.86
	var ground:=MeshInstance3D.new()
	ground.name="SnowShadowReceiver"
	var surface:=PlaneMesh.new()
	surface.size=Vector2(90,60)
	surface.subdivide_width=320
	surface.subdivide_depth=160
	var material:=ShaderMaterial.new()
	material.shader=preload("res://scripts/house/snow_ground.gdshader")
	surface.material=material
	ground.mesh=surface
	ground.position=Vector3(-1,-.22,-9)
	parent.add_child(ground)
	parent.add_child(fill)
	fill.rotation_degrees=Vector3(-22,-29,0)
	fill.light_cull_mask=2
	fill.light_specular=.18
	parent.add_child(key)
	key.rotation_degrees=Vector3(-32,32,0)
	key.shadow_enabled=true
	key.directional_shadow_max_distance=44
	key.shadow_normal_bias=.55
	key.light_angular_distance=1.2
	for spec in FIXTURES:
		var lamp:=OmniLight3D.new()
		parent.add_child(lamp)
		lamp.position=spec[0]
		lamp.light_color=Color(spec[3])
		lamp.omni_range=spec[2]
		lamp.omni_attenuation=1.38
		lamp.shadow_enabled=true
		lamp.shadow_bias=.045
		lamp.shadow_normal_bias=.45
		lamp.light_size=.045
		bulbs.append(lamp)
	for point in WINDOWS:
		var light:=OmniLight3D.new()
		parent.add_child(light)
		light.position=point
		light.light_specular=0
		light.omni_range=2.7
		light.omni_attenuation=1.15
		light.light_color=Color("accffc")
		bounce.append(light)
	pane.emission_enabled=true
	pane.roughness=1.0
	pane.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh in house.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var m=mesh.get_active_material(i)
			if not m is StandardMaterial3D:continue
			if m.resource_name.begins_with("Cottage_Стекло") and mesh.get_aabb().size.y>.35:
				mesh.set_surface_override_material(i,pane)
			elif m.emission_enabled and (m.resource_name.begins_with("Светильники") or "Bulkhead_Lamp" in m.resource_name):
				var shade:StandardMaterial3D=m.duplicate()
				mesh.set_surface_override_material(i,shade)
				shades.append(shade)
				var nearest:=0
				var distance:=INF
				var center:Vector3=mesh.global_transform*mesh.get_aabb().get_center()
				for index in range(FIXTURES.size()):
					var d:float=center.distance_squared_to(FIXTURES[index][0])
					if d<distance:distance=d;nearest=index
				shade_fixtures.append(nearest)

func update(minutes:int,power:float,weather:Dictionary={},fixture_power:Dictionary={})->void:
	power=clampf(power,0,1)
	var s:=Atmosphere.sample(minutes,weather)
	if last_configured and minutes==last_minute and is_equal_approx(last_power,power) and s==last_weather and fixture_power==last_fixture_power:return
	last_configured=true
	last_minute=minutes
	last_power=power
	last_weather=s
	last_fixture_power=fixture_power.duplicate()
	var day:=float(s["day"])
	var dusk:=float(s["dusk"])
	var cloud:=float(s["cloud"])
	Atmosphere.apply_sky(sky_mat,s)
	Atmosphere.apply_fog(environment,s,true)
	environment.ambient_light_color=Color("94add9").lerp(Color("becfe1"),day)
	environment.ambient_light_energy=lerpf(.24,.48,day)*(1.0-.18*cloud)
	key.light_color=Color("abcaff").lerp(Color("fff1d2"),day).lerp(Color("ffb480"),dusk*.56)
	key.light_energy=lerpf(.19,.61,day)*(1.0-.45*cloud)
	fill.light_energy=.28+.16*power+.08*day
	fill.light_color=Color("acc6f5").lerp(Color("ffdfc2"),power*.73)
	for i in bulbs.size():
		var supplied:=clampf(float(fixture_power.get(i,power)),0,1)
		bulbs[i].visible=supplied>.001
		bulbs[i].light_energy=FIXTURES[i][1]*supplied*(1.0-.52*day)
	for i in range(shades.size()):
		shades[i].emission_energy_multiplier=clampf(float(fixture_power.get(shade_fixtures[i],power)),0,1)*1.72
	for light in bounce:light.light_energy=lerpf(.11,.50,day)*(1.0-.45*cloud)
	pane.albedo_color=Color("405779").lerp(Color("adbfcd"),day)
	pane.emission=Color("455f83").lerp(Color("bfd9ee"),day)
	pane.emission_energy_multiplier=.45+day*.55
