shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform sampler2D stone : repeat_enable, filter_linear_mipmap;
uniform bool arid;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	// Project the rock strata across the whole range. Vertex red encodes
	// elevation above the local valley floor, even on the downhill maps.
	vec2 uv = vec2(pos.x+pos.z*0.71,pos.y*0.51+pos.z*0.27-pos.x*0.19);
	float crags = texture(stone,uv*0.014).r;
	float shale = texture(stone,uv*0.053).r;
	float scree = texture(stone,uv*0.21).r;
	float vein = (crags-0.5)*0.49+(shale-0.5)*0.24+(scree-0.5)*0.17;
	vec3 n = mat3(INV_VIEW_MATRIX)*NORMAL;
	float level = COLOR.r+vein;
	vec3 forest = arid ? vec3(0.39,0.34,0.21) : vec3(0.095,0.21,0.20);
	vec3 rock = arid ? vec3(0.59,0.31,0.17) : vec3(0.29,0.34,0.40);
	vec3 base = mix(forest,rock,smoothstep(0.20,0.40,level));
	base *= 0.87+vein*2.2;
	float ice = smoothstep(0.665,0.73,level+n.y*0.14);
	if (!arid) { base = mix(base,vec3(0.77,0.84,0.90)*(0.96+vein),ice); }
	ALBEDO = base;
	ROUGHNESS = 1.;
}
