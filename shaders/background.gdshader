shader_type canvas_item;
// The screen background, behind every panel. Drawn in whole art pixels (3 screen px,
// like the user's border art), slow and faint so it never competes with the game.
// mode 0: a black night with small pixel stars that twinkle.
// mode 1: a faded rainbow swirl that turns and wanders slowly (Balatro-like).
// mode 2: daylight, a bright blue sky with slow pixel clouds.

uniform int mode = 0;
uniform vec2 size = vec2(1920.0, 1080.0);
uniform float px = 3.0;                 // one art pixel in screen pixels
uniform vec3 base = vec3(0.035, 0.03, 0.055);

// Night
uniform float star_cell = 22.0;         // art pixels per star cell
uniform float star_chance = 0.16;       // share of cells holding a star
uniform float star_bright = 0.5;        // brightest star (0..1 over the base)
uniform float twinkle_speed = 1.1;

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

vec3 night(vec2 ap) {
	vec3 col = base;
	vec2 cell = floor(ap / star_cell);
	// Look at this cell and its neighbours, so a star's cross can spill over an edge.
	for (int dx = -1; dx <= 1; dx++) {
		for (int dy = -1; dy <= 1; dy++) {
			vec2 c = cell + vec2(float(dx), float(dy));
			float h = hash(c);
			if (h > star_chance) continue;
			float h2 = hash(c + 17.1);
			float h3 = hash(c + 41.7);
			vec2 at = c * star_cell + floor(vec2(h2, h3) * (star_cell - 2.0)) + 1.0;
			vec2 d = abs(ap - at);
			float tw = 0.55 + 0.45 * sin(TIME * twinkle_speed * (0.6 + h2) + h3 * 6.28);
			float b = star_bright * (0.35 + 0.65 * h3) * tw;
			float s = 0.0;
			if (d.x < 0.5 && d.y < 0.5) s = 1.0;                         // the star pixel
			else if (h2 > 0.7 && d.x + d.y < 1.5) s = 0.45 * tw;          // a few get a small cross
			if (s > 0.0) {
				vec3 tint = mix(vec3(0.85, 0.88, 1.0), vec3(1.0, 0.92, 0.75), h2);
				col = max(col, base + tint * b * s);
			}
		}
	}
	return col;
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
