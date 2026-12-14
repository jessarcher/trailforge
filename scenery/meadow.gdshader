shader_type spatial;
render_mode cull_disabled, specular_disabled;
uniform float gust = 1.0;
uniform float snow = 0.0;
varying vec3 pigment;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float away = distance(root,CAMERA_POSITION_WORLD);
	float growth = 1.0-smoothstep(8.,16.,away);
	vec3 shoot = VERTEX*growth;
	float breeze = sin(dot(root.xz,vec2(0.92,0.65))-TIME*1.7)+
		0.43*sin(root.x*2.83-TIME*2.48+root.z);
	shoot.xz += vec2(0.69,0.28)*breeze*max(shoot.y,0.)*0.23*gust;
	VERTEX = shoot;
	NORMAL = vec3(0.,1.,0.);
	pigment = vec3(UV,UV2.x)*mix(0.77,1.18,INSTANCE_CUSTOM.x);
	pigment = mix(pigment,vec3(0.72,0.81,0.9),snow*smoothstep(0.,0.15,VERTEX.y));
}

void fragment() {
	NORMAL = mat3(VIEW_MATRIX)*vec3(0.,1.,0.);
	ALBEDO = pigment*0.86;
	ROUGHNESS = 1.0;
}
