shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, depth_test_disabled, cull_disabled;

uniform sampler2D scene_depth : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 mist : source_color = vec4(0.66, 0.52, 0.54, 1.0);
uniform float density = 0.010;
uniform vec3 sunlight_dir = vec3(0.0, 0.38, -0.92);

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = texture(scene_depth, SCREEN_UV).r;
	// Rooftop XI uses Compatibility: OpenGL NDC depth is in [-1, 1].
	vec4 view_hit = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth * 2.0 - 1.0, 1.0);
	vec3 view_pos = view_hit.xyz / max(view_hit.w, 0.0001);
	vec3 ray = mat3(INV_VIEW_MATRIX) * normalize(view_pos);
	float reach = min(length(view_pos), 164.0);
	// Bound the mist to the street canyon and integrate a height-density volume
	// only between the camera and the visible surface. It does not move with the camera.
	float height = CAMERA_POSITION_WORLD.y;
	float span = max(reach - 20.0, 0.0);
	float step_size = span * 0.25;
	float optical_depth = 0.0;
	for (int i = 0; i < 4; i++) {
		float t = 20.0 + (float(i) + 0.5) * step_size;
		float h = height + ray.y * t;
		float layer = 1.0 - smoothstep(0.0, 23.0, h);
		optical_depth += layer * step_size;
	}
	float phase = pow(max(dot(ray, normalize(sunlight_dir)), 0.0), 6.0);
	ALBEDO = mist.rgb * (0.85 + 0.27 * phase);
	// Preserve the existing sky image; the parallax is visible against buildings.
	ALPHA = (1.0 - exp(-density * optical_depth)) * mix(0.59, 0.96, phase) * smoothstep(0.0005, 0.0025, depth);
}
