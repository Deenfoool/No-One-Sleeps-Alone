shader_type sky;
uniform float daylight = 0.0;
uniform float dusk = 0.0;
uniform float cloud_cover : hint_range(0.0,1.0) = 0.0;
uniform float storm : hint_range(0.0,1.0) = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*0.1031);
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(hash(cell),hash(cell+vec2(1,0)),t.x),
		mix(hash(cell+vec2(0,1)),hash(cell+vec2(1,1)),t.x),t.y);
}
void sky() {
	vec2 p = vec2(atan(EYEDIR.x,-EYEDIR.z), EYEDIR.y);
	float h = smoothstep(-.05,.34,p.y);
	vec3 high = mix(vec3(.006,.011,.026),vec3(.11,.215,.38),daylight);
	vec3 low = mix(vec3(.108,.151,.22),vec3(.52,.61,.69),daylight);
	low += dusk*vec3(.35,.085,.025);
	vec3 c = mix(low,high,h);
	vec2 uv = p*vec2(7.,15.);
	float clouds = 0.;
	float amp = .52;
	for(int i=0;i<6;i++) {
		clouds += amp*noise2(uv);
		uv = mat2(vec2(1.71,1.1),vec2(-1.1,1.71))*uv+4.7;
		amp *= .51;
	}
	float dist = length(p-vec2(.51,.148));
	float moon = (1.-smoothstep(.013,.014,dist))*(.54+.42*noise2(p*215.)+.12*noise2(p*98.))+exp(-dist*26.)*.32;
	c += (1.-daylight)*moon*vec3(.72,.85,1.0)*(1.0-cloud_cover*.95);
	float cover=smoothstep(.34-cloud_cover*.24,.86-cloud_cover*.20,clouds);
	c = mix(c,mix(high*.65,low*.66,storm*.65),cover*(.45+.50*cloud_cover));
	float ridge = -.069+.04*noise2(vec2(p.x*11.,1.))+.012*noise2(vec2(p.x*140.,3.));
	vec3 ground = mix(vec3(.013,.024,.044),vec3(.24,.31,.4),daylight);
	ground *= (.60+.48*noise2(p*vec2(32.,150.)))*(1.-.85*smoothstep(.11,.31,-p.y));
	c = mix(ground,c,smoothstep(ridge-.002,ridge+.002,p.y));
	COLOR = c*(1.-.52*smoothstep(.29,.50,length((p-vec2(.13,-.06))*vec2(.94,1.3))));
}
