shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D mirror_atlas : filter_linear, repeat_disable;
uniform bool mirror_live = false;
uniform vec4 sky_low : source_color;
uniform vec4 sky_high : source_color;
uniform float caustics_light = 0.28;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	// Keep an irregular outline rather than a perfect geometric disc.
	float outer_edge = 0.85 + 0.045 * sin(p.x * 17.0 + p.y * 4.0) + 0.04 * cos(p.y * 13.0);
	if (radius > outer_edge) { discard; }
	vec2 wave = UV * vec2(22.0, 16.0);
	float t = TIME * 0.59;
	vec2 ripple = vec2(sin(wave.x + t), cos(wave.y * 1.35 - t));
	// Crossed wave fronts form bright focusing ridges on the shallow concrete bottom.
	float bend_a = sin(wave.x * 1.1 + .8 * sin(wave.y * 1.24 - t) + t);
	float bend_b = sin(wave.y * 1.3 + .92 * sin(wave.x * 1.48 + t) - t * .72);
	float focus = pow(clamp(1.0 - abs(bend_a + bend_b) * 1.7, 0.0, 1.0), 3.0);
	float sampling = max(fwidth(wave.x), fwidth(wave.y));
	focus *= 1.0 - smoothstep(0.36, 1.2, sampling);
	vec3 normal_view = normalize(NORMAL);
	vec3 viewer = normalize(VIEW);
	float view_angle = max(0.0, dot(normal_view, viewer));
	float fresnel = 0.02 + 0.98 * pow(1.0 - view_angle, 5.0);
	vec3 reflection_ray = mat3(INV_VIEW_MATRIX) * reflect(-viewer, normal_view);
	vec3 reflected = mix(sky_low.rgb, sky_high.rgb, smoothstep(0.0, 0.55, reflection_ray.y));
	if (mirror_live) {
		// The mirrored camera keeps reflected up; handedness flips screen X.
		vec2 projected = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + ripple * .002;
		reflected = texture(mirror_atlas, projected).rgb;
	}
	vec3 bottom = vec3(0.24, 0.285, 0.30);
	bottom += vec3(1.0, .76, .49) * focus * caustics_light;
	float wet_edge = smoothstep(outer_edge - .17, outer_edge, radius);
	ALBEDO = mix(mix(bottom, reflected, 0.28 + 0.60 * fresnel), bottom * 0.93, wet_edge * 0.73);
}
