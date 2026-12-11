shader_type canvas_item;
render_mode unshaded;
uniform bool motion = true;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise2(vec2 p) {
	vec2 i=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
float flakes(vec2 p, float density, float speed, float time, float radius) {
	vec2 q=p*density+vec2(time*speed*0.42,-time*speed);
	vec2 id=floor(q); vec2 cell=fract(q);
	vec2 center=vec2(0.2)+vec2(hash(id),hash(id+vec2(31.3,9.7)))*0.6;
	float dot_mask=1.0-smoothstep(radius*0.32,radius,length(cell-center));
	return dot_mask*mix(0.35,1.0,hash(id+vec2(10.0,17.0)));
}
void fragment() {
	float t=motion ? TIME : 0.0;
	vec2 p=UV*vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.0);
	float distant=flakes(p,55.0,0.65,t,0.065)*0.36;
	float near=flakes(p,23.0,1.3,t,0.095)*0.52;
	float fog=noise2(p*4.0+vec2(t*0.025,0.0))*smoothstep(0.36,1.0,UV.y)*0.13;
	float grain=hash(floor(FRAGCOORD.xy)+floor(t*8.0))*0.018;
	float alpha=clamp(distant+near+fog+grain,0.0,0.62);
	COLOR=vec4(vec3(0.68,0.77,0.86),alpha);
}
