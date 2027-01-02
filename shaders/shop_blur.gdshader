shader_type canvas_item;
// Behind the shop (user, 2027-01-02): the whole screen a bit blurred and dark, except `keep`
// (the pyramid's panel, in screen pixels), which stays as it is.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec4 keep = vec4(30.0, 18.0, 690.0, 1062.0);   // left, top, right, bottom
uniform float spread = 3.0;   // how far apart the samples are, in pixels
uniform float dark = 0.6;

void fragment() {
	vec2 at = UV * vec2(1920.0, 1080.0);
	vec2 in_edge = min(at - keep.xy, keep.zw - at);
	// The border art's rounded corners are left out.
	if (min(in_edge.x, in_edge.y) >= 0.0 && in_edge.x + in_edge.y >= 9.0) {
		discard;
	}
	vec2 px = vec2(1.0) / vec2(1920.0, 1080.0);
	vec3 sum = vec3(0.0);
	float all = 0.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			float w = exp(-float(x * x + y * y) / 4.0);
			sum += textureLod(screen_tex, SCREEN_UV + vec2(float(x), float(y)) * px * spread, 1.0).rgb * w;
			all += w;
		}
	}
	COLOR.rgb = sum / all * (1.0 - dark);
}
