class_name RecordingBadge
extends PanelContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := UiKit.box_style(Color("#10264ad9"), 13)
	style.content_margin_left = 30
	style.content_margin_right = 11
	style.content_margin_top = 4
	style.content_margin_bottom = 5
	add_theme_stylebox_override("panel", style)
	add_child(UiKit.label("REC", 16, Color.WHITE, UiKit.font_bold()))


func _draw() -> void:
	draw_circle(Vector2(16, size.y * 0.5), 4.8, Color("#ff5d58"), true, -1.0, true)
