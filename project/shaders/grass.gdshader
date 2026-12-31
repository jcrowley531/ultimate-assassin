shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
varying vec3 up_normal;
void vertex() {
	vec3 w = MODEL_MATRIX[3].xyz;
	float sway = sin(TIME * 1.7 + w.x * 0.7 + w.z * 0.5) * 0.028 * VERTEX.y;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
	up_normal = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
void fragment() {
	ALBEDO = COLOR.rgb;
	NORMAL = up_normal;
	ROUGHNESS = 1.0;
}
