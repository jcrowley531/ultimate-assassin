shader_type spatial;
// Leaves are lit the same from both sides, so none of them turn black.
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
uniform sampler2D leaf : source_color, filter_linear_mipmap_anisotropic;
varying vec3 soft_normal;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float s = smoothstep(0.5, 5.0, w.y) * 0.05;
	VERTEX.x += sin(TIME * 1.3 + w.x * 0.7 + w.z * 0.5) * s;
	VERTEX.z += sin(TIME * 1.1 + w.x * 0.4 - w.z * 0.6) * s;
	soft_normal = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(leaf, UV);
	ALBEDO = t.rgb * COLOR.rgb;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	NORMAL = normalize(soft_normal);
	ROUGHNESS = 0.9;
	BACKLIGHT = ALBEDO * 0.35;
}
