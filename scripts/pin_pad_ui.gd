extends Control
class_name PinPadUI

## Standalone 3D 4-digit PIN keypad window for Kiosk Mode lock/unlock and PIN setup/change.

const I18nScript := preload("res://scripts/i18n.gd")

var controller: PlayerController = null
var _lang: String = "en"
var _mode: int = 0
var _digits: String = ""

var _title_lbl: Label
var _msg_lbl: Label
var _dot_labels: Array[Label] = []
var _dot_panels: Array[PanelContainer] = []
var _clear_btn: Button
var _dot_style_empty: StyleBoxFlat
var _dot_style_filled: StyleBoxFlat

func _ready() -> void:
	_build_theme()
	_build_ui()

func _tr(key: String, args: Array = []) -> String:
	return I18nScript.t(_lang, key, args)

func set_language(lang: String) -> void:
	_lang = I18nScript.normalize_lang(lang)
	_refresh_texts()

func attach_controller(pc: PlayerController) -> void:
	controller = pc
	pc.pin_pad_state_changed.connect(_on_pin_pad_state_changed)
	pc.language_changed.connect(set_language)
	set_language(pc.language)
	_on_pin_pad_state_changed(pc.is_pin_pad_open(), pc.get_pin_pad_mode())

func _on_pin_pad_state_changed(is_open: bool, mode: int) -> void:
	_mode = mode
	_digits = ""
	if _msg_lbl:
		_msg_lbl.text = ""
	_refresh_texts()
	_refresh_dots()
	if not is_open:
		_digits = ""

func _refresh_texts() -> void:
	if _clear_btn:
		_clear_btn.text = _tr("pin_clear")
	if _title_lbl == null:
		return
	match _mode:
		PlayerController.PinPadMode.SET_AND_ENTER_KIOSK, PlayerController.PinPadMode.SET_NEW_ONLY:
			_title_lbl.text = _tr("pin_title_set")
		PlayerController.PinPadMode.UNLOCK_KIOSK:
			_title_lbl.text = _tr("pin_title_unlock")
		PlayerController.PinPadMode.CHANGE_VERIFY_OLD:
			_title_lbl.text = _tr("pin_title_enter_old")
		PlayerController.PinPadMode.CHANGE_ENTER_NEW:
			_title_lbl.text = _tr("pin_title_enter_new")
		PlayerController.PinPadMode.CONFIRM_AND_ENTER_KIOSK, PlayerController.PinPadMode.CONFIRM_NEW_ONLY:
			_title_lbl.text = _tr("pin_title_confirm")
		_:
			_title_lbl.text = _tr("pin_title_unlock")

