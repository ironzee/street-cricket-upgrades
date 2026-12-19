shader_type spatial;
render_mode cull_disabled;
uniform vec4 pal[10];
uniform sampler2D face_tex : source_color, filter_linear_mipmap;
uniform sampler2D jersey_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float number_tile = 0.0;
uniform bool has_number = true;
uniform bool cover_hands = false;
uniform bool cuff_style = false;
// 0: fitted body; 1: fitted head; 2: hair, headgear, or gloves.
uniform int part_mode = 0;
void fragment() {
	vec3 c;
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
		float piping = smoothstep(.137,.160,ax) * (1.0-smoothstep(.025,.052,abs(z))) * smoothstep(.126,.167,y);
		vec3 trousers = mix(pal[4].rgb,pal[3].rgb,.72*piping);
		trousers = mix(pal[5].rgb,trousers,smoothstep(.108,.124,y));
		float upper_sleeve = smoothstep(.166,.195,ax) * smoothstep(1.458,1.492,y) * .87;
		float cuff = smoothstep(.390,.403,ax) * (1.0-smoothstep(.417,.425,ax));
		float collar = smoothstep(-.021,-.011,y-neckline) * (1.0-smoothstep(.054,.092,ax));
		vec3 jersey = mix(pal[2].rgb,pal[3].rgb,max(collar,cuff_style ? cuff : max(upper_sleeve,cuff*.64)));
		vec3 bare = pal[0].rgb;
		c = mix(trousers,mix(bare,jersey,shirt),upper) * UV2.x;
		float u = .5-x/.30;
		float v = (1.48-y)/.37;
		if (has_number && u > .02 && u < .98 && v > .02 && v < .98 && z < -.038) {
			vec4 ink = texture(jersey_atlas, vec2((number_tile+u)/11.,v));
			c = mix(c,ink.rgb,ink.a*shirt*smoothstep(.038,.069,-z));
		}
	} else if (part_mode == 1) {
		vec3 detail = texture(face_tex,UV).rgb;
		vec3 tinted = detail * mix(vec3(1.), pal[0].rgb*1.5, .61);
		c = mix(pal[0].rgb,tinted,smoothstep(.48,.82,UV2.x));
	} else {
		c = pal[int(COLOR.r*16.0+.5)].rgb * COLOR.g;
	}
	ALBEDO = c;
	ROUGHNESS = .84;
	EMISSION = c * .11 * pow(1.0 - abs(dot(normalize(NORMAL),normalize(VIEW))),3.0);
}
