shader_type canvas_item;
// A window onto the screen background: shows the part of NightSky's picture that lies
// under this rect (the pyramid slots look through to the sky).
uniform sampler2D sky : filter_nearest;
uniform vec2 rect_pos = vec2(0.0);
uniform vec2 rect_size = vec2(1920.0, 1080.0);
uniform vec2 screen = vec2(1920.0, 1080.0);

void fragment() {
	COLOR = vec4(texture(sky, (rect_pos + UV * rect_size) / screen).rgb, 1.0);
}
