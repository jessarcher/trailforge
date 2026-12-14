shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float moisture;
uniform float spacing;

void fragment() {
	float knot = texture(grain,UV*vec2(0.26,0.63)).r;
	float fibre = texture(grain,UV*vec2(0.21,3.82*spacing)+vec2(0.0,0.1*knot)).r;
	vec3 board = COLOR.rgb*(0.66+0.33*fibre+0.25*knot);
	// Recessed screw heads above the two outside stringers.
	float edge = length(vec2(abs(UV2.x)-0.09,UV2.y));
	float aa = min(0.015,fwidth(edge));
	float bolt = (1.-smoothstep(0.007,0.011+aa,edge))*(1.-smoothstep(0.012,0.06,fwidth(edge)));
	ALBEDO = mix(board*(1.-0.32*moisture),vec3(0.18,0.19,0.18),bolt);
	ROUGHNESS = mix(0.81-0.46*moisture,0.24,bolt);
	METALLIC = bolt;
}
