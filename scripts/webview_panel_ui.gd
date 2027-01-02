extends Control
class_name WebViewPanelUI

## Standalone 3D WebView browser window (completely independent of Main UI).
## Hosts the navigation bar, live WebView2 (Windows WGC/D3D11) or transparent Android OpenXR
## composition layer region, History dropdown, dual-target soft keyboard, Apps and Resize panels.

const I18nScript := preload("res://scripts/i18n.gd")

const MAX_WEB_URL_HISTORY := 5
const WEBVIEW_HISTORY_PATH := "user://webview_history.cfg"
const RESIZE_STEP_W := 0.20
const RESIZE_STEP_H := 0.14
const POS_STEP_DEG := 4.0
const POS_STEP_DIST := 0.15

enum WebKbTarget { ADDRESS_BAR = 0, WEBPAGE = 1 }

var controller: PlayerController = null
var _lang: String = "en"
var _tr_bindings: Array[Dictionary] = []

var _web_url_input: LineEdit
var _web_history_btn: Button
var _web_history_panel: PanelContainer
var _web_history_list: VBoxContainer
var _web_url_history: Array[String] = []
var _web_kb_toggle_btn: Button
var _web_curve_btn: Button
var _web_apps_btn: Button
var _web_apps_panel: PanelContainer
var _plex_status: Label
var _plex_loading: Label
var _plex_link_btn: Button
var _plex_native_btn: CheckButton
var _web_resize_btn: Button
var _web_resize_panel: PanelContainer
var _web_resize_size_lbl: Label
var _web_pos_info_lbl: Label
var _web_touch_area: Control
var _web_tex_rect: TextureRect = null
var _web_kb_panel: PanelContainer
var _web_kb_target: int = WebKbTarget.ADDRESS_BAR
var _web_kb_addr_btn: Button
var _web_kb_page_btn: Button
var _web_kb_action_btn: Button
var _web_kb_space_btn: Button
var _web_kb_letter_btns: Array[Button] = []
var _web_touch_down: bool = false

func _ready() -> void:
	_load_web_url_history()
	_build_theme()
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
	if _web_curve_btn and controller:
		_web_curve_btn.text = _tr("mode_curve") if controller.is_webview_curved() else _tr("mode_flat")
	if _web_kb_action_btn:
		_web_kb_action_btn.text = _tr("web_go") if _web_kb_target == WebKbTarget.ADDRESS_BAR else _tr("web_enter")
	_refresh_web_history_ui()
	_refresh_plex_ui()

func attach_controller(pc: PlayerController) -> void:
	controller = pc
	pc.language_changed.connect(set_language)
	pc.webview_url_changed.connect(_on_webview_url_changed)
	pc.webview_curved_changed.connect(_on_webview_curved_changed)
	pc.webview_texture_updated.connect(_on_webview_texture_updated)
	pc.webview_panel_size_changed.connect(_on_webview_size_changed)
	pc.webview_position_changed.connect(_on_webview_position_changed)
	pc.webview_state_changed.connect(_on_webview_state_changed)
	pc.plex.changed.connect(_refresh_plex_ui)
	set_language(pc.language)
	if _web_url_input and not pc.get_webview_last_url().is_empty():
		_web_url_input.text = pc.get_webview_last_url()
	_on_webview_curved_changed(pc.is_webview_curved())
	_on_webview_size_changed(pc.get_webview_size())
	_on_webview_position_changed(pc.get_webview_distance(), pc.get_webview_pitch_deg())
	if _web_tex_rect and pc.get_win_webview_texture() != null:
		_web_tex_rect.texture = pc.get_win_webview_texture()

