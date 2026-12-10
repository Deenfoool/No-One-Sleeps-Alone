shader_type canvas_item;
render_mode unshaded;
uniform float opacity : hint_range(0.0,1.0) = 0.92;
void fragment() {
	float left = 1.0-smoothstep(0.05,0.76,UV.x);
	float edge = smoothstep(0.15,0.72,length(UV-vec2(0.5)));
	COLOR=vec4(vec3(0.035,0.047,0.06),clamp(left*opacity+edge*0.19,0.0,1.0));
}
