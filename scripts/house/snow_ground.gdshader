shader_type spatial;
render_mode cull_disabled;
varying vec3 world;

float grain(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*.1031);
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float field(vec2 p) {
	vec2 i=floor(p);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p));
	return mix(mix(grain(i),grain(i+vec2(1,0)),f.x),mix(grain(i+vec2(0,1)),grain(i+1.),f.x),f.y);
}
void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 p=world.xz;
	float drifts = smoothstep(0.,2.,max(abs(p.x+1.)-9.,abs(p.y)-2.4));
	// Cut down to cellar level along the sight line instead of discarding the snow.
	float channel = abs(p.x+6.15-.05*max(p.y-2.35,0.));
	float opening = max(1.52,1.78-.045*max(p.y-2.35,0.));
	float bank = 1.-smoothstep(opening,opening+.42,channel);
	VERTEX.y-=bank*1.91*smoothstep(-3.8,-2.85,p.y);
	world.y=VERTEX.y;
	VERTEX.y+=drifts*(field(p*.52)*.28+.07*field(p*1.6))+.035*field(p*4.);
}
void fragment() {
	vec2 p=world.xz;
	
	float mud=field(p*1.4)*.43+field(p*5.)*.26+field(p*24.)*.2+field(p*62.)*.11;
	float line=p.x< -7.8 ? 1.55 : 2.3;
	float distance_to_wall=length(max(vec2(abs(p.x+1.)-9.,abs(p.y)-line),vec2(0.)));
	float ao=smoothstep(.0,1.65,distance_to_wall);
	float channel=abs(p.x+6.15-.05*max(p.y-2.35,0.));
	ao*=mix(.12,1.,smoothstep(1.8,3.55,channel));
	float snow=smoothstep(.32,.68,mud+.20*ao-.12);
	float slope=smoothstep(.05,.69,-world.y);
	vec2 soil=vec2(p.y*.65+p.x,world.y);
	float dirt=field(soil*vec2(4.,12.))*.45+field(soil*vec2(23.,68.))*.35+.2*field(soil*100.);
	ALBEDO=mix(vec3(.045,.033,.026),vec3(.50,.57,.67),snow)*(.12+.88*ao)*(.76+.4*mud);
	ALBEDO=mix(ALBEDO,vec3(.13,.10,.079)*(.18+1.35*dirt),slope);
	// Fine, stable snow sparkle and compressed dirty patches without new geometry.
	float fine=grain(floor(p*95.0));
	ALBEDO*=.91+.14*fine;
	ROUGHNESS=mix(.89,.99,field(p*16.0));
}