func _build_theme() -> void:
	var th := Theme.new()
	th.default_font = I18nScript.build_multilingual_font()
	th.default_font_size = 20

	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.16, 0.21, 0.30, 0.96)
	btn_norm.corner_radius_top_left = 10
	btn_norm.corner_radius_top_right = 10
	btn_norm.corner_radius_bottom_left = 10
	btn_norm.corner_radius_bottom_right = 10
	btn_norm.content_margin_left = 10
	btn_norm.content_margin_right = 10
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

	var le_norm := StyleBoxFlat.new()
	le_norm.bg_color = Color(0.10, 0.14, 0.20, 0.98)
	le_norm.corner_radius_top_left = 9
	le_norm.corner_radius_top_right = 9
	le_norm.corner_radius_bottom_left = 9
	le_norm.corner_radius_bottom_right = 9
	le_norm.border_width_top = 1
	le_norm.border_width_bottom = 1
	le_norm.border_width_left = 1
	le_norm.border_width_right = 1
	le_norm.border_color = Color(0.32, 0.55, 0.78, 0.85)
	le_norm.content_margin_left = 12
	le_norm.content_margin_right = 12

	var le_focus := le_norm.duplicate() as StyleBoxFlat
	le_focus.border_width_top = 2
	le_focus.border_width_bottom = 2
	le_focus.border_width_left = 2
	le_focus.border_width_right = 2
	le_focus.border_color = Color(0.42, 0.84, 1.0, 1.0)

	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("focus", "Button", btn_hover)
	th.set_color("font_color", "Button", Color(0.95, 0.97, 1.0))
	th.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0))
	th.set_color("font_pressed_color", "Button", Color(1.0, 1.0, 1.0))

	th.set_stylebox("normal", "LineEdit", le_norm)
	th.set_stylebox("focus", "LineEdit", le_focus)
	th.set_color("font_color", "LineEdit", Color(0.95, 0.98, 1.0))
	th.set_color("font_placeholder_color", "LineEdit", Color(0.55, 0.64, 0.75))

	theme = th

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Top address bar & controls (76 px high)
	var top_bar := PanelContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_bottom = 76.0
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.07, 0.09, 0.14, 0.98)
	bar_style.corner_radius_top_left = 18
	bar_style.corner_radius_top_right = 18
	bar_style.border_width_top = 2
	bar_style.border_width_left = 2
	bar_style.border_width_right = 2
	bar_style.border_width_bottom = 2
	bar_style.border_color = Color(0.28, 0.65, 0.95, 0.65)
	bar_style.content_margin_left = 14
	bar_style.content_margin_right = 14
	bar_style.content_margin_top = 10
	bar_style.content_margin_bottom = 10
	top_bar.add_theme_stylebox_override("panel", bar_style)
	add_child(top_bar)

	var bar_hbox := HBoxContainer.new()
	bar_hbox.add_theme_constant_override("separation", 8)
	top_bar.add_child(bar_hbox)

	var back_btn := Button.new()
	back_btn.text = "←"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.custom_minimum_size = Vector2(52, 50)
	back_btn.pressed.connect(func(): if controller: controller.webview_go_back())
	bar_hbox.add_child(back_btn)

	var fwd_btn := Button.new()
	fwd_btn.text = "→"
	fwd_btn.focus_mode = Control.FOCUS_NONE
	fwd_btn.custom_minimum_size = Vector2(52, 50)
	fwd_btn.pressed.connect(func(): if controller: controller.webview_go_forward())
	bar_hbox.add_child(fwd_btn)

	var reload_btn := Button.new()
	reload_btn.text = "↻"
	reload_btn.focus_mode = Control.FOCUS_NONE
	reload_btn.custom_minimum_size = Vector2(52, 50)
	reload_btn.pressed.connect(func(): if controller: controller.webview_reload())
	bar_hbox.add_child(reload_btn)

	var addr_group := HBoxContainer.new()
	addr_group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	addr_group.add_theme_constant_override("separation", 0)
	bar_hbox.add_child(addr_group)

	_web_url_input = LineEdit.new()
	_web_url_input.placeholder_text = "https://www.google.com  or  http://192.168.1.1"
	_web_url_input.text = "https://www.google.com"
	_web_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_web_url_input.custom_minimum_size = Vector2(0, 50)
	_web_url_input.focus_entered.connect(func(): _open_web_keyboard(WebKbTarget.ADDRESS_BAR))
	_web_url_input.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_open_web_keyboard(WebKbTarget.ADDRESS_BAR)
	)
	_web_url_input.text_submitted.connect(func(_t: String): _submit_web_url())
	addr_group.add_child(_web_url_input)

	_web_history_btn = Button.new()
	_web_history_btn.text = "▾"
	_web_history_btn.tooltip_text = "Recent URLs (Last 5)"
	_web_history_btn.toggle_mode = true
	_web_history_btn.focus_mode = Control.FOCUS_NONE
	_web_history_btn.custom_minimum_size = Vector2(46, 50)
	_web_history_btn.add_theme_font_size_override("font_size", 22)
	_web_history_btn.toggled.connect(func(open: bool):
		if open:
			_close_web_keyboard()
			_close_resize_panel()
			_close_apps_panel()
			_refresh_web_history_ui()
		if _web_history_panel:
			_web_history_panel.visible = open
	)
	addr_group.add_child(_web_history_btn)

	var go_btn := Button.new()
	_bind_tr(go_btn, "web_go")
	go_btn.focus_mode = Control.FOCUS_NONE
	go_btn.custom_minimum_size = Vector2(74, 50)
	go_btn.pressed.connect(_submit_web_url)
	bar_hbox.add_child(go_btn)

	_web_kb_toggle_btn = Button.new()
	_web_kb_toggle_btn.tooltip_text = "Soft Keyboard"
	_web_kb_toggle_btn.toggle_mode = true
	_web_kb_toggle_btn.focus_mode = Control.FOCUS_NONE
	_web_kb_toggle_btn.custom_minimum_size = Vector2(54, 50)
	_web_kb_toggle_btn.icon = _make_keyboard_icon()
	_web_kb_toggle_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_web_kb_toggle_btn.toggled.connect(func(on: bool):
		if on:
			_close_resize_panel()
			_open_web_keyboard(WebKbTarget.WEBPAGE)
		else:
			_close_web_keyboard()
	)
	bar_hbox.add_child(_web_kb_toggle_btn)

	_web_curve_btn = Button.new()
	_web_curve_btn.text = _tr("mode_flat")
	_web_curve_btn.tooltip_text = "Flat / Curve"
	_web_curve_btn.toggle_mode = true
	_web_curve_btn.focus_mode = Control.FOCUS_NONE
	_web_curve_btn.custom_minimum_size = Vector2(84, 50)
	_web_curve_btn.toggled.connect(func(curved: bool):
		_web_curve_btn.text = _tr("mode_curve") if curved else _tr("mode_flat")
		if controller:
			controller.set_webview_curved(curved)
	)
	bar_hbox.add_child(_web_curve_btn)

	_web_apps_btn = Button.new()
	_bind_tr(_web_apps_btn, "web_apps")
	_web_apps_btn.toggle_mode = true
	_web_apps_btn.focus_mode = Control.FOCUS_NONE
	_web_apps_btn.custom_minimum_size = Vector2(74, 50)
	_web_apps_btn.toggled.connect(func(open: bool):
		if open:
			_close_web_history_dropdown()
			_close_web_keyboard()
			_close_resize_panel()
			_web_url_input.release_focus()
			_refresh_plex_ui()
		_web_apps_panel.visible = open
	)
	bar_hbox.add_child(_web_apps_btn)

	# Resize icon button immediately to the left of the red Close button
	_web_resize_btn = Button.new()
	_bind_tr(_web_resize_btn, "web_size_pos", "tooltip_text")
	_web_resize_btn.toggle_mode = true
	_web_resize_btn.focus_mode = Control.FOCUS_NONE
	_web_resize_btn.custom_minimum_size = Vector2(54, 50)
	_web_resize_btn.icon = _make_resize_icon()
	_web_resize_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_web_resize_btn.toggled.connect(func(open: bool):
		if open:
			_close_web_history_dropdown()
			_close_web_keyboard()
			_close_apps_panel()
			if controller:
				_on_webview_size_changed(controller.get_webview_size())
				_on_webview_position_changed(controller.get_webview_distance(), controller.get_webview_pitch_deg())
		if _web_resize_panel:
			_web_resize_panel.visible = open
	)
	bar_hbox.add_child(_web_resize_btn)

	var close_web_btn := Button.new()
	close_web_btn.text = "X"
	close_web_btn.focus_mode = Control.FOCUS_NONE
	close_web_btn.custom_minimum_size = Vector2(54, 50)
	close_web_btn.add_theme_font_size_override("font_size", 22)
	var x_style := StyleBoxFlat.new()
	x_style.bg_color = Color(0.75, 0.16, 0.18, 0.98)
	x_style.corner_radius_top_left = 10
	x_style.corner_radius_top_right = 10
	x_style.corner_radius_bottom_left = 10
	x_style.corner_radius_bottom_right = 10
	x_style.border_width_top = 1
	x_style.border_width_bottom = 1
	x_style.border_width_left = 1
	x_style.border_width_right = 1
	x_style.border_color = Color(1.0, 0.48, 0.48, 0.95)
	var x_hover := x_style.duplicate() as StyleBoxFlat
	x_hover.bg_color = Color(0.90, 0.22, 0.24, 1.0)
	close_web_btn.add_theme_stylebox_override("normal", x_style)
	close_web_btn.add_theme_stylebox_override("hover", x_hover)
	close_web_btn.add_theme_stylebox_override("pressed", x_hover)
	close_web_btn.pressed.connect(func():
		_close_all_popups()
		if controller:
			controller.set_webview_open(false)
	)
	bar_hbox.add_child(close_web_btn)

	# Keep the URL field usable and all controls in view down to 736 px.
	var fit_toolbar := func():
		var compact := size.x < 880.0
		bar_hbox.add_theme_constant_override("separation", 4 if compact else 8)
		for btn in [back_btn, fwd_btn, reload_btn]:
			btn.custom_minimum_size.x = 44 if compact else 52
		go_btn.custom_minimum_size.x = 50 if compact else 74
		_web_curve_btn.custom_minimum_size.x = 72 if compact else 84
	resized.connect(fit_toolbar)
	fit_toolbar.call()

	# Webpage touch/pointer surface below the 76 px address bar
	_web_touch_area = Control.new()
	_web_touch_area.anchor_left = 0.0
	_web_touch_area.anchor_right = 1.0
	_web_touch_area.anchor_top = 0.0
	_web_touch_area.anchor_bottom = 1.0
	_web_touch_area.offset_top = 76.0
	_web_touch_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_web_touch_area.gui_input.connect(_on_web_touch_input)
	add_child(_web_touch_area)

	if OS.get_name() == "Windows":
		var web_bg := ColorRect.new()
		web_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		web_bg.color = Color(0.06, 0.08, 0.12, 1.0)
		web_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_web_touch_area.add_child(web_bg)

		_web_tex_rect = TextureRect.new()
		_web_tex_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_web_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_web_tex_rect.stretch_mode = TextureRect.STRETCH_SCALE
		_web_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_web_tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_web_touch_area.add_child(_web_tex_rect)

	# Visual resize border frame + corner grip accents
	var border_frame := Panel.new()
	border_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	border_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bf_style := StyleBoxFlat.new()
	bf_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	bf_style.border_width_left = 4
	bf_style.border_width_right = 4
	bf_style.border_width_bottom = 5
	bf_style.border_width_top = 0
	bf_style.border_color = Color(0.32, 0.78, 1.0, 0.78)
	bf_style.corner_radius_bottom_left = 14
	bf_style.corner_radius_bottom_right = 14
	border_frame.add_theme_stylebox_override("panel", bf_style)
	_web_touch_area.add_child(border_frame)

	for corner_right in [false, true]:
		var grip := ColorRect.new()
		grip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grip.color = Color(0.45, 0.88, 1.0, 0.92)
		if corner_right:
			grip.anchor_left = 1.0
			grip.anchor_right = 1.0
			grip.offset_left = -26.0
			grip.offset_right = -4.0
		else:
			grip.anchor_left = 0.0
			grip.anchor_right = 0.0
			grip.offset_left = 4.0
			grip.offset_right = 26.0
		grip.anchor_top = 1.0
		grip.anchor_bottom = 1.0
		grip.offset_top = -10.0
		grip.offset_bottom = -4.0
		_web_touch_area.add_child(grip)

	# The Apps panel is normally closed when Play is clicked on a Plex page.
	_plex_loading = Label.new()
	_plex_loading.visible = false
	_plex_loading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plex_loading.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_plex_loading.offset_left = -250.0
	_plex_loading.offset_right = 250.0
	_plex_loading.offset_top = 92.0
	_plex_loading.offset_bottom = 140.0
	_plex_loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plex_loading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var loading_bg := StyleBoxFlat.new()
	loading_bg.bg_color = Color(0.07, 0.10, 0.16, 0.97)
	loading_bg.set_corner_radius_all(12)
	_plex_loading.add_theme_stylebox_override("normal", loading_bg)
	_plex_loading.add_theme_font_size_override("font_size", 18)
	_bind_tr(_plex_loading, "plex_resolving")
	add_child(_plex_loading)

	_build_resize_panel()
	_build_apps_panel()
	_build_history_panel()
	_build_soft_keyboard()

