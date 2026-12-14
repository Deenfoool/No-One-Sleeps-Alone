shader_type spatial;

uniform vec4 iris : source_color = vec4(0.27, 0.18, 0.10, 1.0);
uniform float eye_spacing = 0.034;
uniform float mouth_width = 0.039;
uniform float brow_height = 0.015;

float oval(vec2 point, vec2 center, vec2 radius) {
	return 1.0 - smoothstep(0.8, 1.04, length((point - center) / radius));
}

void fragment() {
	vec3 skin = COLOR.rgb;
	vec2 face = UV2;
	vec2 eye = vec2(abs(face.x), face.y);
	vec2 eye_center = vec2(eye_spacing, 0.948);
	float socket = oval(eye, eye_center, vec2(0.024, 0.013));
	float sclera = oval(eye, eye_center, vec2(0.015, 0.0058));
	float pupil = oval(eye, eye_center, vec2(0.0032, 0.005));
	float iris_shape = oval(eye, eye_center, vec2(0.006, 0.009)) * sclera;
	float brow = oval(eye, eye_center + vec2(0.001, brow_height), vec2(0.021, 0.003));
	float lips = oval(face, vec2(0.0, 0.916), vec2(mouth_width * 0.5, 0.006));
	float seam = oval(face, vec2(0.0, 0.916), vec2(mouth_width * 0.48, 0.0015));
	skin = mix(skin, skin * vec3(0.74, 0.65, 0.60), socket * 0.75);
	skin = mix(skin, vec3(0.62, 0.60, 0.55), sclera);
	skin = mix(skin, iris.rgb, iris_shape);
	skin = mix(skin, vec3(0.025), pupil * sclera);
	skin = mix(skin, skin * 0.38, brow);
	skin = mix(skin, skin * vec3(0.82, 0.53, 0.52), lips);
	ALBEDO = mix(skin, skin * 0.48, seam);
	ROUGHNESS = 0.85;
}
