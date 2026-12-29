extends Control
## Schermata Informazioni: testo fittizio, crediti e licenze di terzi (scripts/ui/credits_view.gd).

func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.04, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 60
	box.offset_right = -60
	box.offset_top = 40
	box.offset_bottom = -40
	add_child(box)
	var t := Label.new()
	t.text = tr("ABOUT_TITLE")
	t.add_theme_font_size_override("font_size", 40)
	box.add_child(t)
	box.add_child(preload("res://scripts/ui/credits_view.gd").header())
	var head := tr("ABOUT_TEXT") + "\n\n" + tr("ABOUT_CREDIT") + "\n" + tr("ABOUT_CREDIT_MODELS") + "\n\n"
	box.add_child(preload("res://scripts/ui/credits_view.gd").scroll(head, 24))
	var b := Button.new()
	b.text = tr("ABOUT_BACK")
	b.custom_minimum_size = Vector2(0, 70)
	b.add_theme_font_size_override("font_size", 30)
	b.pressed.connect(func(): visible = false)
	box.add_child(b)