func _build_toolbar_popup(panel: PanelContainer, title_key: String, close_panel: Callable) -> VBoxContainer:
	panel.visible = false
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.offset_right = -14.0
	panel.offset_top = 82.0
	var rp_style := StyleBoxFlat.new()
	rp_style.bg_color = Color(0.075, 0.105, 0.165, 0.97)
	rp_style.corner_radius_top_left = 14
	rp_style.corner_radius_top_right = 14
	rp_style.corner_radius_bottom_left = 14
	rp_style.corner_radius_bottom_right = 14
	rp_style.border_width_top = 2
	rp_style.border_width_bottom = 2
	rp_style.border_width_left = 2
	rp_style.border_width_right = 2
	rp_style.border_color = Color(0.36, 0.80, 1.0, 0.90)
	rp_style.content_margin_left = 14
	rp_style.content_margin_right = 14
	rp_style.content_margin_top = 10
	rp_style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", rp_style)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vbox.add_child(hdr)

	var title_lbl := Label.new()
	_bind_tr(title_lbl, title_key)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color(0.45, 0.86, 1.0))
	hdr.add_child(title_lbl)

	var x_btn := Button.new()
	x_btn.text = "✕"
	x_btn.focus_mode = Control.FOCUS_NONE
	x_btn.custom_minimum_size = Vector2(32, 32)
	x_btn.add_theme_font_size_override("font_size", 16)
	_bind_tr(x_btn, "close", "tooltip_text")
	x_btn.pressed.connect(close_panel)
	hdr.add_child(x_btn)
	return vbox

