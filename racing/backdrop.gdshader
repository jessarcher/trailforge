shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

void fragment() {
	vec2 p = SCREEN_UV-vec2(0.48,0.56);
	float glow = exp(-dot(p,p)*4.4);
	ALBEDO = mix(vec3(0.05,0.10,0.12),vec3(0.54,0.65,0.64),glow)
			+vec3(0.08,0.055,0.04)*smoothstep(0.6,1.,SCREEN_UV.y);
}
