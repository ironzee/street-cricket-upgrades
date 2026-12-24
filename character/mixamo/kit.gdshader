shader_type spatial;
uniform sampler2D original : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 shirt : source_color = vec4(1.0);
uniform vec4 pants : source_color = vec4(1.0);
uniform bool keeper = false;
uniform bool recolor = false;
uniform bool crease_fade = false;
void fragment() {
	// Only the keeper can use the existing sightline fade. Dither rather than
	// using ALPHA for every player, so regular kit materials remain opaque.
	if (crease_fade && fract(dot(floor(FRAGCOORD.xy), vec2(0.7548776662, 0.5698402910))) > 0.26) {
		discard;
	}
	vec3 base = texture(original, UV).rgb;
	// Baked kit-region weights are intersected with original cloth colors.
	// This leaves orange skin, metal grille and pale padding pixel-for-pixel alone.
	float teal = smoothstep(0.025, 0.17, min(base.g, base.b) - base.r);
	float yellow = smoothstep(0.01, 0.16, (base.g - base.b) - 2.1 * max(0.0, base.r - base.g)) * smoothstep(0.23, 0.54, base.g);
	float top = COLOR.r * max(teal, (keeper ? yellow : 0.0));
	float bottom = COLOR.g * teal * (1.0 - top);
	float value = dot(base, vec3(0.299, 0.587, 0.114));
	vec3 top_color = shirt.rgb * clamp(value * 2.7 + 0.28, 0.38, 1.45);
	vec3 bottom_color = pants.rgb * clamp(value * 2.8 + 0.23, 0.36, 1.45);
	ALBEDO = recolor ? mix(mix(base, top_color, top), bottom_color, bottom) : base;
	ROUGHNESS = 0.91;
}
