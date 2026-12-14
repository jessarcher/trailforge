shader_type sky;

uniform sampler2D vapour : repeat_enable, filter_linear_mipmap;
uniform vec3 zenith : source_color = vec3(0.12,0.4,0.7);
uniform vec3 horizon : source_color = vec3(1.,0.89,0.74);
uniform float storm;
uniform float drift;
uniform float sunset;

void sky() {
	vec3 ray = EYEDIR;
	float altitude = max(0.0,ray.y);
	float sun = max(0.,dot(ray,LIGHT0_DIRECTION));
	vec3 haze = mix(horizon,vec3(1.,0.45,0.26),sunset);
	vec3 blue = mix(haze,zenith,1.0-exp(-4.1*altitude));
	blue = mix(blue,vec3(0.35,0.43,0.53),storm*0.78);
	// Perspective projection onto two different strata of water vapour.
	vec2 p = ray.xz/(altitude+0.055)*0.18+vec2(drift,drift*0.33);
	float puff = texture(vapour,p).r;
	float detail = texture(vapour,p*3.71+0.32).r;
	float cloud = puff*0.78+detail*0.22+storm*0.26;
	float cover = smoothstep(0.46,0.57,cloud)*smoothstep(0.,0.16,altitude);
	float rim = texture(vapour,p+LIGHT0_DIRECTION.xz*0.016).r;
	float shade = clamp(0.89-0.65*(puff-0.5)+(puff-rim)*1.6,0.,1.);
	vec3 cotton = mix(vec3(0.46,0.57,0.72),vec3(1.,0.985,0.95),shade);
	cotton *= mix(vec3(1.),vec3(1.,0.52,0.44),sunset)*(1.-storm*0.54);
	vec3 sky_light = mix(blue,cotton,cover);
	sky_light += vec3(1.,0.83,0.54)*(0.26*pow(sun,9.)+0.48*pow(sun,170.)+
		0.83*smoothstep(0.99976,0.99988,sun))*(1.-storm)*(1.-cover*0.8);
	COLOR = mix(vec3(0.24,0.29,0.22),sky_light,smoothstep(-0.34,0.,ray.y));
}
