shader_type sky;
render_mode use_debanding;

uniform vec3 c_top : source_color;
uniform vec3 c_mid : source_color;
uniform vec3 c_hor : source_color;
uniform vec3 c_below : source_color;
uniform vec3 sun_dir;
uniform vec3 sun_col : source_color;
uniform vec3 halo_col : source_color;
uniform float sun_size = 0.045;
uniform float sun_vis = 1.0;
uniform float halo_amt = 1.0;
uniform vec3 moon_dir;
uniform float moon_vis = 0.0;
uniform float star_vis = 0.0;
uniform vec3 cl_lit : source_color;
uniform vec3 cl_base : source_color;
uniform vec3 cl_shadow : source_color;
uniform float cl_cover = 0.5;
uniform float cl_speed = 0.012;
uniform float cl_alpha = 1.0;
uniform float cirrus_amt = 0.5;
uniform bool nyc_plate_on = false;
uniform sampler2D nyc_plate : source_color, filter_linear_mipmap, repeat_disable;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float hash3(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm4(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}
float fbm3(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 3; i++) {
		v += a * vnoise(p);
		p = p * 2.1 + vec2(5.3, 11.7);
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float y = d.y;
	// gradient: horizon -> mid -> top, ground below
	float t1 = smoothstep(0.0, 0.22, y);
	float t2 = smoothstep(0.15, 0.85, y);
	vec3 col = mix(c_hor, c_mid, t1);
	col = mix(col, c_top, t2);
	col = mix(col, c_below, smoothstep(0.0, -0.25, y));

	float sd = max(dot(d, normalize(sun_dir)), 0.0);
	// wide warm haze around the sun and along the horizon
	float haze = pow(sd, 3.0) * 0.55 + pow(sd, 10.0) * 0.5;
	col += halo_col * haze * halo_amt * smoothstep(-0.1, 0.1, y + 0.1);
	col += halo_col * 0.25 * halo_amt * exp(-abs(y) * 9.0) * (0.4 + 0.6 * pow(sd, 2.0));

	// stars
	if (star_vis > 0.01 && y > 0.0) {
		vec3 q = d * 70.0;
		vec3 id = floor(q);
		vec3 f = fract(q) - 0.5;
		float h = hash3(id);
		vec3 off = vec3(hash3(id + 3.1), hash3(id + 7.7), hash3(id + 1.9)) - 0.5;
		float dist = length(f - off * 0.5);
		float on = step(0.93, h);
		float sz = mix(0.07, 0.17, hash3(id + 9.0));
		float tw = 0.75 + 0.25 * sin(TIME * (1.5 + h * 5.0) + h * 40.0);
		float s = on * smoothstep(sz, 0.0, dist) * tw;
		// a few big sparkly stars
		float big = step(0.992, h);
		s += big * smoothstep(0.3, 0.0, dist) * 0.5 * tw;
		col += vec3(0.9, 0.93, 1.0) * s * star_vis * smoothstep(0.02, 0.2, y);
	}

	// sun disc
	if (sun_vis > 0.01) {
		float disc = smoothstep(cos(sun_size * 1.12), cos(sun_size), sd);
		float core = smoothstep(cos(sun_size * 3.0), cos(sun_size), sd);
		col += sun_col * core * 0.5 * sun_vis;
		col = mix(col, sun_col * 1.25, disc * sun_vis);
	}
	// moon
	float md = max(dot(d, normalize(moon_dir)), 0.0);
	if (moon_vis > 0.01) {
		float msz = 0.055;
		float disc = smoothstep(cos(msz * 1.05), cos(msz), md);
		// crescent-ish phase: second offset disc cuts a shadow
		vec3 mr = normalize(cross(vec3(0, 1, 0), normalize(moon_dir)));
		vec3 mu = cross(normalize(moon_dir), mr);
		vec3 sh = normalize(moon_dir + mr * 0.028 + mu * 0.01);
		float cut = smoothstep(cos(msz * 0.98), cos(msz * 0.88), max(dot(d, sh), 0.0));
		float lit = disc * (1.0 - cut * 0.82);
		vec2 mp = vec2(dot(d, mr), dot(d, mu)) * 55.0;
		float crater = 0.88 + 0.12 * vnoise(mp * 3.0);
		col += vec3(0.55, 0.62, 0.9) * pow(md, 14.0) * 0.65 * moon_vis;
		col += vec3(0.4, 0.5, 0.85) * pow(md, 90.0) * 0.5 * moon_vis;
		// #203: moon halo - a soft ice-halo ring around the disc, night only
		float ring = smoothstep(0.9950, 0.9968, md) * (1.0 - smoothstep(0.9968, 0.9982, md));
		col += vec3(0.60, 0.68, 0.90) * ring * 0.75 * moon_vis;
		col = mix(col, vec3(1.0, 0.98, 0.9) * crater * 1.15, lit * moon_vis);
	}

	// clouds: two painted layers on a dome, drifting
	if (y > -0.02) {
		float h = max(y, 0.0) + 0.16;
		vec2 uv = d.xz / h;
		vec2 sdir = normalize(sun_dir.xz + vec2(0.0001));
		float fade = smoothstep(-0.02, 0.12, y);
		vec3 acc = col;
		// layer 1: big cumulus, lit rims
		{
			vec2 p = uv * 0.8 + vec2(TIME * cl_speed, 3.0);
			float n = fbm4(p * vec2(1.0, 1.7));
			float thr = 1.0 - cl_cover * 0.95;
			float cov = smoothstep(thr, thr + 0.10, n);
			float nl = fbm4((p + sdir * 0.07) * vec2(1.0, 1.7));
			float rim = clamp((n - nl) * 9.0 + (1.0 - smoothstep(thr, thr + 0.28, n)) * 0.4, 0.0, 1.0);
			float thick = smoothstep(thr, thr + 0.35, n);
			vec3 cc = mix(cl_base, cl_shadow, thick * 0.85);
			// painterly bands
			cc = mix(cc, cl_lit, smoothstep(0.25, 0.75, rim) * (1.0 - thick * 0.4));
			cc += halo_col * pow(sd, 6.0) * 0.35 * (1.0 - thick);
			acc = mix(acc, cc, cov * fade * cl_alpha);
		}
		// layer 2: higher streaky cirrus
		{
			vec2 p = uv * vec2(0.35, 1.3) + vec2(TIME * cl_speed * 1.8, 8.0);
			float n = fbm3(p * vec2(1.0, 3.2));
			float cov = smoothstep(0.50, 0.78, n) * cirrus_amt * smoothstep(0.1, 0.3, y);
			float nl = fbm3((p + sdir * 0.05) * vec2(1.0, 3.2));
			float rim = clamp((n - nl) * 8.0, 0.0, 1.0);
			vec3 cc = mix(cl_base, cl_lit, 0.4 + 0.6 * rim);
			acc = mix(acc, cc, cov * cl_alpha * 0.8);
		}
		col = acc;
	}
	if (nyc_plate_on) {
		// Non-panoramic original plate: feather its front vista into the wraparound sky.
		float az = atan(d.x, -d.z);
		float el = asin(clamp(d.y, -1.0, 1.0));
		vec2 uv = vec2(0.50 + az/2.15, 0.84 - el/0.81);
		float edge = (1.0-smoothstep(0.33,0.50,abs(uv.x-0.5)))
			* smoothstep(0.0,0.12,uv.y) * (1.0-smoothstep(0.82,1.0,uv.y));
		col = mix(col,texture(nyc_plate,uv).rgb,edge);
	}
	COLOR = col;
}