func _build_apps_panel() -> void:
	_web_apps_panel = PanelContainer.new()
	var vbox := _build_toolbar_popup(_web_apps_panel, "web_apps", _close_apps_panel)
	_web_apps_panel.offset_left = -494.0
	_web_apps_panel.offset_bottom = 82.0 # Size to contents, including wrapped translations.

	var open_plex := Button.new()
	_bind_tr(open_plex, "plex_open")
	open_plex.focus_mode = Control.FOCUS_NONE
	open_plex.custom_minimum_size.y = 48
	open_plex.add_theme_color_override("font_color", Color(1.0, 0.78, 0.30))
	open_plex.pressed.connect(func():
		_close_apps_panel()
		if controller:
			controller.webview_load_url("https://app.plex.tv/desktop/")
	)
	vbox.add_child(open_plex)

	var local_hint := Label.new()
	_bind_tr(local_hint, "plex_local_hint")
	local_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	local_hint.add_theme_font_size_override("font_size", 16)
	local_hint.add_theme_color_override("font_color", Color(0.75, 0.88, 0.98))
	vbox.add_child(local_hint)
	vbox.add_child(HSeparator.new())

	_plex_status = Label.new()
	_plex_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_plex_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_plex_status)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	vbox.add_child(actions)
	_plex_native_btn = CheckButton.new()
	_bind_tr(_plex_native_btn, "plex_native")
	_plex_native_btn.focus_mode = Control.FOCUS_NONE
	_plex_native_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_plex_native_btn.add_theme_font_size_override("font_size", 18)
	_plex_native_btn.toggled.connect(func(on: bool): controller.plex.set_enabled(on))
	actions.add_child(_plex_native_btn)

	_plex_link_btn = Button.new()
	_plex_link_btn.focus_mode = Control.FOCUS_NONE
	_plex_link_btn.custom_minimum_size.y = 46
	_plex_link_btn.pressed.connect(func():
		if controller.plex.linked or controller.plex.status_key in ["plex_requesting", "plex_pairing"]:
			controller.plex.disconnect_account()
		else:
			controller.plex.link()
	)
	actions.add_child(_plex_link_btn)

	var session_hint := Label.new()
	_bind_tr(session_hint, "plex_session")
	session_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	session_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	session_hint.add_theme_font_size_override("font_size", 16)
	session_hint.add_theme_color_override("font_color", Color(0.70, 0.80, 0.92))
	vbox.add_child(session_hint)

func _refresh_plex_ui() -> void:
	if not controller or not _plex_status:
		return
	var plex = controller.plex
	var key: String = plex.status_key
	_plex_loading.visible = key == "plex_resolving"
	var pairing := key in ["plex_requesting", "plex_pairing"]
	_plex_status.text = _tr(key, [plex.pin_code]) if key == "plex_pairing" else _tr(key)
	_plex_status.add_theme_font_size_override("font_size", 20 if pairing else 18)
	var color := Color(0.75, 0.88, 0.98)
	if key == "plex_linked":
		color = Color(0.50, 0.93, 0.78)
	elif pairing:
		color = Color(1.0, 0.84, 0.48)
	elif key in ["plex_expired", "plex_link_error", "plex_no_servers", "plex_fallback", "plex_player_error"]:
		color = Color(1.0, 0.67, 0.54)
	_plex_status.add_theme_color_override("font_color", color)
	_plex_native_btn.visible = plex.linked
	_plex_native_btn.set_pressed_no_signal(plex.enabled)
	_plex_link_btn.size_flags_horizontal = Control.SIZE_FILL if plex.linked else Control.SIZE_EXPAND_FILL
	_plex_link_btn.text = _tr("plex_disconnect") if plex.linked else _tr("plex_cancel" if pairing else "plex_connect")

