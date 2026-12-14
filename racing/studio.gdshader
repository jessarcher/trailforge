shader_type sky;

// Softboxes in the reflection probe highlight curved tubes and rims.
void sky() {
	vec3 p = EYEDIR;
	float strip = smoothstep(0.88,0.97,abs(p.x))*smoothstep(-0.12,0.04,p.y);
	float box = smoothstep(0.56,0.62,p.y)*(1.-smoothstep(0.86,0.9,p.y));
	COLOR = vec3(0.16,0.21,0.26)+vec3(0.92,0.95,1.)*(strip+box);
}
