extends Control
class_name AdjustmentPanelUI

## Standalone right-side 3D Video Adjustment window (independent of the main UI).
## Provides Brightness, Hue, Saturation, H Offset, and Zoom sliders, each with
## "-", "+", and a per-slider Reset icon button on the right edge.

const I18nScript := preload("res://scripts/i18n.gd")

var controller: PlayerController = null
var _lang: String = "en"
var _tr_bindings: Array[Dictionary] = []

var _brightness_slider: HSlider
var _brightness_val: Label
var _hue_slider: HSlider
var _hue_val: Label
var _sat_slider: HSlider
var _sat_val: Label
var _hoff_slider: HSlider
var _hoff_val: Label
var _zoom_slider: HSlider
var _zoom_val: Label

var _reset_icon: ImageTexture = null

func _ready() -> void:
	_build_theme()
	_reset_icon = _make_reset_icon()
	_build_ui()

func _tr(key: String, args: Array = []) -> String:
	return I18nScript.t(_lang, key, args)

func _bind_tr(node: Object, key: String, prop: String = "text") -> void:
	_tr_bindings.append({ "node": node, "key": key, "prop": prop })
	node.set(prop, _tr(key))

func set_language(lang: String) -> void:
	_lang = I18nScript.normalize_lang(lang)
	for b in _tr_bindings:
		var node: Object = b["node"]
		if is_instance_valid(node):
			node.set(str(b["prop"]), _tr(str(b["key"])))

func attach_controller(pc: PlayerController) -> void:
	controller = pc
	pc.player_controls_synced.connect(_sync_controls)
	pc.language_changed.connect(set_language)
	set_language(pc.language)
	_sync_controls()

