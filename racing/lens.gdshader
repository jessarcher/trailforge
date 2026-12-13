shader_type spatial;
void fragment() {
	float rim = pow(1.0-max(dot(NORMAL,VIEW),0.0),1.3);
	float y = reflect(-VIEW,NORMAL).y;
	vec3 coat = mix(vec3(0.04,0.09,0.14),vec3(0.06,0.48,0.57),smoothstep(-0.75,0.4,y));
	coat += vec3(0.37,0.34,0.23)*smoothstep(0.21,0.25,y);
	ALBEDO = mix(coat,vec3(0.18,0.06,0.28),rim);
	EMISSION = ALBEDO*0.19;
	METALLIC = 0.53;
	ROUGHNESS = 0.13;
}
