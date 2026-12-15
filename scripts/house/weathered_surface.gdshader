shader_type spatial;
uniform vec4 base_color : source_color = vec4(0.35,0.36,0.37,1.0);
uniform vec4 stain_color : source_color = vec4(0.16,0.15,0.13,1.0);
uniform int pattern = 0;
varying vec3 world_position;
float hash(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);
}
float noise2(vec2 p) {
	vec2 i=floor(p);
	vec2 f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void vertex() {
	world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p=pattern==0 ? world_position.xz : vec2(world_position.x+world_position.z,world_position.y);
	float mottling=noise2(p*1.1)*0.55+noise2(p*7.0)*0.30+noise2(p*42.0)*0.15;
	float grime=smoothstep(0.43,0.82,mottling);
	vec3 color=mix(base_color.rgb,stain_color.rgb,grime*0.72);
	if(pattern==0) {
		vec2 joints=abs(fract(p*1.65)-0.5);
		float seam=smoothstep(0.478,0.497,max(joints.x,joints.y));
		color*=1.0-seam*0.36;
	} else if(pattern==1) {
		float damp=(1.0-smoothstep(0.02,0.8,world_position.y))*noise2(p*3.0);
		float peeling=smoothstep(0.72,0.89,noise2(p*4.3)+0.10*noise2(p*35.0));
		color=mix(color,stain_color.rgb,max(damp*0.66,peeling*0.7));
	} else {
		float row=floor(p.y*6.0);
		vec2 brick=fract(vec2(p.x*3.0+mod(row,2.0)*0.5,p.y*6.0));
		float mortar=1.0-smoothstep(0.018,0.045,min(min(brick.x,1.0-brick.x),min(brick.y,1.0-brick.y)));
		color=mix(color,vec3(0.24,0.25,0.25),mortar*0.75);
		color*=0.83+0.27*hash(vec2(floor(p.x*3.0+mod(row,2.0)*0.5),row));
	}
	ALBEDO=color;
	ROUGHNESS=0.93;
}
