shader_type canvas_item;
// The screen background, behind every panel. Drawn in whole art pixels (3 screen px,
// like the user's border art), slow and faint so it never competes with the game.
// mode 0: the night sky (Handoff 2, 8d, ported from art/mockups/night_sky_preview.py): a
//         banded navy-to-violet gradient, twinkling stars (the brighter ones glow), dark
//         clouds drifting right with a lighter top rim, and a rare shooting star.
// mode 1: a faded rainbow swirl that turns and wanders slowly (Balatro-like).
// mode 2: daylight, a bright blue sky with slow pixel clouds.

uniform int mode = 0;
uniform vec2 size = vec2(1920.0, 1080.0);
uniform float px = 3.0;                 // one art pixel in screen pixels
uniform vec3 base = vec3(0.035, 0.03, 0.055);

// Night sky (mode 0). Art pixels; the reference grid is 640 x 360.
uniform vec3 sky_top_n = vec3(0.0275, 0.0353, 0.1176);
uniform vec3 sky_mid_n = vec3(0.1255, 0.0627, 0.2353);
uniform vec3 sky_bot_n = vec3(0.0784, 0.0941, 0.2824);
uniform float sky_bands = 7.0;
uniform float sky_dither = 0.5;        // share of each band that dithers into the next one (0 = hard edges)
uniform float star_count = 230.0;       // stars on a 640 x 360 grid (scaled with the grid)
uniform float star_cell = 30.0;         // one star at most per cell this many art px wide
uniform float star_glow_share = 0.45;   // the brighter ones glow (a cross and a halo)
uniform vec3 star_cool = vec3(0.8431, 0.8824, 1.0000);
uniform vec3 star_warm = vec3(1.0000, 0.9255, 0.7451);
uniform float cloud_drift = 1.4;        // art px per second, to the right
uniform float cloud_edge = 0.585;       // noise above this is cloud
uniform float cloud_core_edge = 0.665;  // ... and above this its dense core
uniform vec3 cloud_col = vec3(0.0353, 0.0314, 0.1020);
uniform float cloud_mix = 0.78;
uniform vec3 core_col = vec3(0.0196, 0.0196, 0.0706);
uniform float core_mix = 0.5;
uniform vec3 rim_col = vec3(0.2275, 0.1490, 0.4078);
uniform float rim_mix = 0.5;
uniform float shoot_every = 60.0;       // seconds between shooting stars
uniform float shoot_time = 1.1;         // seconds one takes to cross
uniform float shoot_tail = 14.0;        // tail length in art px
uniform bool show_stars = true;          // layer switches (the sky gradient is always drawn)
uniform bool show_clouds = true;
uniform bool show_shooting_star = true;