func _build_resize_panel() -> void:
	_web_resize_panel = PanelContainer.new()
	var vbox := _build_toolbar_popup(_web_resize_panel, "web_size_pos", _close_resize_panel)

	# Keep both pads reachable even at the minimum WebView height (480 px).
	var sections := BoxContainer.new()
	sections.add_theme_constant_override("separation", 16)
	vbox.add_child(sections)
	var size_section := VBoxContainer.new()
	size_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_section.add_theme_constant_override("separation", 8)
	sections.add_child(size_section)
	var pos_section := VBoxContainer.new()
	pos_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pos_section.add_theme_constant_override("separation", 8)
	sections.add_child(pos_section)

	var sz_hdr := HBoxContainer.new()
	sz_hdr.add_theme_constant_override("separation", 6)
	size_section.add_child(sz_hdr)

	var sz_lbl := Label.new()
	_bind_tr(sz_lbl, "web_size")
	sz_lbl.add_theme_font_size_override("font_size", 15)
	sz_lbl.add_theme_color_override("font_color", Color(0.75, 0.88, 0.98))
	sz_hdr.add_child(sz_lbl)

	_web_resize_size_lbl = Label.new()
	_web_resize_size_lbl.text = "1.92 × 1.14m"
	_web_resize_size_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_web_resize_size_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_web_resize_size_lbl.add_theme_font_size_override("font_size", 14)
	_web_resize_size_lbl.add_theme_color_override("font_color", Color(0.62, 0.80, 0.95))
	sz_hdr.add_child(_web_resize_size_lbl)

	var make_spacer := func() -> Control:
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		return sp

	var make_dir_btn := func(label_txt: String, on_click: Callable) -> Button:
		var b := Button.new()
		b.text = label_txt
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(76, 40)
		b.add_theme_font_size_override("font_size", 19)
		b.pressed.connect(on_click)
		return b

	# 3x3 directional expand/contract pad:
	#   Up (+H) = expand height, Down (-H) = contract height
	#   Right (+W) = expand width, Left (-W) = contract width
	#   Center = Reset default size
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 7)
	grid.add_theme_constant_override("v_separation", 6)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_section.add_child(grid)

	# Row 1: [ ] [ ▲ + ] [ ]
	grid.add_child(make_spacer.call())
	grid.add_child(make_dir_btn.call("▲ +", func():
		if controller:
			controller.adjust_webview_size(0.0, RESIZE_STEP_H)
	))
	grid.add_child(make_spacer.call())

	# Row 2: [ ◀ - ] [ ↺ ] [ + ▶ ]
	grid.add_child(make_dir_btn.call("◀ -", func():
		if controller:
			controller.adjust_webview_size(-RESIZE_STEP_W, 0.0)
	))
	var reset_btn: Button = make_dir_btn.call("↺", func():
		if controller:
			controller.reset_webview_size()
	)
	reset_btn.tooltip_text = "Reset Default Size"
	grid.add_child(reset_btn)
	grid.add_child(make_dir_btn.call("+ ▶", func():
		if controller:
			controller.adjust_webview_size(RESIZE_STEP_W, 0.0)
	))

	# Row 3: [ ] [ ▼ - ] [ ]
	grid.add_child(make_spacer.call())
	grid.add_child(make_dir_btn.call("▼ -", func():
		if controller:
			controller.adjust_webview_size(0.0, -RESIZE_STEP_H)
	))
	grid.add_child(make_spacer.call())

	# --- Position section ---
	var pos_hdr := HBoxContainer.new()
	pos_hdr.add_theme_constant_override("separation", 6)
	pos_section.add_child(pos_hdr)

	var pos_lbl := Label.new()
	_bind_tr(pos_lbl, "web_position")
	pos_lbl.add_theme_font_size_override("font_size", 15)
	pos_lbl.add_theme_color_override("font_color", Color(0.75, 0.88, 0.98))
	pos_hdr.add_child(pos_lbl)

	_web_pos_info_lbl = Label.new()
	_web_pos_info_lbl.text = "1.65m · -10°"
	_web_pos_info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_web_pos_info_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_web_pos_info_lbl.add_theme_font_size_override("font_size", 14)
	_web_pos_info_lbl.add_theme_color_override("font_color", Color(0.62, 0.80, 0.95))
	pos_hdr.add_child(_web_pos_info_lbl)

	# 3x3 directional move pad (Up / Down / Left / Right / Re-Center)
	var pos_grid := GridContainer.new()
	pos_grid.columns = 3
	pos_grid.add_theme_constant_override("h_separation", 7)
	pos_grid.add_theme_constant_override("v_separation", 6)
	pos_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pos_section.add_child(pos_grid)

	# Row 1: [ ] [ ▲ ] [ ]
	pos_grid.add_child(make_spacer.call())
	pos_grid.add_child(make_dir_btn.call("▲", func():
		if controller:
			controller.adjust_webview_position(0.0, POS_STEP_DEG)
	))
	pos_grid.add_child(make_spacer.call())

	# Row 2: [ ◀ ] [ ⌖ ] [ ▶ ]
	pos_grid.add_child(make_dir_btn.call("◀", func():
		if controller:
			controller.adjust_webview_position(-POS_STEP_DEG, 0.0)
	))
	var center_pos_btn: Button = make_dir_btn.call("⌖", func():
		if controller:
			controller.reset_webview_position()
	)
	center_pos_btn.tooltip_text = "Re-Center Position"
	pos_grid.add_child(center_pos_btn)
	pos_grid.add_child(make_dir_btn.call("▶", func():
		if controller:
			controller.adjust_webview_position(POS_STEP_DEG, 0.0)
	))

	# Row 3: [ ] [ ▼ ] [ ]
	pos_grid.add_child(make_spacer.call())
	pos_grid.add_child(make_dir_btn.call("▼", func():
		if controller:
			controller.adjust_webview_position(0.0, -POS_STEP_DEG)
	))
	pos_grid.add_child(make_spacer.call())

	# Distance adjustment row: [ − Closer ] [ + Farther ]
	var dist_row := HBoxContainer.new()
	dist_row.add_theme_constant_override("separation", 8)
	pos_section.add_child(dist_row)

	var closer_btn := Button.new()
	_bind_tr(closer_btn, "web_closer")
	closer_btn.focus_mode = Control.FOCUS_NONE
	closer_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	closer_btn.custom_minimum_size = Vector2(0, 40)
	closer_btn.add_theme_font_size_override("font_size", 16)
	closer_btn.pressed.connect(func():
		if controller:
			controller.adjust_webview_position(0.0, 0.0, -POS_STEP_DIST)
	)
	dist_row.add_child(closer_btn)

	var farther_btn := Button.new()
	_bind_tr(farther_btn, "web_farther")
	farther_btn.focus_mode = Control.FOCUS_NONE
	farther_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	farther_btn.custom_minimum_size = Vector2(0, 40)
	farther_btn.add_theme_font_size_override("font_size", 16)
	farther_btn.pressed.connect(func():
		if controller:
			controller.adjust_webview_position(0.0, 0.0, POS_STEP_DIST)
	)
	dist_row.add_child(farther_btn)

	var fit_panel := func():
		var stacked := size.y >= 580.0
		sections.vertical = stacked
		_web_resize_panel.offset_left = -302.0 if stacked else -578.0
		_web_resize_panel.offset_bottom = 570.0 if stacked else 382.0
	resized.connect(fit_panel)
	fit_panel.call()

func is_webview_control_at(vp_pos: Vector2) -> bool:
	# The XR edge grab zone overlaps the toolbar and the right side of the popup.
	return vp_pos.y < _web_touch_area.position.y or (
		_web_resize_panel.visible and _web_resize_panel.get_global_rect().has_point(vp_pos)
	) or (
		_web_apps_panel.visible and _web_apps_panel.get_global_rect().has_point(vp_pos)
	)

func _build_history_panel() -> void:
	_web_history_panel = PanelContainer.new()
	_web_history_panel.visible = false
	_web_history_panel.anchor_left = 0.0
	_web_history_panel.anchor_right = 1.0
	_web_history_panel.anchor_top = 0.0
	_web_history_panel.anchor_bottom = 0.0
	_web_history_panel.offset_left = 18.0
	_web_history_panel.offset_right = -18.0
	_web_history_panel.offset_top = 78.0
	_web_history_panel.offset_bottom = 410.0
	var wh_style := StyleBoxFlat.new()
	wh_style.bg_color = Color(0.08, 0.11, 0.17, 0.98)
	wh_style.corner_radius_top_left = 12
	wh_style.corner_radius_top_right = 12
	wh_style.corner_radius_bottom_left = 12
	wh_style.corner_radius_bottom_right = 12
	wh_style.border_width_top = 2
	wh_style.border_width_bottom = 2
	wh_style.border_width_left = 2
	wh_style.border_width_right = 2
	wh_style.border_color = Color(0.35, 0.72, 1.0, 0.85)
	wh_style.content_margin_left = 14
	wh_style.content_margin_right = 14
	wh_style.content_margin_top = 12
	wh_style.content_margin_bottom = 12
	_web_history_panel.add_theme_stylebox_override("panel", wh_style)
	add_child(_web_history_panel)

	var wh_vbox := VBoxContainer.new()
	wh_vbox.add_theme_constant_override("separation", 8)
	_web_history_panel.add_child(wh_vbox)

	var wh_hdr := HBoxContainer.new()
	wh_hdr.add_theme_constant_override("separation", 8)
	wh_vbox.add_child(wh_hdr)

	var wh_title := Label.new()
	_bind_tr(wh_title, "web_recent_title")
	wh_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wh_title.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0))
	wh_hdr.add_child(wh_title)

	var wh_clear_btn := Button.new()
	_bind_tr(wh_clear_btn, "clear")
	wh_clear_btn.focus_mode = Control.FOCUS_NONE
	wh_clear_btn.custom_minimum_size = Vector2(90, 38)
	wh_clear_btn.pressed.connect(func():
		_web_url_history.clear()
		_save_web_url_history()
		_refresh_web_history_ui()
	)
	wh_hdr.add_child(wh_clear_btn)

	var wh_close_btn := Button.new()
	_bind_tr(wh_close_btn, "close")
	wh_close_btn.focus_mode = Control.FOCUS_NONE
	wh_close_btn.custom_minimum_size = Vector2(96, 38)
	wh_close_btn.pressed.connect(_close_web_history_dropdown)
	wh_hdr.add_child(wh_close_btn)

	_web_history_list = VBoxContainer.new()
	_web_history_list.add_theme_constant_override("separation", 6)
	wh_vbox.add_child(_web_history_list)
	_refresh_web_history_ui()