func _build_theme() -> void:
	var th := Theme.new()
	th.default_font = I18nScript.build_multilingual_font()
	th.default_font_size = 19

	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.16, 0.21, 0.30, 0.96)
	btn_norm.corner_radius_top_left = 9
	btn_norm.corner_radius_top_right = 9
	btn_norm.corner_radius_bottom_left = 9
	btn_norm.corner_radius_bottom_right = 9
	btn_norm.content_margin_left = 8
	btn_norm.content_margin_right = 8
	btn_norm.content_margin_top = 6
	btn_norm.content_margin_bottom = 6
	btn_norm.border_width_top = 1
	btn_norm.border_width_bottom = 1
	btn_norm.border_width_left = 1
	btn_norm.border_width_right = 1
	btn_norm.border_color = Color(0.30, 0.40, 0.54, 0.80)

	var btn_hover := btn_norm.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.24, 0.34, 0.48, 1.0)
	btn_hover.border_color = Color(0.38, 0.80, 1.0, 0.96)

	var btn_press := btn_norm.duplicate() as StyleBoxFlat
	btn_press.bg_color = Color(0.18, 0.50, 0.82, 1.0)
	btn_press.border_color = Color(0.55, 0.90, 1.0, 1.0)

	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("focus", "Button", btn_hover)
	th.set_color("font_color", "Button", Color(0.95, 0.97, 1.0))
	th.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0))
	th.set_color("font_pressed_color", "Button", Color(1.0, 1.0, 1.0))

	# Crisp VR-friendly HSlider track + grabber
	var sl_bg := StyleBoxFlat.new()
	sl_bg.bg_color = Color(0.14, 0.19, 0.28, 0.95)
	sl_bg.corner_radius_top_left = 5
	sl_bg.corner_radius_top_right = 5
	sl_bg.corner_radius_bottom_left = 5
	sl_bg.corner_radius_bottom_right = 5
	sl_bg.content_margin_top = 5
	sl_bg.content_margin_bottom = 5

	var sl_fill := StyleBoxFlat.new()
	sl_fill.bg_color = Color(0.25, 0.68, 0.96, 0.96)
	sl_fill.corner_radius_top_left = 5
	sl_fill.corner_radius_top_right = 5
	sl_fill.corner_radius_bottom_left = 5
	sl_fill.corner_radius_bottom_right = 5
	sl_fill.content_margin_top = 5
	sl_fill.content_margin_bottom = 5

	var sl_fill_hl := sl_fill.duplicate() as StyleBoxFlat
	sl_fill_hl.bg_color = Color(0.40, 0.80, 1.0, 1.0)

	th.set_stylebox("slider", "HSlider", sl_bg)
	th.set_stylebox("grabber_area", "HSlider", sl_fill)
	th.set_stylebox("grabber_area_highlight", "HSlider", sl_fill_hl)

	theme = th

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := PanelContainer.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.06, 0.085, 0.13, 0.95)
	bg_style.corner_radius_top_left = 20
	bg_style.corner_radius_top_right = 20
	bg_style.corner_radius_bottom_left = 20
	bg_style.corner_radius_bottom_right = 20
	bg_style.border_width_top = 2
	bg_style.border_width_bottom = 2
	bg_style.border_width_left = 2
	bg_style.border_width_right = 2
	bg_style.border_color = Color(0.32, 0.72, 1.0, 0.80)
	bg_style.content_margin_left = 20
	bg_style.content_margin_right = 20
	bg_style.content_margin_top = 16
	bg_style.content_margin_bottom = 18
	bg.add_theme_stylebox_override("panel", bg_style)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	bg.add_child(vbox)

	# --- HEADER ---
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)

	var title_lbl := Label.new()
	_bind_tr(title_lbl, "adj_title")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", Color(0.42, 0.84, 1.0))
	hdr.add_child(title_lbl)

	var reset_all_btn := Button.new()
	_bind_tr(reset_all_btn, "adj_reset")
	reset_all_btn.icon = _reset_icon
	reset_all_btn.add_theme_constant_override("h_separation", 6)
	reset_all_btn.custom_minimum_size = Vector2(110, 40)
	reset_all_btn.add_theme_font_size_override("font_size", 17)
	reset_all_btn.pressed.connect(func():
		if controller:
			controller.reset_video_adjustments()
		_sync_controls()
	)
	hdr.add_child(reset_all_btn)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(44, 40)
	close_btn.add_theme_font_size_override("font_size", 19)
	var close_style := StyleBoxFlat.new()
	close_style.bg_color = Color(0.55, 0.16, 0.18, 0.95)
	close_style.corner_radius_top_left = 9
	close_style.corner_radius_top_right = 9
	close_style.corner_radius_bottom_left = 9
	close_style.corner_radius_bottom_right = 9
	close_style.border_width_top = 1
	close_style.border_width_bottom = 1
	close_style.border_width_left = 1
	close_style.border_width_right = 1
	close_style.border_color = Color(0.95, 0.42, 0.44, 0.85)
	var close_hover := close_style.duplicate() as StyleBoxFlat
	close_hover.bg_color = Color(0.74, 0.22, 0.24, 1.0)
	close_btn.add_theme_stylebox_override("normal", close_style)
	close_btn.add_theme_stylebox_override("hover", close_hover)
	close_btn.add_theme_stylebox_override("pressed", close_hover)
	close_btn.pressed.connect(func():
		if controller:
			controller.set_adjustment_open(false)
	)
	hdr.add_child(close_btn)

	var sep := ColorRect.new()
	sep.color = Color(0.28, 0.56, 0.82, 0.35)
	sep.custom_minimum_size = Vector2(0, 2)
	vbox.add_child(sep)

	# --- 5 ADJUSTMENT ROWS ---
	var br_pair := _add_slider_row(vbox, "adj_brightness", -0.5, 0.5, 0.02, 0.0, func(v: float):
		if _brightness_val:
			_brightness_val.text = "%+d%%" % int(round(v * 100.0))
		if controller:
			controller.set_video_brightness(v)
	)
	_brightness_slider = br_pair[0]
	_brightness_val = br_pair[1]

	var hue_pair := _add_slider_row(vbox, "adj_hue", -180.0, 180.0, 2.0, 0.0, func(v: float):
		if _hue_val:
			_hue_val.text = "%+d°" % int(round(v))
		if controller:
			controller.set_video_hue(v)
	)
	_hue_slider = hue_pair[0]
	_hue_val = hue_pair[1]

	var sat_pair := _add_slider_row(vbox, "adj_saturation", 0.0, 2.0, 0.05, 1.0, func(v: float):
		if _sat_val:
			_sat_val.text = "%d%%" % int(round(v * 100.0))
		if controller:
			controller.set_video_saturation(v)
	)
	_sat_slider = sat_pair[0]
	_sat_val = sat_pair[1]

	var hoff_pair := _add_slider_row(vbox, "adj_horiz_offset", -0.10, 0.10, 0.002, 0.0, func(v: float):
		if _hoff_val:
			_hoff_val.text = "%+.1f%%" % (v * 100.0)
		if controller:
			controller.set_video_horiz_offset(v)
	)
	_hoff_slider = hoff_pair[0]
	_hoff_val = hoff_pair[1]

	var zoom_pair := _add_slider_row(vbox, "adj_zoom", 0.5, 2.0, 0.05, 1.0, func(v: float):
		if _zoom_val:
			_zoom_val.text = "%d%%" % int(round(v * 100.0))
		if controller:
			controller.set_video_zoom(v)
	)
	_zoom_slider = zoom_pair[0]
	_zoom_val = zoom_pair[1]

	_sync_controls()