// Swirl
uniform float swirl_strength = 0.16;    // how much colour shows through (keep it faint)
uniform float swirl_speed = 0.035;
uniform float swirl_twist = 3.2;
uniform float colour_steps = 6.0;       // posterised bands, so it reads as pixel art

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec3 hue(float h) {
	return clamp(abs(mod(h * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
}

vec3 swirl(vec2 ap) {
	vec2 res = size / px;
	vec2 uv = (ap - res * 0.5) / res.y;
	float t = TIME * swirl_speed;
	// The centre wanders slowly, so the swirl never sits still.
	uv += 0.18 * vec2(sin(t * 1.3), cos(t * 0.9));
	float r = length(uv);
	float a = atan(uv.y, uv.x) + swirl_twist * r - t * 6.0;
	vec2 w = vec2(cos(a), sin(a)) * r;
	// A few layers of slow waves, warped by the swirl.
	float v = 0.0;
	v += sin(w.x * 5.0 + t * 7.0);
	v += sin(w.y * 6.0 - t * 5.0 + sin(w.x * 3.0));
	v += sin((w.x + w.y) * 4.0 + t * 3.0);
	v = v / 6.0 + 0.5;
	v = floor(v * colour_steps) / colour_steps;                     // pixel-art bands
	vec3 c = hue(fract(v + t * 0.5));
	float fade = swirl_strength * (0.6 + 0.4 * smoothstep(1.1, 0.1, r));
	return mix(base, c, fade);
}

// Daylight (mode 2): a clear blue sky, lighter toward the bottom, with pixel clouds
// drifting slowly to the right. Full brightness: no dark overlay.
uniform vec3 sky_top = vec3(0.24, 0.55, 0.93);
uniform vec3 sky_bottom = vec3(0.58, 0.81, 1.0);
uniform float cloud_speed = 1.6;       // art pixels per second
uniform float cloud_scale = 0.012;     // smaller = bigger clouds
uniform float cloud_cover = 0.56;      // higher = fewer clouds

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * vnoise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

float clouds_at(vec2 ap) {
	float x = (ap.x - TIME * cloud_drift) * 0.013;
	float y = ap.y * 0.034;
	return fbm(vec2(x, y)) * 0.8 + fbm(vec2(x * 2.1 + 7.0, y * 2.1)) * 0.2;
}

float bayer4(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int m[16] = int[](0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5);
	return (float(m[y * 4 + x]) + 0.5) / 16.0;
}

vec3 night(vec2 ap) {
	vec2 res = size / px;
	// Sky: a vertical gradient in bands; the end of each band dithers into the next (4x4 Bayer).
	float fy = clamp(ap.y / res.y, 0.0, 0.999) * sky_bands;
	float band = floor(fy);
	float edge = (fract(fy) - (1.0 - sky_dither)) / max(sky_dither, 0.001);
	if (edge > bayer4(ap) && band < sky_bands - 1.0) band += 1.0;
	float yy = band / sky_bands;
	vec3 col = mix(mix(sky_top_n, sky_mid_n, clamp(yy * 2.0, 0.0, 1.0)), sky_bot_n, clamp(yy * 2.0 - 1.0, 0.0, 1.0));
	// Stars: at most one per cell; look at the neighbours too, so a glow can spill over.
	float chance = star_count * star_cell * star_cell / (640.0 * 360.0);
	vec2 cell = floor(ap / star_cell);
	vec3 st = vec3(0.0);
	for (int dx = -1; dx <= 1 && show_stars; dx++) {
		for (int dy = -1; dy <= 1; dy++) {
			vec2 c = cell + vec2(float(dx), float(dy));
			if (hash(c) > chance) continue;
			float h2 = hash(c + 17.1);
			float h3 = hash(c + 41.7);
			float sb = hash(c + 73.3);
			vec2 at = c * star_cell + floor(vec2(h2, h3) * (star_cell - 4.0)) + 2.0;
			vec2 d = ap - at;
			float tw = 0.6 + 0.4 * sin(TIME * (0.5 + h3) * 1.6 + h2 * 6.28);
			float b = (0.5 + 0.8 * sb) * tw;
			vec3 tint = hash(c + 5.5) > 0.5 ? star_cool : star_warm;
			float k = 0.0;
			vec2 a = abs(d);
			if (a.x < 0.5 && a.y < 0.5) k = 1.0;
			else if (sb > 1.0 - star_glow_share) {
				if (a.x + a.y < 1.5 && (a.x < 0.5 || a.y < 0.5)) k = 0.55;          // the cross
				else if (a.x > 0.5 && a.x < 1.5 && a.y > 0.5 && a.y < 1.5) k = 0.18;   // diagonals
				else if ((a.x > 1.5 && a.x < 2.5 && a.y < 0.5) || (a.y > 1.5 && a.y < 2.5 && a.x < 0.5)) k = 0.2;   // two steps out
			}
			st = max(st, tint * b * k);
		}
	}
	col = clamp(col + st, 0.0, 1.0);
	// Clouds: dark, drifting right; a dense core; a thin lighter rim along each top edge.
	float n = clouds_at(ap);
	if (show_clouds && n > cloud_edge) {
		col = mix(col, cloud_col, cloud_mix);
		if (n > cloud_core_edge) col = mix(col, core_col, core_mix);
		if (clouds_at(ap - vec2(0.0, 2.0)) <= cloud_edge) col = mix(col, rim_col, rim_mix);
	}
	// A shooting star: top right to lower left, once every shoot_every seconds.
	float idx = floor(TIME / shoot_every);
	float ph = (TIME - idx * shoot_every) / shoot_time;
	if (show_shooting_star && ph <= 1.0) {
		vec2 start = vec2(res.x * (0.55 + 0.35 * hash(vec2(idx, 3.1))), res.y * 0.33 * hash(vec2(idx, 9.7)));
		vec2 dir = normalize(vec2(-1.0, 0.55));
		vec2 head = start + dir * ph * res.x * 0.3;
		for (int k = 0; k < 14; k++) {
			if (float(k) >= shoot_tail) break;
			vec2 p = floor(head - dir * float(k) * 1.8 + 0.5);
			if (abs(ap.x - p.x) < 0.5 && abs(ap.y - p.y) < 0.5) {
				float a2 = pow(1.0 - float(k) / shoot_tail, 1.6) * (1.0 - abs(ph - 0.5) * 0.6);
				col = max(col, vec3(1.0, 0.973, 0.882) * a2);
			}
		}
	}
	return col;
}

vec3 daylight(vec2 ap) {
	vec2 res = size / px;
	float y = clamp(ap.y / res.y, 0.0, 1.0);
	vec3 col = mix(sky_top, sky_bottom, floor(y * 8.0) / 8.0);   // banded, like pixel art
	vec2 p = (ap - vec2(TIME * cloud_speed, 0.0)) * cloud_scale * vec2(0.55, 1.0);   // wide, flat clouds
	float n = fbm(p);
	if (n > cloud_cover) {
		// Shade from below: the cloud a little higher up is the lit top.
		float above = fbm(p - vec2(0.0, 2.0 * cloud_scale));
		vec3 white = vec3(1.0);
		vec3 shade = vec3(0.80, 0.88, 0.98);
		col = above > cloud_cover ? white : shade;
		if (n < cloud_cover + 0.025)
			col = mix(col, vec3(0.86, 0.93, 1.0), 0.6);   // soft rim
		if (above <= cloud_cover && n > cloud_cover + 0.04)
			col = white;
	}
	return col;
}

uniform vec2 rect_pos = vec2(0.0);           // where this rect sits on screen (a window shows its part of the sky)
uniform vec2 rect_size = vec2(1920.0, 1080.0);

void fragment() {
	vec2 ap = floor((rect_pos + UV * rect_size) / px);   // the art pixel this screen pixel belongs to
	COLOR = vec4(mode == 0 ? night(ap) : mode == 1 ? swirl(ap) : daylight(ap), 1.0);
}
