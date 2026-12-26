extends HBoxContainer
## A numeric gauge with a delayed trailing segment on damage.
var _fill: ProgressBar
var _trail: ProgressBar
var _amount: Label
var _tween: Tween

func _init(caption: String, color: Color, width: float) -> void:
	alignment = ALIGNMENT_CENTER
	add_theme_constant_override("separation", 8)
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", 15)
	add_child(label)
	_trail = _meter(Color("ffe4a3"))
	_trail.size_flags_vertical = SIZE_SHRINK_CENTER
	_trail.custom_minimum_size = Vector2(width, 10)
	var base := StyleBoxFlat.new()
	base.bg_color = Color("343e50")
	_trail.add_theme_stylebox_override("background", base)
	add_child(_trail)
	_fill = _meter(color)
	_fill.set_anchors_preset(PRESET_FULL_RECT)
	_trail.add_child(_fill)
	_amount = Label.new()
	_amount.custom_minimum_size.x = 62
	_amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_amount.add_theme_font_size_override("font_size", 16)
	add_child(_amount)

func _meter(col: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", StyleBoxEmpty.new())
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	bar.add_theme_stylebox_override("fill", fill)
	return bar

func set_amount(current: int, limit: int, animate := false) -> void:
	visible = limit > 0
	_amount.text = "%d/%d" % [current, limit]
	if _tween:
		_tween.kill()
	_fill.max_value = limit
	_trail.max_value = limit
	_fill.value = current
	if animate and _trail.value > current:
		_tween = create_tween()
		_tween.tween_interval(0.13)
		_tween.tween_property(_trail, "value", float(current), 0.33).set_trans(Tween.TRANS_QUAD)
	else:
		_trail.value = current