func _add_slider_row(parent: VBoxContainer, label_key: String, min_v: float, max_v: float, step_v: float, def_v: float, on_changed: Callable) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var lbl := Label.new()
	_bind_tr(lbl, label_key)
	lbl.custom_minimum_size = Vector2(118, 0)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	row.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.value = def_v
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(180, 44)
	slider.value_changed.connect(on_changed)
	row.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(72, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val_lbl.add_theme_font_size_override("font_size", 17)
	val_lbl.add_theme_color_override("font_color", Color(0.75, 0.87, 0.98))
	row.add_child(val_lbl)

	var minus_btn := Button.new()
	minus_btn.text = "-"
	minus_btn.custom_minimum_size = Vector2(40, 40)
	minus_btn.add_theme_font_size_override("font_size", 22)
	minus_btn.pressed.connect(func():
		var next_v := clampf(snappedf(slider.value - step_v, step_v), min_v, max_v)
		if absf(next_v) < step_v * 0.25:
			next_v = 0.0
		slider.value = next_v
	)
	row.add_child(minus_btn)

	var plus_btn := Button.new()
	plus_btn.text = "+"
	plus_btn.custom_minimum_size = Vector2(40, 40)
	plus_btn.add_theme_font_size_override("font_size", 22)
	plus_btn.pressed.connect(func():
		var next_v := clampf(snappedf(slider.value + step_v, step_v), min_v, max_v)
		if absf(next_v) < step_v * 0.25:
			next_v = 0.0
		slider.value = next_v
	)
	row.add_child(plus_btn)

	var reset_btn := Button.new()
	reset_btn.icon = _reset_icon
	reset_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reset_btn.custom_minimum_size = Vector2(40, 40)
	reset_btn.pressed.connect(func():
		slider.value = def_v
	)
	row.add_child(reset_btn)

	return [slider, val_lbl]

func _sync_controls() -> void:
	var br := controller.video_brightness if controller else 0.0
	var hu := controller.video_hue if controller else 0.0
	var sa := controller.video_saturation if controller else 1.0
	var ho := controller.video_horiz_offset if controller else 0.0
	var zm := controller.video_zoom if controller else 1.0
	if _brightness_slider:
		_brightness_slider.set_value_no_signal(br)
	if _brightness_val:
		_brightness_val.text = "%+d%%" % int(round(br * 100.0))
	if _hue_slider:
		_hue_slider.set_value_no_signal(hu)
	if _hue_val:
		_hue_val.text = "%+d°" % int(round(hu))
	if _sat_slider:
		_sat_slider.set_value_no_signal(sa)
	if _sat_val:
		_sat_val.text = "%d%%" % int(round(sa * 100.0))
	if _hoff_slider:
		_hoff_slider.set_value_no_signal(ho)
	if _hoff_val:
		_hoff_val.text = "%+.1f%%" % (ho * 100.0)
	if _zoom_slider:
		_zoom_slider.set_value_no_signal(zm)
	if _zoom_val:
		_zoom_val.text = "%d%%" % int(round(zm * 100.0))

func _make_reset_icon() -> ImageTexture:
	# Crisp 22x22 counter-clockwise reset arrow icon
	var sz := 22
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := Color(0.86, 0.94, 1.0, 1.0)
	var cx := 11.0
	var cy := 11.5
	var r := 6.6
	var half_w := 1.45

	# Draw 275-degree circular arc from -145 deg (top-left, where arrowhead sits) clockwise to +130 deg
	for y in range(sz):
		for x in range(sz):
			var dx := float(x) + 0.5 - cx
			var dy := float(y) + 0.5 - cy
			var d := sqrt(dx * dx + dy * dy)
			var ang := rad_to_deg(atan2(dy, dx)) # -180..180, 0 = right, -90 = up, 90 = down
			# Gap in upper-left between -170 and -125 deg
			var in_gap := (ang >= -172.0 and ang <= -122.0)
			if (not in_gap) and absf(d - r) <= half_w:
				var aa := clampf(1.0 - (absf(d - r) - (half_w - 0.7)) / 0.7, 0.0, 1.0)
				img.set_pixel(x, y, Color(col.r, col.g, col.b, aa))

	# Draw crisp triangular arrowhead pointing counter-clockwise at top-left (~ -125 deg on circle)
	var tip := Vector2(4.2, 7.6)
	var p1 := Vector2(9.2, 5.2)
	var p2 := Vector2(7.6, 10.6)
	var poly := PackedVector2Array([tip, p1, p2])
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			if Geometry2D.is_point_in_polygon(p, poly):
				img.set_pixel(x, y, col)

	return ImageTexture.create_from_image(img)