func _build_theme() -> void:
	var th := Theme.new()
	th.default_font = I18nScript.build_multilingual_font()
	th.default_font_size = 22

	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.14, 0.19, 0.28, 0.96)
	btn_norm.corner_radius_top_left = 12
	btn_norm.corner_radius_top_right = 12
	btn_norm.corner_radius_bottom_left = 12
	btn_norm.corner_radius_bottom_right = 12
	btn_norm.border_width_top = 1
	btn_norm.border_width_bottom = 1
	btn_norm.border_width_left = 1
	btn_norm.border_width_right = 1
	btn_norm.border_color = Color(0.30, 0.42, 0.58, 0.80)

	var btn_hover := btn_norm.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.22, 0.34, 0.50, 1.0)
	btn_hover.border_color = Color(0.40, 0.82, 1.0, 1.0)

	var btn_press := btn_norm.duplicate() as StyleBoxFlat
	btn_press.bg_color = Color(0.18, 0.52, 0.84, 1.0)
	btn_press.border_color = Color(0.60, 0.92, 1.0, 1.0)

	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("focus", "Button", btn_hover)
	th.set_color("font_color", "Button", Color(0.96, 0.98, 1.0))
	th.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0))
	th.set_color("font_pressed_color", "Button", Color(1.0, 1.0, 1.0))
	theme = th

	_dot_style_empty = StyleBoxFlat.new()
	_dot_style_empty.bg_color = Color(0.08, 0.11, 0.17, 0.95)
	_dot_style_empty.corner_radius_top_left = 12
	_dot_style_empty.corner_radius_top_right = 12
	_dot_style_empty.corner_radius_bottom_left = 12
	_dot_style_empty.corner_radius_bottom_right = 12
	_dot_style_empty.border_width_top = 2
	_dot_style_empty.border_width_bottom = 2
	_dot_style_empty.border_width_left = 2
	_dot_style_empty.border_width_right = 2
	_dot_style_empty.border_color = Color(0.32, 0.44, 0.60, 0.85)

	_dot_style_filled = _dot_style_empty.duplicate() as StyleBoxFlat
	_dot_style_filled.bg_color = Color(0.14, 0.28, 0.44, 0.98)
	_dot_style_filled.border_color = Color(0.38, 0.82, 1.0, 1.0)

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := PanelContainer.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.055, 0.08, 0.125, 0.97)
	bg_style.corner_radius_top_left = 22
	bg_style.corner_radius_top_right = 22
	bg_style.corner_radius_bottom_left = 22
	bg_style.corner_radius_bottom_right = 22
	bg_style.border_width_top = 2
	bg_style.border_width_bottom = 2
	bg_style.border_width_left = 2
	bg_style.border_width_right = 2
	bg_style.border_color = Color(0.35, 0.76, 1.0, 0.90)
	bg_style.content_margin_left = 22
	bg_style.content_margin_right = 22
	bg_style.content_margin_top = 18
	bg_style.content_margin_bottom = 20
	bg.add_theme_stylebox_override("panel", bg_style)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	bg.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	vbox.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", Color(0.45, 0.85, 1.0))
	hdr.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(44, 42)
	close_btn.add_theme_font_size_override("font_size", 20)
	var close_style := StyleBoxFlat.new()
	close_style.bg_color = Color(0.55, 0.16, 0.18, 0.95)
	close_style.corner_radius_top_left = 10
	close_style.corner_radius_top_right = 10
	close_style.corner_radius_bottom_left = 10
	close_style.corner_radius_bottom_right = 10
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
			controller.close_pin_pad()
	)
	hdr.add_child(close_btn)

	# Error / status line
	_msg_lbl = Label.new()
	_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg_lbl.custom_minimum_size = Vector2(0, 26)
	_msg_lbl.add_theme_font_size_override("font_size", 17)
	_msg_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.45))
	vbox.add_child(_msg_lbl)

	# 4 PIN digit boxes
	var dots_row := HBoxContainer.new()
	dots_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dots_row.add_theme_constant_override("separation", 18)
	vbox.add_child(dots_row)

	for i in range(4):
		var box := PanelContainer.new()
		box.custom_minimum_size = Vector2(64, 62)
		box.add_theme_stylebox_override("panel", _dot_style_empty)
		dots_row.add_child(box)
		_dot_panels.append(box)

		var dot := Label.new()
		dot.text = ""
		dot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		dot.add_theme_font_size_override("font_size", 32)
		dot.add_theme_color_override("font_color", Color(0.50, 0.90, 1.0))
		box.add_child(dot)
		_dot_labels.append(dot)

	# 3x4 Numeric Keypad
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	vbox.add_child(grid)

	for d in ["1", "2", "3", "4", "5", "6", "7", "8", "9"]:
		var btn := _make_key_btn(d, 28)
		btn.pressed.connect(func(): push_digit(d))
		grid.add_child(btn)

	var back_btn := _make_key_btn("⌫", 26)
	back_btn.pressed.connect(backspace)
	grid.add_child(back_btn)

	var zero_btn := _make_key_btn("0", 28)
	zero_btn.pressed.connect(func(): push_digit("0"))
	grid.add_child(zero_btn)

	_clear_btn = _make_key_btn(_tr("pin_clear"), 19)
	_clear_btn.pressed.connect(clear_digits)
	grid.add_child(_clear_btn)

	_refresh_texts()
	_refresh_dots()

func _make_key_btn(label_text: String, font_sz: int) -> Button:
	var b := Button.new()
	b.text = label_text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(108, 66)
	b.add_theme_font_size_override("font_size", font_sz)
	return b

func _refresh_dots() -> void:
	for i in range(4):
		var filled := i < _digits.length()
		if i < _dot_labels.size():
			_dot_labels[i].text = "●" if filled else ""
		if i < _dot_panels.size():
			_dot_panels[i].add_theme_stylebox_override("panel", _dot_style_filled if filled else _dot_style_empty)

func push_digit(d: String) -> void:
	if _digits.length() >= 4:
		return
	if _msg_lbl:
		_msg_lbl.text = ""
	_digits += d
	_refresh_dots()
	if _digits.length() == 4:
		_submit()

func backspace() -> void:
	if _digits.length() > 0:
		_digits = _digits.left(_digits.length() - 1)
		_refresh_dots()

func clear_digits() -> void:
	_digits = ""
	if _msg_lbl:
		_msg_lbl.text = ""
	_refresh_dots()

func _submit() -> void:
	if controller == null:
		return
	var code := _digits
	var res := controller.submit_pin_code(code)
	if bool(res.get("ok", false)):
		var next_mode := int(res.get("next_mode", PlayerController.PinPadMode.NONE))
		if next_mode != PlayerController.PinPadMode.NONE:
			_mode = next_mode
			_digits = ""
			var info_key := str(res.get("info_key", "pin_old_ok"))
			if _msg_lbl and not info_key.is_empty():
				_msg_lbl.add_theme_color_override("font_color", Color(0.45, 0.92, 0.62))
				_msg_lbl.text = _tr(info_key)
			_refresh_texts()
			_refresh_dots()
	else:
		_mode = int(res.get("next_mode", _mode))
		_digits = ""
		_refresh_texts()
		_refresh_dots()
		if _msg_lbl:
			_msg_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.45))
			_msg_lbl.text = _tr(str(res.get("error_key", "pin_wrong")))
