shader_type spatial;
uniform sampler2D original : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 shirt : source_color = vec4(1.0);
uniform vec4 pants : source_color = vec4(1.0);
uniform bool keeper = false;
uniform bool field_kit = false;
uniform vec4 pad_accent : source_color = vec4(1.0);
uniform vec4 arm_tone : source_color = vec4(0.74, 0.49, 0.34, 1.0);
uniform bool recolor = false;
uniform bool crease_fade = false;
void fragment() {
	// Only the keeper can use the existing sightline fade. Dither rather than
	// using ALPHA for every player, so regular kit materials remain opaque.
	if (crease_fade && fract(dot(floor(FRAGCOORD.xy), vec2(0.7548776662, 0.5698402910))) > 0.26) {
		discard;
	}
	vec3 base = texture(original, UV).rgb;
	// Regions are baked against the unposed mesh, so cuffs do not slide.
	// Strip the baked orange/grey patchwork on bare arms, retaining the
	// mesh's actual lighting and a trace of texture detail.
	float skin = smoothstep(0.40, 0.60, COLOR.b);
	float teal = smoothstep(0.025, 0.17, min(base.g, base.b) - base.r);
	float value = dot(base, vec3(0.299, 0.587, 0.114));
	float top = smoothstep(0.33, 0.64, COLOR.r) * (keeper || field_kit ? 1.0 : teal) * (1.0 - skin);
	float bottom = (keeper ? COLOR.g : smoothstep(0.34, 0.66, COLOR.g) * teal) * (1.0 - top) * (1.0 - skin);
	vec3 top_color = shirt.rgb * clamp(value * 1.50 + 0.65, 0.67, 1.46);
	vec3 bottom_color = pants.rgb * clamp(value * 1.50 + 0.57, 0.60, 1.45);
	vec3 clothing = recolor ? mix(mix(base, top_color, top), bottom_color, bottom) : base;
	// Keeper padding keeps its existing map's folds and sheen with a
	// color from the same team palette as the shirt and pants.
	float pads = keeper ? smoothstep(0.09, 0.87, 1.0 - COLOR.a) : 0.0;
	vec3 pad_color = mix(shirt.rgb, pad_accent.rgb, 0.70) * clamp(value * 0.85 + 0.62, 0.60, 1.40);
	if (recolor) {
		clothing = mix(clothing, pad_color, pads);
	}
	ALBEDO = mix(clothing, arm_tone.rgb * (0.94 + value * 0.12), skin);
	ROUGHNESS = 0.91;
}
