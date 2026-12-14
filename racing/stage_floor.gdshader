shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform float axle;
uniform float size_scale;
varying vec2 floor_pos;
void vertex() { floor_pos = VERTEX.xz; }
void fragment() {
	vec2 p = floor_pos/size_scale;
	vec2 contact = vec2(p.x,abs(p.y)-axle);
	float patch = exp(-dot(contact*vec2(16.,7.),contact*vec2(16.,7.)));
	float shade = exp(-dot(p*vec2(2.4,0.94),p*vec2(2.4,0.94)));
	float edge = length(p);
	float stripe = 1.-smoothstep(0.0,0.015,abs(edge-1.18));
	ALBEDO = mix(vec3(0.055,0.094,0.115),vec3(0.92,0.68,0.29),stripe);
	ALPHA = clamp(0.38*shade+0.80*patch+0.43*stripe+0.11*(1.-smoothstep(1.18,1.19,edge)),0.,1.);
}