func _build_soft_keyboard() -> void:
	_web_kb_panel = PanelContainer.new()
	_web_kb_panel.visible = false
	_web_kb_panel.anchor_left = 0.0
	_web_kb_panel.anchor_right = 1.0
	_web_kb_panel.anchor_top = 1.0
	_web_kb_panel.anchor_bottom = 1.0
	_web_kb_panel.offset_top = -352.0
	var web_kb_style := StyleBoxFlat.new()
	web_kb_style.bg_color = Color(0.07, 0.10, 0.15, 0.98)
	web_kb_style.corner_radius_top_left = 14
	web_kb_style.corner_radius_top_right = 14
	web_kb_style.corner_radius_bottom_left = 14
	web_kb_style.corner_radius_bottom_right = 14
	web_kb_style.border_width_top = 2
	web_kb_style.border_width_bottom = 2
	web_kb_style.border_width_left = 2
	web_kb_style.border_width_right = 2
	web_kb_style.border_color = Color(0.35, 0.72, 1.0, 0.85)
	web_kb_style.content_margin_left = 12
	web_kb_style.content_margin_right = 12
	web_kb_style.content_margin_top = 10
	web_kb_style.content_margin_bottom = 10
	_web_kb_panel.add_theme_stylebox_override("panel", web_kb_style)
	add_child(_web_kb_panel)

	var web_kb_vbox := VBoxContainer.new()
	web_kb_vbox.add_theme_constant_override("separation", 6)
	_web_kb_panel.add_child(web_kb_vbox)

	var web_kb_hdr := HBoxContainer.new()
	web_kb_hdr.add_theme_constant_override("separation", 8)
	web_kb_vbox.add_child(web_kb_hdr)

	var web_kb_title := Label.new()
	_bind_tr(web_kb_title, "web_type_into")
	web_kb_title.add_theme_font_size_override("font_size", 16)
	web_kb_title.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0))
	web_kb_hdr.add_child(web_kb_title)

	_web_kb_addr_btn = Button.new()
	_bind_tr(_web_kb_addr_btn, "web_addr_bar")
	_web_kb_addr_btn.toggle_mode = true
	_web_kb_addr_btn.focus_mode = Control.FOCUS_NONE
	_web_kb_addr_btn.custom_minimum_size = Vector2(142, 38)
	_web_kb_addr_btn.pressed.connect(func(): _set_web_kb_target(WebKbTarget.ADDRESS_BAR))
	web_kb_hdr.add_child(_web_kb_addr_btn)

	_web_kb_page_btn = Button.new()
	_bind_tr(_web_kb_page_btn, "web_page")
	_web_kb_page_btn.toggle_mode = true
	_web_kb_page_btn.focus_mode = Control.FOCUS_NONE
	_web_kb_page_btn.custom_minimum_size = Vector2(132, 38)
	_web_kb_page_btn.pressed.connect(func(): _set_web_kb_target(WebKbTarget.WEBPAGE))
	web_kb_hdr.add_child(_web_kb_page_btn)

	var hdr_spacer := Control.new()
	hdr_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	web_kb_hdr.add_child(hdr_spacer)

	var web_clear_btn := Button.new()
	_bind_tr(web_clear_btn, "clear")
	web_clear_btn.focus_mode = Control.FOCUS_NONE
	web_clear_btn.custom_minimum_size = Vector2(96, 38)
	web_clear_btn.pressed.connect(_web_kb_clear)
	web_kb_hdr.add_child(web_clear_btn)

	var web_kb_close_btn := Button.new()
	_bind_tr(web_kb_close_btn, "close")
	web_kb_close_btn.focus_mode = Control.FOCUS_NONE
	web_kb_close_btn.custom_minimum_size = Vector2(110, 38)
	web_kb_close_btn.pressed.connect(_close_web_keyboard)
	web_kb_hdr.add_child(web_kb_close_btn)

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	web_kb_vbox.add_child(preset_row)

	for prefix in ["http://", "https://", "192.168.", "www.", ".com", ".org", "@", "&"]:
		var pb := Button.new()
		pb.text = prefix
		pb.focus_mode = Control.FOCUS_NONE
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 42)
		pb.pressed.connect(func(): _web_kb_type_text(prefix))
		preset_row.add_child(pb)

	var web_rows := [
		["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "_"],
		["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "/", ":"],
		["a", "s", "d", "f", "g", "h", "j", "k", "l", ".", "?", "="],
		["SHIFT", "z", "x", "c", "v", "b", "n", "m", "Space", "⌫", "Go"]
	]
	for r in web_rows:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		web_kb_vbox.add_child(hbox)
		for key_label in r:
			var kb := Button.new()
			kb.text = key_label
			kb.focus_mode = Control.FOCUS_NONE
			kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kb.custom_minimum_size = Vector2(0, 48)
			if key_label == "SHIFT":
				kb.toggle_mode = true
				kb.toggled.connect(func(on: bool):
					for lb in _web_kb_letter_btns:
						lb.text = lb.text.to_upper() if on else lb.text.to_lower()
				)
			elif key_label == "Space":
				_web_kb_space_btn = kb
				_bind_tr(kb, "web_space")
				kb.pressed.connect(func(): _web_kb_type_text(" "))
			elif key_label == "⌫":
				kb.pressed.connect(_web_kb_backspace)
			elif key_label == "Go":
				_web_kb_action_btn = kb
				kb.pressed.connect(_web_kb_submit)
			else:
				if key_label.length() == 1 and key_label >= "a" and key_label <= "z":
					_web_kb_letter_btns.append(kb)
				kb.pressed.connect(func(): _web_kb_type_text(kb.text))
			hbox.add_child(kb)
	_set_web_kb_target(WebKbTarget.ADDRESS_BAR)

func _close_apps_panel() -> void:
	# Hiding this popup must not cancel an in-progress PIN or disconnect Plex.
	if _web_apps_panel:
		_web_apps_panel.visible = false
	if _web_apps_btn:
		_web_apps_btn.set_pressed_no_signal(false)

func _close_resize_panel() -> void:
	if _web_resize_panel:
		_web_resize_panel.visible = false
	if _web_resize_btn:
		_web_resize_btn.set_pressed_no_signal(false)

func _close_web_history_dropdown() -> void:
	if _web_history_panel:
		_web_history_panel.visible = false
	if _web_history_btn:
		_web_history_btn.set_pressed_no_signal(false)

func _close_web_keyboard() -> void:
	if _web_kb_panel:
		_web_kb_panel.visible = false
	if _web_kb_toggle_btn:
		_web_kb_toggle_btn.set_pressed_no_signal(false)

func _close_all_popups() -> void:
	_close_apps_panel()
	_close_resize_panel()
	_close_web_history_dropdown()
	_close_web_keyboard()
	_web_touch_down = false

func _on_webview_state_changed(is_open: bool) -> void:
	if not is_open:
		_close_all_popups()
	elif _web_url_input and controller and not controller.get_webview_last_url().is_empty():
		_web_url_input.text = controller.get_webview_last_url()

func _on_webview_size_changed(new_size: Vector2) -> void:
	if _web_resize_size_lbl:
		_web_resize_size_lbl.text = "%.2f × %.2fm" % [new_size.x, new_size.y]

func _on_webview_position_changed(dist: float, pitch_deg: float) -> void:
	if _web_pos_info_lbl:
		var p_i := int(round(pitch_deg))
		var p_str := "+%d°" % p_i if p_i > 0 else "%d°" % p_i
		_web_pos_info_lbl.text = "%.2fm · %s" % [dist, p_str]

func _set_web_kb_target(target: int) -> void:
	_web_kb_target = target
	if _web_kb_addr_btn:
		_web_kb_addr_btn.set_pressed_no_signal(target == WebKbTarget.ADDRESS_BAR)
	if _web_kb_page_btn:
		_web_kb_page_btn.set_pressed_no_signal(target == WebKbTarget.WEBPAGE)
	if _web_kb_action_btn:
		_web_kb_action_btn.text = _tr("web_go") if target == WebKbTarget.ADDRESS_BAR else _tr("web_enter")
	if target == WebKbTarget.ADDRESS_BAR and _web_url_input:
		_web_url_input.grab_focus()
	elif target == WebKbTarget.WEBPAGE and _web_url_input and _web_url_input.has_focus():
		_web_url_input.release_focus()

func _open_web_keyboard(target: int = WebKbTarget.ADDRESS_BAR) -> void:
	_close_apps_panel()
	_close_web_history_dropdown()
	_close_resize_panel()
	_set_web_kb_target(target)
	if _web_kb_panel:
		_web_kb_panel.visible = true
	if _web_kb_toggle_btn:
		_web_kb_toggle_btn.set_pressed_no_signal(true)

func _web_kb_type_text(txt: String) -> void:
	if _web_kb_target == WebKbTarget.ADDRESS_BAR:
		if _web_url_input:
			_web_url_input.grab_focus()
			_web_url_input.insert_text_at_caret(txt)
	elif controller:
		controller.webview_inject_text(txt)

func _web_kb_backspace() -> void:
	if _web_kb_target == WebKbTarget.ADDRESS_BAR:
		if _web_url_input:
			var col := _web_url_input.caret_column
			if col > 0:
				var s := _web_url_input.text
				_web_url_input.text = s.left(col - 1) + s.substr(col)
				_web_url_input.caret_column = col - 1
	elif controller:
		controller.webview_backspace()

func _web_kb_clear() -> void:
	if _web_kb_target == WebKbTarget.ADDRESS_BAR:
		if _web_url_input:
			_web_url_input.text = ""
			_web_url_input.grab_focus()
	elif controller:
		controller.webview_clear_input()

func _web_kb_submit() -> void:
	if _web_kb_target == WebKbTarget.ADDRESS_BAR:
		_submit_web_url()
	else:
		if controller:
			controller.webview_enter()
		_close_web_keyboard()

func _submit_web_url() -> void:
	var u := _web_url_input.text.strip_edges()
	_close_all_popups()
	if not u.is_empty() and controller:
		controller.webview_load_url(u)

func _on_webview_url_changed(url: String) -> void:
	_record_web_url_history(url)
	var editing_addr := _web_kb_panel != null and _web_kb_panel.visible and _web_kb_target == WebKbTarget.ADDRESS_BAR
	if _web_url_input and not editing_addr:
		_web_url_input.text = url

func _on_webview_curved_changed(curved: bool) -> void:
	if _web_curve_btn:
		_web_curve_btn.set_pressed_no_signal(curved)
		_web_curve_btn.text = _tr("mode_curve") if curved else _tr("mode_flat")

func _on_webview_texture_updated(tex: Texture2D) -> void:
	if _web_tex_rect:
		_web_tex_rect.texture = tex

func _on_web_touch_input(event: InputEvent) -> void:
	if controller == null:
		return
	var surf_sz := controller.get_webview_surface_size()
	var area_sz := _web_touch_area.size if _web_touch_area else Vector2(1280.0, 684.0)
	var sx := float(surf_sz.x) / maxf(1.0, area_sz.x)
	var sy := float(surf_sz.y) / maxf(1.0, area_sz.y)
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var wx := mb.position.x * sx
		var wy := mb.position.y * sy
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_close_web_history_dropdown()
				_close_apps_panel()
				_close_resize_panel()
				if _web_kb_panel and _web_kb_panel.visible and _web_kb_target == WebKbTarget.ADDRESS_BAR:
					_close_web_keyboard()
				if _web_url_input and _web_url_input.has_focus():
					_web_url_input.release_focus()
				_web_touch_down = true
				controller.webview_touch(0, wx, wy)
			elif _web_touch_down:
				_web_touch_down = false
				controller.webview_touch(2, wx, wy)
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			controller.webview_right_click(mb.pressed, wx, wy)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			controller.webview_scroll(-120.0, wx, wy)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			controller.webview_scroll(120.0, wx, wy)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _web_touch_down:
			controller.webview_touch(1, mm.position.x * sx, mm.position.y * sy)
		elif OS.get_name() == "Windows":
			controller.webview_mouse_move(mm.position.x * sx, mm.position.y * sy)

func scroll_by_stick(hover_pos: Vector2, hovering: bool, delta_px: float) -> void:
	if controller == null:
		return
	if _web_touch_area == null:
		return
	var surf_sz := controller.get_webview_surface_size()
	var area_sz := _web_touch_area.size
	var wx := float(surf_sz.x) * 0.5
	var wy := float(surf_sz.y) * 0.5
	if hovering and hover_pos.y >= 76.0:
		wx = clampf(hover_pos.x * float(surf_sz.x) / maxf(1.0, area_sz.x), 0.0, float(surf_sz.x - 1))
		wy = clampf((hover_pos.y - 76.0) * float(surf_sz.y) / maxf(1.0, area_sz.y), 0.0, float(surf_sz.y - 1))
	controller.webview_scroll(delta_px * 3.0, wx, wy)

func _load_web_url_history() -> void:
	_web_url_history.clear()
	var cfg := ConfigFile.new()
	if cfg.load(WEBVIEW_HISTORY_PATH) != OK:
		return
	var saved = cfg.get_value("history", "urls", [])
	if saved is Array:
		for item in saved:
			var s := str(item).strip_edges()
			if not s.is_empty() and s not in _web_url_history and not PlayerController.is_sensitive_web_url(s):
				_web_url_history.append(s)
				if _web_url_history.size() >= MAX_WEB_URL_HISTORY:
					break
		if saved.size() != _web_url_history.size():
			_save_web_url_history() # Also purge credentials saved by older versions.

func _save_web_url_history() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("history", "urls", _web_url_history)
	cfg.save(WEBVIEW_HISTORY_PATH)

func _record_web_url_history(url: String) -> void:
	var trimmed := url.strip_edges()
	if trimmed.is_empty() or trimmed == "about:blank" or PlayerController.is_sensitive_web_url(trimmed):
		return
	var idx := _web_url_history.find(trimmed)
	if idx >= 0:
		_web_url_history.remove_at(idx)
	_web_url_history.insert(0, trimmed)
	while _web_url_history.size() > MAX_WEB_URL_HISTORY:
		_web_url_history.pop_back()
	_save_web_url_history()
	if _web_history_panel and _web_history_panel.visible:
		_refresh_web_history_ui()

func _refresh_web_history_ui() -> void:
	if _web_history_list == null:
		return
	for c in _web_history_list.get_children():
		c.queue_free()
	if _web_url_history.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = _tr("web_no_history")
		empty_lbl.add_theme_color_override("font_color", Color(0.60, 0.68, 0.78))
		_web_history_list.add_child(empty_lbl)
		return
	for u in _web_url_history:
		var url_copy := u
		var b := Button.new()
		b.text = url_copy
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 44)
		b.pressed.connect(func():
			if _web_url_input:
				_web_url_input.text = url_copy
			_close_web_history_dropdown()
			if controller:
				controller.webview_load_url(url_copy)
		)
		_web_history_list.add_child(b)

func _make_keyboard_icon() -> ImageTexture:
	var w := 28
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := Color(0.90, 0.96, 1.0, 1.0)
	for x in range(1, w - 1):
		img.set_pixel(x, 2, col)
		img.set_pixel(x, 3, col)
		img.set_pixel(x, h - 3, col)
		img.set_pixel(x, h - 4, col)
	for y in range(2, h - 2):
		img.set_pixel(1, y, col)
		img.set_pixel(2, y, col)
		img.set_pixel(w - 2, y, col)
		img.set_pixel(w - 3, y, col)
	for row_y in [6, 10]:
		for kx in [5, 9, 13, 17, 21]:
			for dx in range(2):
				for dy in range(2):
					img.set_pixel(kx + dx, row_y + dy, col)
	for x in range(8, 20):
		img.set_pixel(x, 14, col)
		img.set_pixel(x, 15, col)
	return ImageTexture.create_from_image(img)

func _make_resize_icon() -> ImageTexture:
	# Crisp 24x24 expand/resize diagonal double-arrow icon (top-right <-> bottom-left + subtle frame corners)
	var sz := 24
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := Color(0.88, 0.96, 1.0, 1.0)

	# Draw diagonal shaft from (5,18) to (18,5) with 2px thickness
	for i in range(5, 19):
		var x := i
		var y := 23 - i
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if abs(dx) + abs(dy) <= 1:
					var px := clampi(x + dx, 0, sz - 1)
					var py := clampi(y + dy, 0, sz - 1)
					img.set_pixel(px, py, col)

	# Top-right corner arrowhead (pointing up-right at 20,3)
	for k in range(7):
		img.set_pixel(20 - k, 3, col)
		img.set_pixel(20 - k, 4, col)
		img.set_pixel(20, 3 + k, col)
		img.set_pixel(19, 3 + k, col)

	# Bottom-left corner arrowhead (pointing down-left at 3,20)
	for k in range(7):
		img.set_pixel(3 + k, 20, col)
		img.set_pixel(3 + k, 19, col)
		img.set_pixel(3, 20 - k, col)
		img.set_pixel(4, 20 - k, col)

	# Subtle opposing top-left & bottom-right frame brackets
	for k in range(4):
		img.set_pixel(3 + k, 3, Color(col.r, col.g, col.b, 0.55))
		img.set_pixel(3, 3 + k, Color(col.r, col.g, col.b, 0.55))
		img.set_pixel(20 - k, 20, Color(col.r, col.g, col.b, 0.55))
		img.set_pixel(20, 20 - k, Color(col.r, col.g, col.b, 0.55))

	return ImageTexture.create_from_image(img)
