shader_type canvas_item;
// A CRT screen over the whole game (Main adds it on top; C toggles it). In order:
// curved glass, a touch of colour fringing at the edges, scanlines lined up with the
// art pixels (one per art row, the game is drawn at 3x), an aperture grille (the
// red/green/blue stripes of a Trinitron), glow that bleeds out of bright things,
// a soft vignette and rounded dark corners, faint flicker, grain and a slow
// rolling band. Every strength is a uniform below.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;

uniform float curvature : hint_range(0.0, 0.2) = 0.06;        // how round the glass is
uniform float corner_radius : hint_range(0.0, 0.1) = 0.035;   // rounded bezel corners
uniform float scan_lines = 360.0;                             // 1080 / 3 = one per art row
uniform float scan_strength : hint_range(0.0, 1.0) = 0.42;
uniform float mask_strength : hint_range(0.0, 1.0) = 0.22;    // aperture grille
uniform float glow_strength : hint_range(0.0, 2.0) = 0.55;
uniform float fringe : hint_range(0.0, 4.0) = 1.4;            // colour split, in px at the edge
uniform float vignette : hint_range(0.0, 1.0) = 0.32;
uniform float flicker : hint_range(0.0, 0.1) = 0.012;
uniform float grain : hint_range(0.0, 0.2) = 0.025;
uniform float roll_strength : hint_range(0.0, 0.2) = 0.035;   // the slow band rolling down
uniform float brightness : hint_range(0.5, 2.0) = 1.22;       // makes up for scanlines and mask

vec2 bend(vec2 uv) {
	vec2 c = uv * 2.0 - 1.0;
	vec2 off = c.yx * c.yx * curvature;
	c *= 1.0 + off;
	return c * 0.5 + 0.5;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 uv = bend(SCREEN_UV);

	// Outside the glass, and the rounded corners of the tube: black.
	vec2 q = abs(uv - 0.5) - (0.5 - corner_radius);
	float corner = length(max(q, 0.0)) - corner_radius;
	float inside = 1.0 - smoothstep(-0.002, 0.002, corner);
	if (inside <= 0.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
	} else {
		// Colour fringing, growing toward the edges.
		vec2 dir = uv - 0.5;
		vec2 shift = dir * fringe * 2.0 * SCREEN_PIXEL_SIZE * length(dir) * 2.0;
		vec3 col;
		col.r = textureLod(screen_tex, uv + shift, 0.0).r;
		col.g = textureLod(screen_tex, uv, 0.0).g;
		col.b = textureLod(screen_tex, uv - shift, 0.0).b;

		// Glow: blurred copies (mipmaps) of the bright parts, added back.
		vec3 blur = textureLod(screen_tex, uv, 2.0).rgb * 0.5
			+ textureLod(screen_tex, uv, 3.5).rgb * 0.35
			+ textureLod(screen_tex, uv, 5.0).rgb * 0.15;
		vec3 glow = max(blur - 0.18, 0.0) * glow_strength;

		// Scanlines: each art row is a bright beam, dimmer between rows. Bright
		// colours bloom wider, so they lose less to the gaps (like a real beam).
		float row = uv.y * scan_lines;
		float beam = 0.5 - 0.5 * cos(row * 6.2831853);
		float lum = dot(col, vec3(0.299, 0.587, 0.114));
		float width = mix(1.0, 0.45, clamp(lum, 0.0, 1.0));
		float scan = mix(1.0 - scan_strength, 1.0, pow(beam, width));

		// Aperture grille: red, green, blue stripes, one per screen pixel column.
		float px = mod(floor(uv.x * res.x), 3.0);
		vec3 mask = vec3(1.0 - mask_strength);
		if (px < 1.0) { mask.r = 1.0; } else if (px < 2.0) { mask.g = 1.0; } else { mask.b = 1.0; }

		col = col * scan * mask * brightness + glow;

		// Slow rolling band and faint flicker.
		float roll = smoothstep(0.0, 0.06, fract(uv.y * 0.6 - TIME * 0.08)) * (1.0 - smoothstep(0.06, 0.12, fract(uv.y * 0.6 - TIME * 0.08)));
		col *= 1.0 + roll * roll_strength;
		col *= 1.0 - flicker * (0.5 + 0.5 * sin(TIME * 59.0));

		// Grain.
		col += (hash(uv * res + fract(TIME) * 100.0) - 0.5) * grain;

		// Vignette.
		vec2 v = uv * (1.0 - uv);
		float vig = pow(clamp(v.x * v.y * 16.0, 0.0, 1.0), vignette);
		col *= vig;

		COLOR = vec4(col * inside, 1.0);
	}
}
