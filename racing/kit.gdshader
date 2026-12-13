shader_type spatial;
uniform sampler2D graphics : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dye : source_color;
uniform vec4 accent : source_color;
uniform float finish = 0.85;
uniform float pattern_offset = 0.0;
uniform float pattern_scale = 1.0;

void fragment() {
	// Three spot inks. Red areas take the garage colour, green takes
	// the second colour and blue is reserved for the reflective prints.
	vec2 st = vec2(UV.x, UV.y * pattern_scale + pattern_offset);
	vec3 inks = texture(graphics, st).rgb;
	vec3 base = mix(vec3(0.009,0.014,0.023), vec3(0.070,0.091,0.115), float(OUTPUT_IS_SRGB));
	vec3 pigment = mix(base, dye.rgb, inks.r);
	pigment = mix(pigment, accent.rgb, inks.g);
	pigment = mix(pigment, vec3(0.93,0.95,0.92), inks.b);
	float thread = sin(UV.y*1130.0)*sin(UV.x*1470.0);
	float weave = 1.0 - 0.055*(1.0-thread)*max(0.0,1.0-length(fwidth(UV))*190.0);
	ALBEDO = pigment*weave*(0.83+0.17*smoothstep(0.0,0.35,1.0-UV.y));
	ROUGHNESS = finish-0.13*inks.b;
	SPECULAR = 0.29;
}
