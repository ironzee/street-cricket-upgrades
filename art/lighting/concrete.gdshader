shader_type spatial;

uniform sampler2D concrete_atlas : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D concrete_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 base_tint : source_color = vec4(0.82, 0.79, 0.77, 1.0);
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Detail texture packs signed normal XY, occlusion, and roughness in RGBA.
	vec4 detail = texture(concrete_detail, world_pos.xz * 0.58);
	vec4 broad = texture(concrete_detail, world_pos.xz * 0.093);
	vec3 n = normalize(NORMAL);
	vec3 up = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	float top = smoothstep(0.5, 0.95, dot(n, up));
	vec2 bump = (detail.rg * 2.0 - 1.0) * 0.36;
	NORMAL = normalize(n + mat3(VIEW_MATRIX) * vec3(bump.x, 0.0, bump.y) * top);
	float wear = mix(0.89, 1.10, broad.a) * mix(0.93, 1.06, detail.a);
	ALBEDO = texture(concrete_atlas, UV).rgb * base_tint.rgb * wear;
	ROUGHNESS = mix(0.69, 0.95, detail.a);
	SPECULAR = 0.28;
	AO = mix(0.78, 1.0, detail.b);
}
