shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D cut_map : filter_linear, repeat_disable;
uniform float saturation;
uniform float snow;
uniform float rain;
uniform bool rainforest;
varying vec3 ground;
varying float dirt;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dirt = COLOR.a;
}

// Independent variation in chip position, size and mineral colour.
vec3 seed_at(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}

// Flat, irregular flecks embedded in the surface. Fade each scale before
// it gets small enough to shimmer when riding past.
vec3 aggregate(vec2 p, float footprint) {
	vec3 seed = seed_at(floor(p));
	vec2 offset = fract(p) - 0.5 + (seed.xy-0.5)*0.51;
	float facet = fract(seed.z * 17.1);
	offset.y += offset.x * (facet-0.5);
	offset.x += offset.y * (seed.y-0.5);
	float edge = max(length(offset), max(abs(offset.y)*1.32,abs(offset.x)*1.13));
	float radius = 0.055 + 0.20*fract(seed.y*11.3);
	float aa = clamp(footprint, 0.025, 0.2);
	float coverage = (1.0 - smoothstep(radius-aa, radius+aa, edge))
		* (1.0 - smoothstep(0.14, 0.6, footprint));
	return vec3((seed.z-0.42)*coverage, offset*coverage);
}

void fragment() {
	vec2 uv = ground.xz + ground.y*vec2(0.31, -0.26);
	float mottling = texture(grain, uv*0.21).r;
	float patchiness = texture(grain,uv*0.032).r;
	float blades = texture(grain,uv*vec2(1.29,0.77)).r;
	float grit = texture(grain,uv*4.3).r - 0.5;
	vec3 base = COLOR.rgb * (0.27+0.38*mottling+0.46*patchiness+0.26*blades+0.19*grit);
	base += vec3(0.10,0.055,0.013)*smoothstep(0.58,0.78,patchiness);
	float mown = texture(cut_map,ground.xz/256.+0.5).r;
	base = mix(base,base*vec3(0.78,0.82,0.68)+vec3(0.026,0.031,0.007),mown);
	float mask = smoothstep(0.22,0.76,dirt+(blades-0.5)*0.28);
	vec3 face = normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	if (dot(face,NORMAL)<0.0) { face = -face; }
	float footprint = max(length(dFdx(ground)), length(dFdy(ground)));
	if (mask > 0.0) {
		// Project along the dominant axis so steep cut faces keep their grain.
		vec3 n = abs(mat3(INV_VIEW_MATRIX)*NORMAL);
		vec2 plane = n.y>max(n.x,n.z) ? ground.xz : (n.x>n.z ? ground.zy : ground.xy);
		vec3 stones = aggregate(plane*25.0,footprint*25.0);
		vec3 chips = aggregate(mat2(vec2(0.6,-0.8),vec2(0.8,0.6))*plane*39.0,footprint*39.0);
		vec3 sand = aggregate(mat2(vec2(0.8,0.6), vec2(-0.6,0.8))*plane*72.0,footprint*72.0);
		float fines = texture(grain,uv*1.14).r - 0.5;
		vec3 clay = COLOR.rgb*(0.85 + (mottling-0.5)*0.15 + grit*0.18 + fines*0.14);
		clay += vec3(0.28,0.265,0.245)*(stones.x + 0.76*chips.x + 0.63*sand.x);
		if (rainforest) { clay *= vec3(0.65,0.58,0.56); }
		base = mix(base,clay,mask);
		// Emphasise creases while keeping the riding surface smooth.
		float crease = smoothstep(0.012,0.18,1.0-dot(face,NORMAL));
		vec3 surface = normalize(mix(NORMAL,face,mask*crease*0.74));
		vec3 relief = mat3(VIEW_MATRIX)*vec3(stones.y+chips.y+0.6*sand.y,0.0,stones.z+chips.z+0.6*sand.z);
		NORMAL = normalize(surface + mask*relief*0.58);
	}
	ROUGHNESS = 0.94 - 0.11*mask;
	// Plank coordinates follow the design even around a bend.
	if (UV2.x>0.48) {
		float board = UV.y / 0.19;
		float id = floor(board);
		float variation = seed_at(vec2(id,8.12)).x;
		vec2 fibre = vec2(UV.x*0.28, UV.y*3.1+0.019*sin(UV.x*5.0)+variation);
		float streak = texture(grain, fibre).r;
		vec3 timber = mix(vec3(0.43,0.24,0.12),vec3(0.81,0.57,0.309),0.22+0.36*variation+0.4*streak);
		float seam = abs(fract(board)-0.5);
		float aa = clamp(footprint*3.2,0.008,0.22);
		timber *= 1.0-0.66*smoothstep(0.464-aa,0.464+aa,seam);
		float nail = length(vec2((fract(UV.x/0.64+0.5)-0.5)*0.64,(fract(board)-0.5)*0.19));
		base = mix(timber,vec3(0.23,0.22,0.2),1.0-smoothstep(0.006,0.011+min(0.006,footprint),nail));
		ROUGHNESS = 0.78;
	}
	// The low spots keep their sheen longer. Only shallow ground can pool.
	float up = max(0.,(mat3(INV_VIEW_MATRIX)*NORMAL).y);
	float wet = saturation*(0.77+0.23*blades);
	float pools = smoothstep(0.52,0.62,patchiness*0.7+mottling*0.3)
		*smoothstep(0.92,0.995,up)*wet;
	base *= 1.0-wet*0.26;
	ROUGHNESS = mix(ROUGHNESS,0.38,wet);
	ROUGHNESS = mix(ROUGHNESS,0.13,pools);
	if (rain>0.01 && footprint<0.04) {
		vec2 point = ground.xz*2.8;
		vec3 cell = seed_at(floor(point));
		vec2 delta = fract(point)-0.5-(cell.xy-0.5)*0.47;
		float phase = fract(TIME*1.67+cell.z*19.);
		float ripple = sin((length(delta)-phase*0.29)*140.)*(1.-phase)
			*(1.-smoothstep(0.0,0.07,abs(length(delta)-phase*0.29)));
		NORMAL = normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(delta.x,0.,delta.y)*ripple*rain*(pools+0.25));
	}
	float frost = snow*smoothstep(0.52,0.96,up)*(0.4+0.58*mottling);
	base = mix(base,vec3(0.85,0.9,0.95),frost*(1.0-0.65*mask));
	ALBEDO = max(base,vec3(0.0));
}
