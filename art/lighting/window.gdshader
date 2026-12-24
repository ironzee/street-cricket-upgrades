shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform sampler2D window_atlas : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 glass_tint : source_color = vec4(1.0);
uniform vec4 sky_low : source_color;
uniform vec4 sky_high : source_color;
uniform vec4 pane_light : source_color = vec4(0.0);
uniform float strength = 0.27;

void fragment() {
	// Each flat window pane reflects the analytic sky along its reflected ray.
	// No scrolling world UV or screen grab, so this cannot restore facade shimmer.
	vec3 normal_view = normalize(NORMAL);
	vec3 viewer = normalize(VIEW);
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-viewer, normal_view);
	float gradient = smoothstep(-0.055, 0.46, reflected.y);
	float grazing = pow(1.0 - clamp(dot(normal_view, viewer), 0.0, 1.0), 4.0);
	vec3 reflected_sky = mix(sky_low.rgb, sky_high.rgb, gradient);
	vec3 window = texture(window_atlas, UV).rgb * glass_tint.rgb;
	ALBEDO = mix(window, reflected_sky, strength * (0.42 + grazing * 0.58)) + pane_light.rgb * .22;
}
