class_name Device
## What differs between a phone and a desktop: bigger controls, and margins that keep
## clear of notches and rounded corners.

const PHONE_SCALE := 1.2

## A phone or tablet, or a desktop pretending to be one (-- --phone).
static func phone() -> bool:
	return OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args()

static func apply(window: Window) -> void:
	window.content_scale_factor = PHONE_SCALE if phone() else 1.0

## Keep a full-screen control inside the part of the screen nothing covers.
static func fit(root: Control) -> void:
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not phone():
		return
	var l := 0.0
	var t := 0.0
	var r := 0.0
	var b := 0.0
	if OS.has_feature("mobile"):
		var safe := DisplayServer.get_display_safe_area()
		var size := DisplayServer.window_get_size()
		if size.x > 0 and safe.size.x > 0:
			# Screen pixels to interface units.
			var k := root.get_viewport_rect().size.x / float(size.x)
			l = maxf(0.0, safe.position.x) * k
			t = maxf(0.0, safe.position.y) * k
			r = maxf(0.0, size.x - safe.end.x) * k
			b = maxf(0.0, size.y - safe.end.y) * k
	else:
		l = 40.0
		r = 40.0
		b = 12.0
	root.offset_left = l
	root.offset_top = t
	root.offset_right = -r
	root.offset_bottom = -b
