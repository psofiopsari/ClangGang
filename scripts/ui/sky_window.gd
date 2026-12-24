class_name SkyWindow
extends ColorRect
## A see-through window: shows the part of the moving sky behind it, drawn under its parent.

var _mat := ShaderMaterial.new()


func _init() -> void:
	show_behind_parent = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	color = Color.BLACK
	_mat.shader = load("res://shaders/sky_window.gdshader")


func _process(_d: float) -> void:
	if not is_visible_in_tree():
		return
	var see := not Ui.PLAIN_BLACK and NightSky.current != null
	material = _mat if see else null
	if see:
		_mat.set_shader_parameter("sky", NightSky.current.get_texture())
		_mat.set_shader_parameter("rect_pos", get_global_rect().position)
		_mat.set_shader_parameter("rect_size", size)
