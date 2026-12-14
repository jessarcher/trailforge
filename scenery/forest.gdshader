shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float moisture;
uniform float frost;
uniform float wind = 1.;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
	if (COLOR.g>COLOR.r) {
		vec3 root = MODEL_MATRIX[3].xyz;
		float sway = sin(TIME*1.1+dot(root.xz,vec2(0.41,0.32))+VERTEX.y*0.33);
		VERTEX.xz += vec2(0.006,0.003)*sway*wind*max(0.,VERTEX.y-2.);
	}
}

void fragment() {
	vec3 p = local_point;
	float up = (mat3(INV_VIEW_MATRIX)*NORMAL).y;
	vec2 uv = vec2(p.x+p.z*0.83,p.y+p.z*0.41);
	float moss = texture(grain,uv*0.14).r;
	float rough = texture(grain,uv*0.93).r;
	vec3 tint = COLOR.rgb;
	if (tint.r>=tint.g) {
		// Stretched fissures with fine patches of lichen below the canopy.
		float bark = texture(grain,uv*vec2(1.43,0.11)+moss*0.035).r;
		tint *= (0.42+0.86*bark+0.34*rough);
		float lichen = smoothstep(0.52,0.77,moss+rough*0.17)*(1.-smoothstep(0.2,3.8,p.y));
		tint = mix(tint,vec3(0.18,0.29,0.086),lichen*0.65);
	} else {
		tint *= 0.41+0.62*moss+0.46*rough;
		tint += vec3(0.11,0.14,0.026)*smoothstep(0.51,0.82,rough)*max(0.,up);
	}
	tint *= mix(0.52,1.,smoothstep(-0.2,1.5,p.y));
	ALBEDO = mix(tint*(1.-0.19*moisture),vec3(0.81,0.87,0.94),frost*smoothstep(0.38,0.94,up+moss*0.24));
	ROUGHNESS = 0.93-0.48*moisture;
	SPECULAR = 0.24;
}
