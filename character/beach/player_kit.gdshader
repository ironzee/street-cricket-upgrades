shader_type spatial;
render_mode cull_disabled;
uniform vec4 pal[10];
uniform sampler2D face_tex : source_color, filter_linear_mipmap;
uniform sampler2D kit_detail : filter_linear_mipmap, repeat_disable;
uniform float tone_tile = 0.0;
uniform sampler2D jersey_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float number_tile = 0.0;
uniform bool has_number = true;
uniform bool cover_hands = false;
uniform bool cuff_style = false;
// 0: fitted body; 1: fitted head; 2: hair, headgear, or gloves.
uniform int part_mode = 0;
// Only a private keeper material may set this below 1.0.
// A material uniform works in WebGL Compatibility without per-instance defaults.
uniform float crease_visibility = 1.0;
void fragment() {
	if (crease_visibility < .99) {
		float screen_pattern = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(.06711056, .00583715))));
		if (screen_pattern > crease_visibility) { discard; }
	}
	vec3 c;
	float skin = 0.0;
	if (part_mode == 0) {
		float x = (UV.x - .5) * 2.0;
		float y = 1.9 - UV.y * 2.0;
		float z = UV2.y * .6 - .3;
		float ax = abs(x);
		// Trim the overlapping base head and the bare fingers below the glove shell.
		if ((ax < .14 && y > 1.57) || (cover_hands && ax > .65) || y < .098) { discard; }
		float neckline = 1.54 - .034 * (1.0 - smoothstep(.045,.093,ax)) * smoothstep(-.03,.065,z);
		float sleeve = 1.0 - smoothstep(.410,.424,ax);
		float upper = smoothstep(.99,1.007,y);
		float shirt = sleeve * (1.0 - smoothstep(neckline,neckline+.008,y));
		skin = upper * (1.0 - shirt);
		float piping = smoothstep(.137,.160,ax) * (1.0-smoothstep(.025,.052,abs(z))) * smoothstep(.126,.167,y);
		// Close-camera sportswear detail without a baked texture or baked number.
		vec2 fabric_xy = vec2(x*430. + z*55., y*480.);
		vec2 fabric_span = fwidth(fabric_xy);
		float fabric_vis = 1.0 - smoothstep(.25,.82,max(fabric_span.x,fabric_span.y));
		float knit = sin(fabric_xy.x*TAU)*sin(fabric_xy.y*TAU);
		float fabric = 1.0 + .036*knit*fabric_vis;
		float outer = mix(.105,.168,smoothstep(.28,.92,y));
		float side_seam = 1. - smoothstep(.0015,.005,abs(ax-outer));
		side_seam *= (1.-smoothstep(.031,.078,abs(z))) * smoothstep(.145,.27,y);
		vec3 trousers = mix(pal[4].rgb,pal[3].rgb,.51*piping) * (1.-.14*side_seam);
		trousers = mix(pal[5].rgb,trousers,smoothstep(.108,.124,y));
		float upper_sleeve = smoothstep(.166,.195,ax) * smoothstep(1.458,1.492,y) * .87;
		float cuff = smoothstep(.390,.403,ax) * (1.0-smoothstep(.417,.425,ax));
		float collar = smoothstep(-.021,-.011,y-neckline) * (1.0-smoothstep(.054,.092,ax));
		vec3 jersey = mix(pal[2].rgb,pal[3].rgb,max(collar,cuff_style ? cuff : max(upper_sleeve,cuff*.64)));
		float panel_edge = .133 + .053*smoothstep(1.14,1.43,y);
		float torso_side = smoothstep(panel_edge,panel_edge+.023,ax) * (1.-smoothstep(.031,.070,abs(z)));
		torso_side *= smoothstep(1.008,1.041,y)*(1.-smoothstep(1.37,1.455,y));
		jersey *= 1.-.14*torso_side;
		float thread_pos = y*110.;
		float thread_dashes = (1.-smoothstep(.22,.42,abs(fract(thread_pos)-.5))) * (1.-smoothstep(.2,.75,fwidth(thread_pos)));
		float stitch = (1.-smoothstep(.0016,.0049,abs(ax-panel_edge))) * (1.-smoothstep(.024,.064,abs(z)));
		stitch *= smoothstep(1.04,1.08,y)*(1.-smoothstep(1.34,1.44,y));
		jersey = mix(jersey,pal[3].rgb,.36*stitch*thread_dashes);
		float sleeve_seam = (1.-smoothstep(.001,.006,abs(ax-.387))) * smoothstep(1.32,1.40,y);
		jersey *= 1.-.17*sleeve_seam;
		float hem_seam = 1.-smoothstep(.002,.007,abs(y-1.03));
		jersey *= 1.-.12*hem_seam;
		vec2 uv_detail = clamp(vec2((x+.46)/.92,(1.58-y)/.62),vec2(.008),vec2(.992));
		float side_tile = tone_tile + (z < 0.0 ? 1.0 : 0.0);
		float fabric_mask = smoothstep(.036,.082,abs(z));
		float mapped = texture(kit_detail,vec2((side_tile+uv_detail.x)*.25,uv_detail.y)).r;
		jersey *= 1.0 + (mapped-.5)*.62*fabric_mask;
		vec3 bare = pal[0].rgb;
		c = mix(trousers*fabric,mix(bare,jersey*fabric,shirt),upper) * UV2.x;
		float u = .5-x/.30;
		float v = (1.48-y)/.37;
		if (has_number && u > .02 && u < .98 && v > .02 && v < .98 && z < -.038) {
			vec4 ink = texture(jersey_atlas, vec2((number_tile+u)/11.,v));
			c = mix(c,ink.rgb,ink.a*shirt*smoothstep(.038,.069,-z));
		}
	} else if (part_mode == 1) {
		skin = 1.0;
		vec3 detail = texture(face_tex,UV).rgb;
		vec3 tinted = detail * mix(vec3(1.), pal[0].rgb*1.5, .61);
		c = mix(pal[0].rgb,tinted,smoothstep(.48,.82,UV2.x));
	} else {
		c = pal[int(COLOR.r*16.0+.5)].rgb * COLOR.g;
	}
	ALBEDO = c;
	ROUGHNESS = mix(.86, .69, skin);
	// Diffuse wrap approximates shallow subsurface scattering on exposed skin.
	// This is fed by the scene light, rather than glowing in the dark.
	BACKLIGHT = vec3(.26, .083, .040) * skin;
	float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.6);
	RIM = .31 + .19 * skin;
	RIM_TINT = .32;
	EMISSION = mix(c, vec3(.94, .76, .59), .37) * .105 * fresnel;
}
