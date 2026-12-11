shader_type canvas_item;
render_mode unshaded;
uniform vec2 shift = vec2(0.0);
uniform bool motion = true;
void fragment() {
	vec2 at = (UV - vec2(0.5)) * 0.965 + vec2(0.5) + shift;
	vec4 source = texture(TEXTURE, clamp(at, vec2(0.0), vec2(1.0)));
	float pulse = motion ? (0.985 + 0.015 * sin(TIME * 0.58)) : 1.0;
	COLOR = vec4(source.rgb * pulse, source.a);
}
