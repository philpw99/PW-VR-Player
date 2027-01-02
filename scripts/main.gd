extends Node3D

const HandPalmMenuScript := preload("res://scripts/hand_palm_menu.gd")
const AdjustmentPanelUIScript := preload("res://scripts/adjustment_panel_ui.gd")
const PinPadUIScript := preload("res://scripts/pin_pad_ui.gd")
const WebViewPanelUIScript := preload("res://scripts/webview_panel_ui.gd")
const ADJ_VIEWPORT_SIZE := Vector2i(700, 646)
const ADJ_PANEL_SIZE := Vector2(0.96, 0.886)
const PIN_VIEWPORT_SIZE := Vector2i(440, 540)
const PIN_PANEL_SIZE := Vector2(0.62, 0.76)

@onready var player_controller: PlayerController = $PlayerController
@onready var xr_origin: XROrigin3D = $XROrigin3D
@onready var xr_camera: XRCamera3D = $XROrigin3D/XRCamera3D
@onready var ui_anchor: Node3D = $UIAnchor
@onready var ui_viewport: SubViewport = $UIAnchor/UISubViewport
@onready var vr_ui: VRPlayerUI = $UIAnchor/UISubViewport/VRPlayerUI
@onready var left_pointer: XRPointer = $XROrigin3D/LeftController/LeftPointer
@onready var right_pointer: XRPointer = $XROrigin3D/RightController/RightPointer
@onready var ui_panel_mesh: MeshInstance3D = $UIAnchor/UIPanelMesh
@onready var dark_dome: MeshInstance3D = $DarkVoidDome

var _desktop_hint_shown: bool = false
var _both_hands_pinch_latched: bool = false
var _both_hands_pinch_action: int = 0 # 0=none, 1=show, 2=hide
var _any_hand_was_pinching: bool = false
var _ui_visible_at_pinch_start: bool = true
var _palm_menu: HandPalmMenuScript = null
var _is_windows: bool = false
var _win_xr_viewport: SubViewport = null
var _win_desktop_layer: CanvasLayer = null
var _win_desktop_tex_rect: TextureRect = null
var _win_desktop_adj_rect: TextureRect = null
var _win_desktop_pin_rect: TextureRect = null
var _win_vr_mouse_cursor: TextureRect = null
var _win_vr_adj_cursor: TextureRect = null
var _win_vr_pin_cursor: TextureRect = null
var _win_vr_wv_cursor: TextureRect = null
var _win_mouse_in_adj: bool = false
var _win_mouse_in_pin: bool = false
var _win_mouse_in_wv: bool = false
var _adj_anchor: Node3D = null
var _adj_viewport: SubViewport = null
var _adj_ui: Control = null
var _adj_panel_mesh: MeshInstance3D = null
var _pin_anchor: Node3D = null
var _pin_viewport: SubViewport = null
var _pin_ui: Control = null
var _pin_panel_mesh: MeshInstance3D = null
var _wv_anchor: Node3D = null
var _wv_viewport: SubViewport = null
var _wv_ui: Control = null
var _wv_panel_mesh: MeshInstance3D = null
var _win_ctrl_idle_timer: float = 0.0
var _win_ctrls_hidden: bool = false
var _win_desktop_mouse_timer: float = 0.0
var _win_mouse_in_window: bool = false
var _win_mouse_exit_hide_timer: float = -1.0
var _win_hide_ui_cooldown: float = 0.0
var _win_last_ui_visible: bool = true
var _win_seek_hud: Node3D = null
var _win_seek_time_lbl: Label3D = null
var _win_seek_delta_lbl: Label3D = null
var _win_seek_fill_mesh: MeshInstance3D = null
var _win_seek_thumb_mesh: MeshInstance3D = null
var _win_seek_hud_timer: float = 0.0
var _win_sub_pos_hud: Node3D = null
var _win_sub_pos_lbl: Label3D = null
var _win_sub_pos_hud_timer: float = 0.0

const WIN_CTRL_IDLE_HIDE_SEC := 5.0
const WIN_DESKTOP_MOUSE_PRIORITY_SEC := 1.5
const WIN_MOUSE_EXIT_HIDE_UI_SEC := 5.0
const WIN_HIDE_UI_WAKE_COOLDOWN_SEC := 1.0
const WIN_SEEK_HUD_HIDE_SEC := 1.0
const WIN_SEEK_BAR_W := 0.46
const WIN_SEEK_BAR_H := 0.015
const WIN_SEEK_BAR_Y := -0.020

func _ready() -> void:
	_is_windows = (OS.get_name() == "Windows")
	# Bind UI texture explicitly so material always resolves cleanly.
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.albedo_texture = ui_viewport.get_texture()
	mat.render_priority = 10
	ui_panel_mesh.material_override = mat

	# Connect VR controller buttons (A/X Play/Pause, B/Y recenter, outside click Hide/Show UI, grip drag surface).
	left_pointer.primary_pressed.connect(player_controller.toggle_play_pause)
	left_pointer.secondary_pressed.connect(player_controller.recenter_view)
	left_pointer.clicked_outside_ui.connect(func():
		left_pointer.suppress_until_release()
		right_pointer.suppress_until_release()
		player_controller.toggle_ui()
	)
	left_pointer.drag_updated.connect(player_controller.handle_surface_drag)
	left_pointer.ui_title_drag_updated.connect(player_controller.handle_ui_title_drag)
	left_pointer.title_bar_hit_test = vr_ui.is_point_on_title_bar
	left_pointer.scroll_updated.connect(vr_ui.handle_stick_scroll)
	left_pointer.seek_requested.connect(player_controller.handle_stick_horizontal)
	left_pointer.webview_resize_updated.connect(player_controller.handle_webview_resize)
	left_pointer.user_button_or_pinch_pressed.connect(func():
		_win_desktop_mouse_timer = 0.0
		_win_mouse_exit_hide_timer = -1.0
		if _win_vr_mouse_cursor:
			_win_vr_mouse_cursor.visible = false
		if _win_vr_wv_cursor:
			_win_vr_wv_cursor.visible = false
		player_controller.notify_user_button_or_pinch()
	)
	right_pointer.primary_pressed.connect(player_controller.toggle_play_pause)
	right_pointer.secondary_pressed.connect(player_controller.recenter_view)
	right_pointer.clicked_outside_ui.connect(func():
		left_pointer.suppress_until_release()
		right_pointer.suppress_until_release()
		player_controller.toggle_ui()
	)
	right_pointer.drag_updated.connect(player_controller.handle_surface_drag)
	right_pointer.ui_title_drag_updated.connect(player_controller.handle_ui_title_drag)
	right_pointer.title_bar_hit_test = vr_ui.is_point_on_title_bar
	right_pointer.scroll_updated.connect(vr_ui.handle_stick_scroll)
	right_pointer.seek_requested.connect(player_controller.handle_stick_horizontal)
	right_pointer.webview_resize_updated.connect(player_controller.handle_webview_resize)
	right_pointer.user_button_or_pinch_pressed.connect(func():
		_win_desktop_mouse_timer = 0.0
		_win_mouse_exit_hide_timer = -1.0
		if _win_vr_mouse_cursor:
			_win_vr_mouse_cursor.visible = false
		if _win_vr_wv_cursor:
			_win_vr_wv_cursor.visible = false
		player_controller.notify_user_button_or_pinch()
	)

	# Keep XRPointer WebView bounds, curve state, and border-resize state synced with PlayerController.
	player_controller.webview_panel_size_changed.connect(func(sz: Vector2):
		left_pointer.webview_panel_size = sz
		right_pointer.webview_panel_size = sz
	)
	player_controller.webview_panel_curve_changed.connect(func(curve_r: float):
		left_pointer.webview_curve_radius = curve_r
		right_pointer.webview_curve_radius = curve_r
	)
	player_controller.webview_state_changed.connect(func(is_open: bool):
		left_pointer.webview_resize_enabled = is_open
		right_pointer.webview_resize_enabled = is_open
		if is_open:
			if _win_vr_mouse_cursor:
				_win_vr_mouse_cursor.visible = false
		else:
			_win_mouse_in_wv = false
			if _win_vr_wv_cursor:
				_win_vr_wv_cursor.visible = false
	)

	# Create standalone 3D WebView, right-side Video Adjustment, and PIN keypad windows.
	_setup_webview_window()
	_setup_adjustment_window()
	_setup_pin_pad_window()

	# Wire UI <-> PlayerController.
	vr_ui.attach_controller(player_controller)
	player_controller.vr_ui = vr_ui

	if _is_windows:
		_setup_windows_desktop_player_window()

	# Quest 3 hand-tracking palm playback menu (look at left palm at eye level, poke with right index finger).
	_palm_menu = HandPalmMenuScript.new()
	_palm_menu.name = "HandPalmMenu"
	_palm_menu.xr_origin = xr_origin
	_palm_menu.xr_camera = xr_camera
	add_child(_palm_menu)
	_palm_menu.play_pause_pressed.connect(player_controller.toggle_play_pause)
	_palm_menu.seek_requested.connect(player_controller.seek_relative)
	_palm_menu.seek_to_ms_requested.connect(player_controller.seek_to_ms)
	_palm_menu.previous_video_pressed.connect(player_controller.play_previous_in_folder)
	_palm_menu.next_video_pressed.connect(player_controller.play_next_in_folder)
	_palm_menu.passthrough_toggled.connect(player_controller.toggle_passthrough)
	_palm_menu.center_ui_pressed.connect(player_controller.center_ui)
	_palm_menu.screen_size_changed.connect(player_controller.set_screen_scale)
	_palm_menu.screen_pos_y_changed.connect(player_controller.set_screen_pos_y)
	_palm_menu.subtitle_pos_y_changed.connect(player_controller.set_subtitle_pos_y)
	_palm_menu.show_ui_pressed.connect(func():
		left_pointer.suppress_until_release()
		right_pointer.suppress_until_release()
		player_controller.show_ui()
	)
	var sync_palm_sliders := func():
		if _palm_menu and player_controller:
			_palm_menu.set_slider_states(
				player_controller.has_flat_video(),
				player_controller.screen_scale,
				player_controller.screen_pos_y_deg,
				player_controller.has_active_subtitle(),
				player_controller.subtitle_pos_deg
			)
	_palm_menu.set_passthrough_state(player_controller.passthrough_enabled)
	sync_palm_sliders.call()
	left_pointer.hand_tracking_enabled = player_controller.hand_tracking_enabled
	right_pointer.hand_tracking_enabled = player_controller.hand_tracking_enabled
	_palm_menu.enabled = player_controller.hand_tracking_enabled and (not player_controller.kiosk_mode_active)
	player_controller.hand_tracking_changed.connect(func(ht_on: bool):
		left_pointer.hand_tracking_enabled = ht_on
		right_pointer.hand_tracking_enabled = ht_on
		if _palm_menu:
			_palm_menu.enabled = ht_on and (not player_controller.kiosk_mode_active)
	)
	player_controller.kiosk_mode_changed.connect(func(kiosk_on: bool):
		if _palm_menu:
			_palm_menu.enabled = player_controller.hand_tracking_enabled and (not kiosk_on)
		if _win_desktop_tex_rect:
			_win_desktop_tex_rect.visible = not kiosk_on
	)
	player_controller.environment_changed.connect(func(pt_enabled: bool):
		if _palm_menu:
			_palm_menu.set_passthrough_state(pt_enabled)
	)
	player_controller.state_updated.connect(func(_st: String, playing: bool):
		if _palm_menu:
			_palm_menu.set_playing_state(playing)
		sync_palm_sliders.call()
	)
	player_controller.timeline_updated.connect(func(pos_ms: int, dur_ms: int, playing: bool):
		if _palm_menu:
			_palm_menu.update_timeline(pos_ms, dur_ms, playing)
	)
	player_controller.video_closed.connect(func():
		if _palm_menu:
			_palm_menu.update_timeline(0, 0, false)
		if _win_seek_hud:
			_win_seek_hud.visible = false
			_win_seek_hud_timer = 0.0
		sync_palm_sliders.call()
	)
	player_controller.seek_performed.connect(_on_seek_performed)
	player_controller.subtitle_pos_y_changed.connect(_show_win_sub_pos_hud)
	_setup_win_sub_pos_hud()
	player_controller.video_info_updated.connect(func(_t: String, _w: int, _h: int):
		sync_palm_sliders.call()
	)
	player_controller.settings_changed.connect(func(_p: int, _sm: int, _st: int, _sw: bool):
		sync_palm_sliders.call()
	)
	player_controller.subtitle_status_changed.connect(func(_en: bool, _nm: String):
		sync_palm_sliders.call()
	)
	player_controller.player_controls_synced.connect(sync_palm_sliders)

func _setup_windows_desktop_player_window() -> void:
	# Route OpenXR rendering exclusively to a dedicated SubViewport sharing Main's World3D
	# so the Windows desktop window does not mirror the VR view and instead shows the full live main UI.
	_win_xr_viewport = SubViewport.new()
	_win_xr_viewport.name = "WindowsXRViewport"
	_win_xr_viewport.own_world_3d = false
	_win_xr_viewport.transparent_bg = true
	_win_xr_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_win_xr_viewport.size = Vector2i(2, 2)
	add_child(_win_xr_viewport)

	if xr_origin != null and xr_origin.get_parent() != _win_xr_viewport:
		xr_origin.reparent(_win_xr_viewport, false)

	player_controller.attach_windows_xr_viewport(_win_xr_viewport)

	var win := get_window()
	if win != null:
		win.use_xr = false
		win.transparent_bg = false
		win.title = "PW VR Player"
		win.content_scale_size = Vector2i(1280, 760)
		win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_title("PW VR Player")
			DisplayServer.window_set_size(Vector2i(1280, 760))

	_win_desktop_layer = CanvasLayer.new()
	_win_desktop_layer.name = "DesktopMainUILayer"
	_win_desktop_layer.layer = 1
	add_child(_win_desktop_layer)

	var bg := ColorRect.new()
	bg.name = "DesktopBackdrop"
	bg.color = Color(0.04, 0.055, 0.085, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	bg.gui_input.connect(func(ev: InputEvent):
		if player_controller != null and player_controller.kiosk_mode_active:
			if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
				player_controller.show_ui()
	)
	_win_desktop_layer.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_win_desktop_tex_rect = TextureRect.new()
	_win_desktop_tex_rect.name = "DesktopMainUIView"
	_win_desktop_tex_rect.texture = ui_viewport.get_texture()
	_win_desktop_tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_win_desktop_tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_win_desktop_tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_win_desktop_tex_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	_win_desktop_layer.add_child(_win_desktop_tex_rect)
	_win_desktop_tex_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_win_desktop_tex_rect.gui_input.connect(_on_desktop_ui_gui_input)
	_win_desktop_tex_rect.mouse_exited.connect(_on_desktop_mouse_exited)
	if win != null and win.has_signal("mouse_exited"):
		win.mouse_exited.connect(_on_desktop_mouse_exited)

	# Floating right-side desktop overlay mirroring the standalone Adjustment window for mouse users.
	# Anchored clear of the Player tab's "Adjustment" button so clicking "Adjustment" toggles it closed cleanly.
	if _adj_viewport != null:
		_win_desktop_adj_rect = TextureRect.new()
		_win_desktop_adj_rect.name = "DesktopAdjustmentView"
		_win_desktop_adj_rect.texture = _adj_viewport.get_texture()
		_win_desktop_adj_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_win_desktop_adj_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_win_desktop_adj_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_win_desktop_adj_rect.mouse_filter = Control.MOUSE_FILTER_STOP
		_win_desktop_adj_rect.visible = player_controller.is_adjustment_open()
		_win_desktop_adj_rect.anchor_left = 0.47
		_win_desktop_adj_rect.anchor_right = 0.99
		_win_desktop_adj_rect.anchor_top = 0.04
		_win_desktop_adj_rect.anchor_bottom = 0.76
		_win_desktop_layer.add_child(_win_desktop_adj_rect)
		_win_desktop_adj_rect.gui_input.connect(_on_desktop_adj_gui_input)
		_win_desktop_adj_rect.mouse_exited.connect(func():
			_win_mouse_in_adj = false
			if _win_vr_adj_cursor:
				_win_vr_adj_cursor.visible = false
		)
		player_controller.adjustment_state_changed.connect(func(is_open: bool):
			if _win_desktop_adj_rect:
				_win_desktop_adj_rect.visible = is_open
			if not is_open:
				_win_mouse_in_adj = false
				if _win_vr_adj_cursor:
					_win_vr_adj_cursor.visible = false
		)

	# Centered desktop overlay mirroring the standalone PIN keypad window for mouse users.
	if _pin_viewport != null:
		_win_desktop_pin_rect = TextureRect.new()
		_win_desktop_pin_rect.name = "DesktopPinPadView"
		_win_desktop_pin_rect.texture = _pin_viewport.get_texture()
		_win_desktop_pin_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_win_desktop_pin_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_win_desktop_pin_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_win_desktop_pin_rect.mouse_filter = Control.MOUSE_FILTER_STOP
		_win_desktop_pin_rect.visible = player_controller.is_pin_pad_open()
		_win_desktop_pin_rect.anchor_left = 0.30
		_win_desktop_pin_rect.anchor_right = 0.70
		_win_desktop_pin_rect.anchor_top = 0.12
		_win_desktop_pin_rect.anchor_bottom = 0.88
		_win_desktop_layer.add_child(_win_desktop_pin_rect)
		_win_desktop_pin_rect.gui_input.connect(_on_desktop_pin_gui_input)
		_win_desktop_pin_rect.mouse_exited.connect(func():
			_win_mouse_in_pin = false
			if _win_vr_pin_cursor and (ui_anchor != null and ui_anchor.visible):
				_win_vr_pin_cursor.visible = false
		)
		player_controller.pin_pad_state_changed.connect(func(is_open: bool, _mode: int):
			if _win_desktop_pin_rect:
				_win_desktop_pin_rect.visible = is_open
			if not is_open:
				_win_mouse_in_pin = false
				if _win_vr_pin_cursor:
					_win_vr_pin_cursor.visible = false
		)

	# Crisp virtual mouse cursor rendered inside UISubViewport & AdjustmentSubViewport so moving
	# the desktop mouse shows a visible pointer inside VR across both windows.
	var cursor_tex := _make_vr_mouse_cursor_texture()
	var cursor_layer := CanvasLayer.new()
	cursor_layer.name = "VRMouseCursorLayer"
	cursor_layer.layer = 100
	ui_viewport.add_child(cursor_layer)

	_win_vr_mouse_cursor = TextureRect.new()
	_win_vr_mouse_cursor.name = "VRMouseCursor"
	_win_vr_mouse_cursor.texture = cursor_tex
	_win_vr_mouse_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_win_vr_mouse_cursor.visible = false
	cursor_layer.add_child(_win_vr_mouse_cursor)

	if _adj_viewport != null:
		var adj_cursor_layer := CanvasLayer.new()
		adj_cursor_layer.name = "VRAdjMouseCursorLayer"
		adj_cursor_layer.layer = 100
		_adj_viewport.add_child(adj_cursor_layer)

		_win_vr_adj_cursor = TextureRect.new()
		_win_vr_adj_cursor.name = "VRAdjMouseCursor"
		_win_vr_adj_cursor.texture = cursor_tex
		_win_vr_adj_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_win_vr_adj_cursor.visible = false
		adj_cursor_layer.add_child(_win_vr_adj_cursor)

	if _pin_viewport != null:
		var pin_cursor_layer := CanvasLayer.new()
		pin_cursor_layer.name = "VRPinMouseCursorLayer"
		pin_cursor_layer.layer = 100
		_pin_viewport.add_child(pin_cursor_layer)

		_win_vr_pin_cursor = TextureRect.new()
		_win_vr_pin_cursor.name = "VRPinMouseCursor"
		_win_vr_pin_cursor.texture = cursor_tex
		_win_vr_pin_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_win_vr_pin_cursor.visible = false
		pin_cursor_layer.add_child(_win_vr_pin_cursor)

	if _wv_viewport != null:
		var wv_cursor_layer := CanvasLayer.new()
		wv_cursor_layer.name = "VRWebViewMouseCursorLayer"
		wv_cursor_layer.layer = 100
		_wv_viewport.add_child(wv_cursor_layer)

		_win_vr_wv_cursor = TextureRect.new()
		_win_vr_wv_cursor.name = "VRWebViewMouseCursor"
		_win_vr_wv_cursor.texture = cursor_tex
		_win_vr_wv_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_win_vr_wv_cursor.visible = false
		wv_cursor_layer.add_child(_win_vr_wv_cursor)

	_setup_win_seek_hud()

func _setup_win_seek_hud() -> void:
	if xr_camera == null:
		return
	_win_seek_hud = Node3D.new()
	_win_seek_hud.name = "WindowsSeekHUD"
	_win_seek_hud.position = Vector3(0.0, -0.02, -1.65)
	_win_seek_hud.visible = false
	xr_camera.add_child(_win_seek_hud)

	# Outer thin cyan rim
	var rim_mat := StandardMaterial3D.new()
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.albedo_color = Color(0.28, 0.74, 1.0, 0.72)
	rim_mat.no_depth_test = true
	rim_mat.render_priority = 40
	var rim_q := QuadMesh.new()
	rim_q.size = Vector2(0.550, 0.112)
	var rim_inst := MeshInstance3D.new()
	rim_inst.mesh = rim_q
	rim_inst.material_override = rim_mat
	rim_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_seek_hud.add_child(rim_inst)

	# Dark translucent card background
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.albedo_color = Color(0.05, 0.075, 0.125, 0.90)
	bg_mat.no_depth_test = true
	bg_mat.render_priority = 41
	var bg_q := QuadMesh.new()
	bg_q.size = Vector2(0.542, 0.104)
	var bg_inst := MeshInstance3D.new()
	bg_inst.mesh = bg_q
	bg_inst.material_override = bg_mat
	bg_inst.position = Vector3(0.0, 0.0, 0.001)
	bg_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_seek_hud.add_child(bg_inst)

	# Time readout ("04:12 / 18:30")
	_win_seek_time_lbl = Label3D.new()
	_win_seek_time_lbl.text = "00:00 / 00:00"
	_win_seek_time_lbl.font_size = 44
	_win_seek_time_lbl.pixel_size = 0.00055
	_win_seek_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_win_seek_time_lbl.position = Vector3(-WIN_SEEK_BAR_W * 0.5, 0.020, 0.003)
	_win_seek_time_lbl.shaded = false
	_win_seek_time_lbl.no_depth_test = true
	_win_seek_time_lbl.modulate = Color(0.95, 0.98, 1.0, 1.0)
	_win_seek_time_lbl.outline_size = 5
	_win_seek_time_lbl.outline_modulate = Color(0.02, 0.04, 0.08, 0.90)
	_win_seek_time_lbl.render_priority = 44
	_win_seek_time_lbl.outline_render_priority = 43
	_win_seek_time_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_seek_hud.add_child(_win_seek_time_lbl)

	# Relative seek delta badge ("+30s" / "-10s")
	_win_seek_delta_lbl = Label3D.new()
	_win_seek_delta_lbl.text = ""
	_win_seek_delta_lbl.font_size = 40
	_win_seek_delta_lbl.pixel_size = 0.00055
	_win_seek_delta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_win_seek_delta_lbl.position = Vector3(WIN_SEEK_BAR_W * 0.5, 0.020, 0.003)
	_win_seek_delta_lbl.shaded = false
	_win_seek_delta_lbl.no_depth_test = true
	_win_seek_delta_lbl.modulate = Color(0.38, 0.86, 1.0, 1.0)
	_win_seek_delta_lbl.outline_size = 5
	_win_seek_delta_lbl.outline_modulate = Color(0.02, 0.04, 0.08, 0.90)
	_win_seek_delta_lbl.render_priority = 44
	_win_seek_delta_lbl.outline_render_priority = 43
	_win_seek_delta_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_seek_hud.add_child(_win_seek_delta_lbl)

	# Progress bar track
	var tr_mat := StandardMaterial3D.new()
	tr_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tr_mat.albedo_color = Color(0.16, 0.22, 0.33, 0.96)
	tr_mat.no_depth_test = true
	tr_mat.render_priority = 42
	var tr_q := QuadMesh.new()
	tr_q.size = Vector2(WIN_SEEK_BAR_W, WIN_SEEK_BAR_H)
	var tr_inst := MeshInstance3D.new()
	tr_inst.mesh = tr_q
	tr_inst.material_override = tr_mat
	tr_inst.position = Vector3(0.0, WIN_SEEK_BAR_Y, 0.002)
	tr_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_seek_hud.add_child(tr_inst)

	# Progress bar cyan fill
	var fl_mat := StandardMaterial3D.new()
	fl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fl_mat.albedo_color = Color(0.24, 0.74, 1.0, 1.0)
	fl_mat.no_depth_test = true
	fl_mat.render_priority = 43
	var fl_q := QuadMesh.new()
	fl_q.size = Vector2(WIN_SEEK_BAR_W, WIN_SEEK_BAR_H)
	_win_seek_fill_mesh = MeshInstance3D.new()
	_win_seek_fill_mesh.mesh = fl_q
	_win_seek_fill_mesh.material_override = fl_mat
	_win_seek_fill_mesh.position = Vector3(-WIN_SEEK_BAR_W * 0.5, WIN_SEEK_BAR_Y, 0.003)
	_win_seek_fill_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_seek_hud.add_child(_win_seek_fill_mesh)

	# Crisp white position thumb
	var th_mat := StandardMaterial3D.new()
	th_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	th_mat.albedo_color = Color(0.98, 0.99, 1.0, 1.0)
	th_mat.no_depth_test = true
	th_mat.render_priority = 44
	var th_q := QuadMesh.new()
	th_q.size = Vector2(0.010, 0.028)
	_win_seek_thumb_mesh = MeshInstance3D.new()
	_win_seek_thumb_mesh.mesh = th_q
	_win_seek_thumb_mesh.material_override = th_mat
	_win_seek_thumb_mesh.position = Vector3(-WIN_SEEK_BAR_W * 0.5, WIN_SEEK_BAR_Y, 0.004)
	_win_seek_thumb_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_seek_hud.add_child(_win_seek_thumb_mesh)

static func _format_seek_ms(ms: int) -> String:
	var total_sec := int(maxi(ms, 0) / 1000)
	var hrs := total_sec / 3600
	var mins := (total_sec % 3600) / 60
	var secs := total_sec % 60
	if hrs > 0:
		return "%d:%02d:%02d" % [hrs, mins, secs]
	return "%02d:%02d" % [mins, secs]

func _on_seek_performed(target_ms: int, dur_ms: int, delta_ms: int) -> void:
	if not _is_windows or _win_seek_hud == null:
		return
	if ui_anchor != null and ui_anchor.visible:
		return
	if player_controller == null or not player_controller._has_video_loaded or player_controller._viewing_image:
		return
	var ratio := clampf(float(target_ms) / float(dur_ms), 0.0, 1.0) if dur_ms > 0 else 0.0
	if _win_seek_time_lbl:
		_win_seek_time_lbl.text = "%s / %s" % [_format_seek_ms(target_ms), _format_seek_ms(dur_ms)]
	if _win_seek_delta_lbl:
		if delta_ms > 0:
			_win_seek_delta_lbl.text = "+%ds" % int(round(float(delta_ms) / 1000.0))
		elif delta_ms < 0:
			_win_seek_delta_lbl.text = "−%ds" % int(round(float(-delta_ms) / 1000.0))
		else:
			_win_seek_delta_lbl.text = ""
	var left_x := -WIN_SEEK_BAR_W * 0.5
	if _win_seek_fill_mesh:
		var fill_w := maxf(0.002, WIN_SEEK_BAR_W * ratio)
		_win_seek_fill_mesh.visible = (ratio > 0.001)
		_win_seek_fill_mesh.scale = Vector3(fill_w / WIN_SEEK_BAR_W, 1.0, 1.0)
		_win_seek_fill_mesh.position = Vector3(left_x + fill_w * 0.5, WIN_SEEK_BAR_Y, 0.003)
	if _win_seek_thumb_mesh:
		_win_seek_thumb_mesh.position = Vector3(left_x + WIN_SEEK_BAR_W * ratio, WIN_SEEK_BAR_Y, 0.004)
	_win_seek_hud.visible = true
	_win_seek_hud_timer = WIN_SEEK_HUD_HIDE_SEC

func _setup_win_sub_pos_hud() -> void:
	if xr_camera == null or _win_sub_pos_hud != null:
		return
	_win_sub_pos_hud = Node3D.new()
	_win_sub_pos_hud.name = "WindowsSubPosHUD"
	_win_sub_pos_hud.position = Vector3(0.0, -0.105, -1.65)
	_win_sub_pos_hud.visible = false
	xr_camera.add_child(_win_sub_pos_hud)

	var rim_mat := StandardMaterial3D.new()
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.albedo_color = Color(0.28, 0.74, 1.0, 0.72)
	rim_mat.no_depth_test = true
	rim_mat.render_priority = 40
	var rim_q := QuadMesh.new()
	rim_q.size = Vector2(0.320, 0.068)
	var rim_inst := MeshInstance3D.new()
	rim_inst.mesh = rim_q
	rim_inst.material_override = rim_mat
	rim_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_sub_pos_hud.add_child(rim_inst)

	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.albedo_color = Color(0.05, 0.075, 0.125, 0.90)
	bg_mat.no_depth_test = true
	bg_mat.render_priority = 41
	var bg_q := QuadMesh.new()
	bg_q.size = Vector2(0.312, 0.060)
	var bg_inst := MeshInstance3D.new()
	bg_inst.mesh = bg_q
	bg_inst.material_override = bg_mat
	bg_inst.position = Vector3(0.0, 0.0, 0.001)
	bg_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_sub_pos_hud.add_child(bg_inst)

	_win_sub_pos_lbl = Label3D.new()
	_win_sub_pos_lbl.text = "Subtitle Y: -12°"
	_win_sub_pos_lbl.font_size = 42
	_win_sub_pos_lbl.pixel_size = 0.00054
	_win_sub_pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_win_sub_pos_lbl.position = Vector3(0.0, 0.0, 0.003)
	_win_sub_pos_lbl.shaded = false
	_win_sub_pos_lbl.no_depth_test = true
	_win_sub_pos_lbl.modulate = Color(0.95, 0.98, 1.0, 1.0)
	_win_sub_pos_lbl.outline_size = 5
	_win_sub_pos_lbl.outline_modulate = Color(0.02, 0.04, 0.08, 0.90)
	_win_sub_pos_lbl.render_priority = 44
	_win_sub_pos_lbl.outline_render_priority = 43
	_win_sub_pos_lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_win_sub_pos_hud.add_child(_win_sub_pos_lbl)

func _show_win_sub_pos_hud(deg: float) -> void:
	if _win_sub_pos_hud == null or _win_sub_pos_lbl == null:
		return
	var deg_i := int(round(deg))
	var val_str := "+%d°" % deg_i if deg_i > 0 else "%d°" % deg_i
	_win_sub_pos_lbl.text = "Subtitle Y: %s" % val_str
	_win_sub_pos_hud.visible = true
	_win_sub_pos_hud_timer = WIN_SEEK_HUD_HIDE_SEC

func _make_vr_mouse_cursor_texture() -> ImageTexture:
	# Clean 28x28 white pointer arrow with crisp dark outline (hotspot at (2, 2)).
	var sz := 28
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var poly := PackedVector2Array([
		Vector2(2, 2),
		Vector2(2, 23),
		Vector2(7.5, 18.0),
		Vector2(11.5, 25.5),
		Vector2(15.0, 24.0),
		Vector2(11.2, 16.5),
		Vector2(18.5, 16.5),
	])
	# Rasterize filled polygon + 1.5px dark border for sharp visibility in VR.
	for y in range(sz):
		for x in range(sz):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			if Geometry2D.is_point_in_polygon(p, poly):
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, 0.98))
	var out_img := img.duplicate() as Image
	for y in range(sz):
		for x in range(sz):
			if img.get_pixel(x, y).a > 0.5:
				continue
			var near := false
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					if dx * dx + dy * dy > 3:
						continue
					var nx := x + dx
					var ny := y + dy
					if nx >= 0 and nx < sz and ny >= 0 and ny < sz and img.get_pixel(nx, ny).a > 0.5:
						near = true
						break
				if near:
					break
			if near:
				out_img.set_pixel(x, y, Color(0.04, 0.08, 0.14, 0.95))
	return ImageTexture.create_from_image(out_img)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT and _is_windows:
		_on_desktop_mouse_exited()

func _on_desktop_mouse_active(vp_pos: Vector2) -> void:
	_win_mouse_in_window = true
	_win_mouse_in_adj = false
	_win_mouse_in_pin = false
	_win_mouse_in_wv = false
	_win_mouse_exit_hide_timer = -1.0
	_win_desktop_mouse_timer = WIN_DESKTOP_MOUSE_PRIORITY_SEC
	if left_pointer:
		left_pointer.desktop_mouse_priority = true
	if right_pointer:
		right_pointer.desktop_mouse_priority = true
	if _win_vr_adj_cursor:
		_win_vr_adj_cursor.visible = false
	if _win_vr_pin_cursor:
		_win_vr_pin_cursor.visible = false
	if _win_vr_wv_cursor:
		_win_vr_wv_cursor.visible = false
	if _win_vr_mouse_cursor:
		_win_vr_mouse_cursor.position = vp_pos - Vector2(2.0, 2.0)
		_win_vr_mouse_cursor.modulate = Color.WHITE
		_win_vr_mouse_cursor.visible = (ui_anchor == null or ui_anchor.visible)
	if player_controller != null and ui_anchor != null and ui_anchor.visible:
		player_controller.notify_user_button_or_pinch()

func _on_desktop_wv_mouse_active(wv_vp_pos: Vector2) -> void:
	_win_mouse_in_window = true
	_win_mouse_in_adj = false
	_win_mouse_in_pin = false
	_win_mouse_in_wv = true
	_win_mouse_exit_hide_timer = -1.0
	_win_desktop_mouse_timer = WIN_DESKTOP_MOUSE_PRIORITY_SEC
	if left_pointer:
		left_pointer.desktop_mouse_priority = true
	if right_pointer:
		right_pointer.desktop_mouse_priority = true
	if _win_vr_mouse_cursor:
		_win_vr_mouse_cursor.visible = false
	if _win_vr_adj_cursor:
		_win_vr_adj_cursor.visible = false
	if _win_vr_pin_cursor:
		_win_vr_pin_cursor.visible = false
	if _win_vr_wv_cursor:
		_win_vr_wv_cursor.position = wv_vp_pos - Vector2(2.0, 2.0)
		_win_vr_wv_cursor.modulate = Color.WHITE
		_win_vr_wv_cursor.visible = (_wv_anchor != null and _wv_anchor.visible)
	if player_controller != null:
		player_controller.notify_user_button_or_pinch()

func _on_desktop_adj_mouse_active(adj_vp_pos: Vector2) -> void:
	_win_mouse_in_window = true
	_win_mouse_in_adj = true
	_win_mouse_in_pin = false
	_win_mouse_in_wv = false
	_win_mouse_exit_hide_timer = -1.0
	_win_desktop_mouse_timer = WIN_DESKTOP_MOUSE_PRIORITY_SEC
	if left_pointer:
		left_pointer.desktop_mouse_priority = true
	if right_pointer:
		right_pointer.desktop_mouse_priority = true
	if _win_vr_mouse_cursor:
		_win_vr_mouse_cursor.visible = false
	if _win_vr_pin_cursor:
		_win_vr_pin_cursor.visible = false
	if _win_vr_wv_cursor:
		_win_vr_wv_cursor.visible = false
	if _win_vr_adj_cursor:
		_win_vr_adj_cursor.position = adj_vp_pos - Vector2(2.0, 2.0)
		_win_vr_adj_cursor.modulate = Color.WHITE
		_win_vr_adj_cursor.visible = (_adj_anchor == null or _adj_anchor.visible)
	if player_controller != null:
		player_controller.notify_user_button_or_pinch()

func _on_desktop_pin_mouse_active(pin_vp_pos: Vector2) -> void:
	_win_mouse_in_window = true
	_win_mouse_in_adj = false
	_win_mouse_in_pin = true
	_win_mouse_in_wv = false
	_win_mouse_exit_hide_timer = -1.0
	_win_desktop_mouse_timer = WIN_DESKTOP_MOUSE_PRIORITY_SEC
	if left_pointer:
		left_pointer.desktop_mouse_priority = true
	if right_pointer:
		right_pointer.desktop_mouse_priority = true
	if _win_vr_mouse_cursor:
		_win_vr_mouse_cursor.visible = false
	if _win_vr_adj_cursor:
		_win_vr_adj_cursor.visible = false
	if _win_vr_wv_cursor:
		_win_vr_wv_cursor.visible = false
	if _win_vr_pin_cursor:
		_win_vr_pin_cursor.position = pin_vp_pos - Vector2(2.0, 2.0)
		_win_vr_pin_cursor.modulate = Color.WHITE
		_win_vr_pin_cursor.visible = (_pin_anchor == null or _pin_anchor.visible)
	if player_controller != null:
		player_controller.notify_user_button_or_pinch()

func _on_desktop_mouse_exited() -> void:
	if not _is_windows:
		return
	_win_mouse_in_window = false
	_win_mouse_in_wv = false
	_update_win_outside_mouse_cursor()
	var has_video := player_controller != null and player_controller._has_video_loaded
	if has_video and ui_anchor != null and ui_anchor.visible:
		_win_mouse_exit_hide_timer = WIN_MOUSE_EXIT_HIDE_UI_SEC
	else:
		_win_mouse_exit_hide_timer = -1.0

func _compute_edge_clamped_cursor_pos(screen_mouse: Vector2, win_pos: Vector2, win_size: Vector2) -> Dictionary:
	if _win_desktop_tex_rect == null or ui_viewport == null:
		return { "valid": false, "inside": false, "draw_pos": Vector2.ZERO }
	var norm := Vector2(
		(screen_mouse.x - win_pos.x) / maxf(1.0, win_size.x),
		(screen_mouse.y - win_pos.y) / maxf(1.0, win_size.y)
	)
	var rect_local := norm * _win_desktop_tex_rect.size
	var mapped := _desktop_pos_to_ui_vp(rect_local)
	var vp_pos: Vector2 = mapped["pos"]
	var vp_sz := Vector2(ui_viewport.size)
	var draw_pos := Vector2(
		clampf(vp_pos.x - 2.0, 0.0, maxf(0.0, vp_sz.x - 20.0)),
		clampf(vp_pos.y - 2.0, 0.0, maxf(0.0, vp_sz.y - 24.0))
	)
	return { "valid": true, "inside": bool(mapped["inside"]), "draw_pos": draw_pos }

func _update_win_outside_mouse_cursor() -> void:
	if not _is_windows or DisplayServer.get_name() == "headless":
		return
	var screen_mouse := Vector2(DisplayServer.mouse_get_position())
	var win_pos := Vector2(DisplayServer.window_get_position())
	var win_size := Vector2(DisplayServer.window_get_size())

	# If PIN pad is open while main UI is hidden (e.g. Kiosk unlock), keep cursor visible/clamped on PIN pad!
	var pin_open := _pin_anchor != null and _pin_anchor.visible and _win_desktop_pin_rect != null and _pin_viewport != null and _win_vr_pin_cursor != null
	if pin_open and (ui_anchor == null or not ui_anchor.visible):
		if _win_vr_mouse_cursor:
			_win_vr_mouse_cursor.visible = false
		if not _win_mouse_in_pin and _win_desktop_tex_rect != null:
			var norm := Vector2(
				(screen_mouse.x - win_pos.x) / maxf(1.0, win_size.x),
				(screen_mouse.y - win_pos.y) / maxf(1.0, win_size.y)
			)
			var canvas_pos := norm * _win_desktop_tex_rect.size
			var pin_local := canvas_pos - _win_desktop_pin_rect.global_position
			var pmapped := _desktop_pos_to_rect_vp(_win_desktop_pin_rect, _pin_viewport, pin_local)
			var pvp: Vector2 = pmapped["pos"]
			var psz := Vector2(_pin_viewport.size)
			_win_vr_pin_cursor.position = Vector2(
				clampf(pvp.x - 2.0, 0.0, maxf(0.0, psz.x - 20.0)),
				clampf(pvp.y - 2.0, 0.0, maxf(0.0, psz.y - 24.0))
			)
			_win_vr_pin_cursor.modulate = Color.WHITE if bool(pmapped["inside"]) else Color(1.0, 0.84, 0.36, 0.96)
			_win_vr_pin_cursor.visible = true
		return

	# While WebView is active in VR on Windows (Main UI stays hidden), keep mouse cursor visible/clamped on WebView!
	var wv_open := _wv_anchor != null and _wv_anchor.visible and _wv_viewport != null and _win_vr_wv_cursor != null
	if wv_open:
		if _win_vr_mouse_cursor:
			_win_vr_mouse_cursor.visible = false
		if not _win_mouse_in_wv and not _win_mouse_in_adj and not _win_mouse_in_pin and _win_desktop_tex_rect != null:
			var norm := Vector2(
				(screen_mouse.x - win_pos.x) / maxf(1.0, win_size.x),
				(screen_mouse.y - win_pos.y) / maxf(1.0, win_size.y)
			)
			var rect_local := norm * _win_desktop_tex_rect.size
			var wmapped := _desktop_pos_to_rect_vp(_win_desktop_tex_rect, _wv_viewport, rect_local)
			var wvp: Vector2 = wmapped["pos"]
			var wsz := Vector2(_wv_viewport.size)
			_win_vr_wv_cursor.position = Vector2(
				clampf(wvp.x - 2.0, 0.0, maxf(0.0, wsz.x - 20.0)),
				clampf(wvp.y - 2.0, 0.0, maxf(0.0, wsz.y - 24.0))
			)
			_win_vr_wv_cursor.modulate = Color.WHITE if bool(wmapped["inside"]) else Color(1.0, 0.84, 0.36, 0.96)
			_win_vr_wv_cursor.visible = true
		return

	if _win_vr_mouse_cursor == null or ui_viewport == null or _win_desktop_tex_rect == null:
		return
	if ui_anchor == null or not ui_anchor.visible:
		_win_vr_mouse_cursor.visible = false
		return
	if _win_mouse_in_window or _win_mouse_in_adj or _win_mouse_in_pin:
		return
	var res := _compute_edge_clamped_cursor_pos(screen_mouse, win_pos, win_size)
	if not bool(res["valid"]):
		return
	_win_vr_mouse_cursor.position = res["draw_pos"]
	_win_vr_mouse_cursor.modulate = Color.WHITE if bool(res["inside"]) else Color(1.0, 0.84, 0.36, 0.96)
	_win_vr_mouse_cursor.visible = true

func _setup_webview_window() -> void:
	_wv_anchor = Node3D.new()
	_wv_anchor.name = "WebViewAnchor"
	_wv_anchor.visible = false
	add_child(_wv_anchor)

	_wv_viewport = SubViewport.new()
	_wv_viewport.name = "WebViewSubViewport"
	_wv_viewport.size = Vector2i(1280, 760)
	_wv_viewport.transparent_bg = true
	_wv_viewport.handle_input_locally = false
	_wv_viewport.gui_embed_subwindows = true
	_wv_viewport.msaa_2d = Viewport.MSAA_2X
	_wv_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_wv_anchor.add_child(_wv_viewport)

	_wv_ui = WebViewPanelUIScript.new()
	_wv_ui.name = "WebViewPanelUI"
	_wv_viewport.add_child(_wv_ui)
	_wv_ui.attach_controller(player_controller)

	_wv_panel_mesh = MeshInstance3D.new()
	_wv_panel_mesh.name = "WebViewPanelMesh"
	_wv_panel_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(1.92, 1.14)
	_wv_panel_mesh.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.albedo_texture = _wv_viewport.get_texture()
	mat.render_priority = 10
	_wv_panel_mesh.material_override = mat
	_wv_anchor.add_child(_wv_panel_mesh)

	# Reparent Android OpenXR WebView composition layers onto the independent WebViewAnchor.
	if player_controller.webview_quad and player_controller.webview_quad.get_parent() != _wv_anchor:
		if player_controller.webview_quad.get_parent():
			player_controller.webview_quad.get_parent().remove_child(player_controller.webview_quad)
		_wv_anchor.add_child(player_controller.webview_quad)
	if player_controller.webview_cylinder and player_controller.webview_cylinder.get_parent() != _wv_anchor:
		if player_controller.webview_cylinder.get_parent():
			player_controller.webview_cylinder.get_parent().remove_child(player_controller.webview_cylinder)
		_wv_anchor.add_child(player_controller.webview_cylinder)

	player_controller.webview_anchor = _wv_anchor
	left_pointer.webview_panel_node = _wv_anchor
	left_pointer.webview_viewport = _wv_viewport
	left_pointer.webview_panel_size = player_controller.get_webview_size()
	right_pointer.webview_panel_node = _wv_anchor
	right_pointer.webview_viewport = _wv_viewport
	right_pointer.webview_panel_size = player_controller.get_webview_size()
	left_pointer.webview_control_hit_test = _wv_ui.is_webview_control_at
	right_pointer.webview_control_hit_test = _wv_ui.is_webview_control_at
	left_pointer.webview_scroll_updated.connect(_wv_ui.scroll_by_stick)
	right_pointer.webview_scroll_updated.connect(_wv_ui.scroll_by_stick)

func _setup_adjustment_window() -> void:
	_adj_anchor = Node3D.new()
	_adj_anchor.name = "AdjustmentAnchor"
	_adj_anchor.visible = false
	add_child(_adj_anchor)

	_adj_viewport = SubViewport.new()
	_adj_viewport.name = "AdjustmentSubViewport"
	_adj_viewport.size = ADJ_VIEWPORT_SIZE
	_adj_viewport.transparent_bg = true
	_adj_viewport.msaa_2d = Viewport.MSAA_2X
	_adj_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_adj_anchor.add_child(_adj_viewport)

	_adj_ui = AdjustmentPanelUIScript.new()
	_adj_ui.name = "AdjustmentPanelUI"
	_adj_viewport.add_child(_adj_ui)
	_adj_ui.attach_controller(player_controller)

	_adj_panel_mesh = MeshInstance3D.new()
	_adj_panel_mesh.name = "AdjustmentPanelMesh"
	_adj_panel_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = ADJ_PANEL_SIZE
	_adj_panel_mesh.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.albedo_texture = _adj_viewport.get_texture()
	mat.render_priority = 10
	_adj_panel_mesh.material_override = mat
	_adj_anchor.add_child(_adj_panel_mesh)

	player_controller.adjustment_anchor = _adj_anchor
	left_pointer.aux_panel_node = _adj_anchor
	left_pointer.aux_viewport = _adj_viewport
	left_pointer.aux_panel_size = ADJ_PANEL_SIZE
	right_pointer.aux_panel_node = _adj_anchor
	right_pointer.aux_viewport = _adj_viewport
	right_pointer.aux_panel_size = ADJ_PANEL_SIZE

func _setup_pin_pad_window() -> void:
	_pin_anchor = Node3D.new()
	_pin_anchor.name = "PinPadAnchor"
	_pin_anchor.visible = false
	add_child(_pin_anchor)

	_pin_viewport = SubViewport.new()
	_pin_viewport.name = "PinPadSubViewport"
	_pin_viewport.size = PIN_VIEWPORT_SIZE
	_pin_viewport.transparent_bg = true
	_pin_viewport.msaa_2d = Viewport.MSAA_2X
	_pin_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_pin_anchor.add_child(_pin_viewport)

	_pin_ui = PinPadUIScript.new()
	_pin_ui.name = "PinPadUI"
	_pin_viewport.add_child(_pin_ui)
	_pin_ui.attach_controller(player_controller)

	_pin_panel_mesh = MeshInstance3D.new()
	_pin_panel_mesh.name = "PinPadPanelMesh"
	_pin_panel_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = PIN_PANEL_SIZE
	_pin_panel_mesh.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.albedo_texture = _pin_viewport.get_texture()
	mat.render_priority = 15
	_pin_panel_mesh.material_override = mat
	_pin_anchor.add_child(_pin_panel_mesh)

	player_controller.pin_pad_anchor = _pin_anchor
	left_pointer.pin_panel_node = _pin_anchor
	left_pointer.pin_viewport = _pin_viewport
	left_pointer.pin_panel_size = PIN_PANEL_SIZE
	right_pointer.pin_panel_node = _pin_anchor
	right_pointer.pin_viewport = _pin_viewport
	right_pointer.pin_panel_size = PIN_PANEL_SIZE

func _desktop_pos_to_rect_vp(tex_rect: TextureRect, vp: SubViewport, local_pos: Vector2) -> Dictionary:
	if tex_rect == null or vp == null:
		return { "inside": false, "pos": Vector2.ZERO, "scale": Vector2.ONE }
	var rect_sz := tex_rect.size
	var vp_sz := Vector2(vp.size)
	if rect_sz.x <= 1.0 or rect_sz.y <= 1.0 or vp_sz.x <= 1.0 or vp_sz.y <= 1.0:
		return { "inside": false, "pos": Vector2.ZERO, "scale": Vector2.ONE }
	var scale_fit := minf(rect_sz.x / vp_sz.x, rect_sz.y / vp_sz.y)
	var drawn_sz := vp_sz * scale_fit
	var offset := (rect_sz - drawn_sz) * 0.5
	var rel := local_pos - offset
	var inside := rel.x >= 0.0 and rel.y >= 0.0 and rel.x <= drawn_sz.x and rel.y <= drawn_sz.y
	var vp_pos := Vector2(
		clampf(rel.x / scale_fit, 0.0, vp_sz.x),
		clampf(rel.y / scale_fit, 0.0, vp_sz.y)
	)
	return { "inside": inside, "pos": vp_pos, "scale": Vector2(1.0 / scale_fit, 1.0 / scale_fit) }

func _desktop_pos_to_ui_vp(local_pos: Vector2) -> Dictionary:
	return _desktop_pos_to_rect_vp(_win_desktop_tex_rect, ui_viewport, local_pos)

func _forward_adj_margin_to_main_ui(event: InputEvent) -> void:
	if _win_desktop_adj_rect == null or _win_desktop_tex_rect == null:
		return
	var offset := _win_desktop_adj_rect.global_position - _win_desktop_tex_rect.global_position
	var fwd := event.duplicate() as InputEvent
	if fwd is InputEventMouse:
		var me := fwd as InputEventMouse
		me.position = me.position + offset
	_on_desktop_ui_gui_input(fwd)

func _on_desktop_adj_gui_input(event: InputEvent) -> void:
	if _adj_viewport == null or _win_desktop_adj_rect == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var mapped := _desktop_pos_to_rect_vp(_win_desktop_adj_rect, _adj_viewport, mb.position)
		if not bool(mapped["inside"]):
			_win_mouse_in_adj = false
			if _win_vr_adj_cursor:
				_win_vr_adj_cursor.visible = false
			_forward_adj_margin_to_main_ui(mb)
			return
		_on_desktop_adj_mouse_active(mapped["pos"])
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			var pre_mm := InputEventMouseMotion.new()
			pre_mm.position = mapped["pos"]
			pre_mm.global_position = mapped["pos"]
			_adj_viewport.push_input(pre_mm)
		var fwd := mb.duplicate() as InputEventMouseButton
		fwd.position = mapped["pos"]
		fwd.global_position = mapped["pos"]
		_adj_viewport.push_input(fwd)
		_win_desktop_adj_rect.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var mapped := _desktop_pos_to_rect_vp(_win_desktop_adj_rect, _adj_viewport, mm.position)
		if not bool(mapped["inside"]):
			_win_mouse_in_adj = false
			if _win_vr_adj_cursor:
				_win_vr_adj_cursor.visible = false
			_forward_adj_margin_to_main_ui(mm)
			return
		_on_desktop_adj_mouse_active(mapped["pos"])
		var fwd := mm.duplicate() as InputEventMouseMotion
		fwd.position = mapped["pos"]
		fwd.global_position = mapped["pos"]
		fwd.relative = mm.relative * (mapped["scale"] as Vector2)
		_adj_viewport.push_input(fwd)
		_win_desktop_adj_rect.accept_event()

func _on_desktop_pin_gui_input(event: InputEvent) -> void:
	if _pin_viewport == null or _win_desktop_pin_rect == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var mapped := _desktop_pos_to_rect_vp(_win_desktop_pin_rect, _pin_viewport, mb.position)
		if not bool(mapped["inside"]):
			_win_mouse_in_pin = false
			if _win_vr_pin_cursor and (ui_anchor != null and ui_anchor.visible):
				_win_vr_pin_cursor.visible = false
			if mb.pressed:
				return
		else:
			_on_desktop_pin_mouse_active(mapped["pos"])
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			var pre_mm := InputEventMouseMotion.new()
			pre_mm.position = mapped["pos"]
			pre_mm.global_position = mapped["pos"]
			_pin_viewport.push_input(pre_mm)
		var fwd := mb.duplicate() as InputEventMouseButton
		fwd.position = mapped["pos"]
		fwd.global_position = mapped["pos"]
		_pin_viewport.push_input(fwd)
		_win_desktop_pin_rect.accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var mapped := _desktop_pos_to_rect_vp(_win_desktop_pin_rect, _pin_viewport, mm.position)
		if bool(mapped["inside"]):
			_on_desktop_pin_mouse_active(mapped["pos"])
		else:
			_win_mouse_in_pin = false
			if ui_anchor != null and ui_anchor.visible:
				if _win_vr_pin_cursor:
					_win_vr_pin_cursor.visible = false
				var offset := _win_desktop_pin_rect.global_position - _win_desktop_tex_rect.global_position
				var fwd_main := mm.duplicate() as InputEventMouseMotion
				fwd_main.position = mm.position + offset
				_on_desktop_ui_gui_input(fwd_main)
				return
		var fwd := mm.duplicate() as InputEventMouseMotion
		fwd.position = mapped["pos"]
		fwd.global_position = mapped["pos"]
		fwd.relative = mm.relative * (mapped["scale"] as Vector2)
		_pin_viewport.push_input(fwd)
		_win_desktop_pin_rect.accept_event()

func _on_desktop_ui_gui_input(event: InputEvent) -> void:
	if ui_viewport == null:
		return
	if player_controller != null and player_controller.kiosk_mode_active:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			player_controller.show_ui()
			_win_desktop_tex_rect.accept_event()
		return
	# On Windows while WebView is active, Main UI stays hidden in VR until WebView closes.
	# Route desktop mouse movement, clicks, right-clicks, and wheel directly to the VR WebView
	# and display the virtual mouse cursor inside WebViewSubViewport (desktop window stays Main UI only).
	var wv_active := player_controller != null and player_controller.is_webview_open() and _wv_viewport != null
	if wv_active:
		if event is InputEventMouseButton:
			var mb_wv := event as InputEventMouseButton
			var mapped_wv := _desktop_pos_to_rect_vp(_win_desktop_tex_rect, _wv_viewport, mb_wv.position)
			if not bool(mapped_wv["inside"]) and mb_wv.pressed:
				return
			_on_desktop_wv_mouse_active(mapped_wv["pos"])
			if mb_wv.pressed and mb_wv.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
				var pre_mm_wv := InputEventMouseMotion.new()
				pre_mm_wv.position = mapped_wv["pos"]
				pre_mm_wv.global_position = mapped_wv["pos"]
				_wv_viewport.push_input(pre_mm_wv)
			var fwd_wv := mb_wv.duplicate() as InputEventMouseButton
			fwd_wv.position = mapped_wv["pos"]
			fwd_wv.global_position = mapped_wv["pos"]
			_wv_viewport.push_input(fwd_wv)
			_win_desktop_tex_rect.accept_event()
			if not player_controller.is_webview_open():
				_win_mouse_in_wv = false
				if _win_vr_wv_cursor:
					_win_vr_wv_cursor.visible = false
				if ui_anchor != null and ui_anchor.visible:
					_on_desktop_mouse_active(mapped_wv["pos"])
		elif event is InputEventMouseMotion:
			var mm_wv := event as InputEventMouseMotion
			var mapped_wv := _desktop_pos_to_rect_vp(_win_desktop_tex_rect, _wv_viewport, mm_wv.position)
			_on_desktop_wv_mouse_active(mapped_wv["pos"])
			var fwd_wv := mm_wv.duplicate() as InputEventMouseMotion
			fwd_wv.position = mapped_wv["pos"]
			fwd_wv.global_position = mapped_wv["pos"]
			fwd_wv.relative = mm_wv.relative * (mapped_wv["scale"] as Vector2)
			_wv_viewport.push_input(fwd_wv)
			_win_desktop_tex_rect.accept_event()
		return
	# When the VR UI is hidden:
	# - Fresh mouse button press wakes UI immediately (without forwarding click to buttons underneath).
	# - Mouse movement wakes UI only after the 1-second post-hide cooldown has elapsed.
	if ui_anchor != null and not ui_anchor.visible:
		if _win_last_ui_visible:
			_win_last_ui_visible = false
			_win_hide_ui_cooldown = WIN_HIDE_UI_WAKE_COOLDOWN_SEC
		if event is InputEventMouseButton:
			var mb_wake := event as InputEventMouseButton
			if mb_wake.pressed:
				var wake_mapped := _desktop_pos_to_ui_vp(mb_wake.position)
				if player_controller != null:
					player_controller.show_ui()
				_win_last_ui_visible = (ui_anchor != null and ui_anchor.visible)
				_win_hide_ui_cooldown = 0.0
				_on_desktop_mouse_active(wake_mapped["pos"])
				_win_desktop_tex_rect.accept_event()
		elif event is InputEventMouseMotion:
			if _win_hide_ui_cooldown <= 0.0:
				var mm_wake := event as InputEventMouseMotion
				var wake_mapped := _desktop_pos_to_ui_vp(mm_wake.position)
				if player_controller != null and not player_controller.kiosk_mode_active:
					player_controller.show_ui()
				_win_last_ui_visible = (ui_anchor != null and ui_anchor.visible)
				_on_desktop_mouse_active(wake_mapped["pos"])
				_win_desktop_tex_rect.accept_event()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var mapped := _desktop_pos_to_ui_vp(mb.position)
		if not bool(mapped["inside"]) and mb.pressed:
			return
		var was_vis := (ui_anchor != null and ui_anchor.visible)
		_on_desktop_mouse_active(mapped["pos"])
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			var pre_mm := InputEventMouseMotion.new()
			pre_mm.position = mapped["pos"]
			pre_mm.global_position = mapped["pos"]
			ui_viewport.push_input(pre_mm)
		var fwd := mb.duplicate() as InputEventMouseButton
		fwd.position = mapped["pos"]
		fwd.global_position = mapped["pos"]
		ui_viewport.push_input(fwd)
		_win_desktop_tex_rect.accept_event()
		if player_controller != null and player_controller.is_webview_open():
			_win_last_ui_visible = false
			_win_hide_ui_cooldown = WIN_HIDE_UI_WAKE_COOLDOWN_SEC
			_on_desktop_wv_mouse_active(mapped["pos"])
		elif was_vis and ui_anchor != null and not ui_anchor.visible:
			_win_last_ui_visible = false
			_win_hide_ui_cooldown = WIN_HIDE_UI_WAKE_COOLDOWN_SEC
			if _win_vr_mouse_cursor:
				_win_vr_mouse_cursor.visible = false
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		var mapped := _desktop_pos_to_ui_vp(mm.position)
		_on_desktop_mouse_active(mapped["pos"])
		var fwd := mm.duplicate() as InputEventMouseMotion
		fwd.position = mapped["pos"]
		fwd.global_position = mapped["pos"]
		fwd.relative = mm.relative * (mapped["scale"] as Vector2)
		ui_viewport.push_input(fwd)
		_win_desktop_tex_rect.accept_event()

func _input(event: InputEvent) -> void:
	if not _is_windows or ui_viewport == null:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if player_controller != null and player_controller.is_pin_pad_open() and _pin_ui != null:
			if ke.pressed and not ke.echo:
				if ke.keycode >= KEY_0 and ke.keycode <= KEY_9:
					_pin_ui.call("push_digit", str(ke.keycode - KEY_0))
					get_viewport().set_input_as_handled()
					return
				elif ke.keycode >= KEY_KP_0 and ke.keycode <= KEY_KP_9:
					_pin_ui.call("push_digit", str(ke.keycode - KEY_KP_0))
					get_viewport().set_input_as_handled()
					return
				elif ke.keycode == KEY_BACKSPACE:
					_pin_ui.call("backspace")
					get_viewport().set_input_as_handled()
					return
				elif ke.keycode == KEY_ESCAPE:
					player_controller.close_pin_pad()
					get_viewport().set_input_as_handled()
					return
			return
		var wv_focus := _wv_viewport.gui_get_focus_owner() if (_wv_viewport != null and _wv_anchor != null and _wv_anchor.visible) else null
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE and player_controller != null and player_controller.is_webview_open():
			if wv_focus != null:
				wv_focus.release_focus()
			player_controller.set_webview_open(false)
			if not player_controller.kiosk_mode_active and ui_anchor != null and not ui_anchor.visible:
				player_controller.show_ui()
			get_viewport().set_input_as_handled()
			return
		if wv_focus != null and wv_focus.is_visible_in_tree() and (wv_focus is LineEdit or wv_focus is TextEdit):
			_wv_viewport.push_input(ke)
			get_viewport().set_input_as_handled()
			return
		var focus_owner := ui_viewport.gui_get_focus_owner()
		if focus_owner != null and focus_owner.is_visible_in_tree() and (focus_owner is LineEdit or focus_owner is TextEdit):
			ui_viewport.push_input(ke)
			get_viewport().set_input_as_handled()
			return
		if not ke.pressed or player_controller == null:
			return
		# When WebView is open in VR and Main UI is not focused in front, forward physical keyboard typing to WebView
		if player_controller.is_webview_open() and (ui_anchor == null or not ui_anchor.visible):
			if _forward_win_key_to_webview(ke):
				get_viewport().set_input_as_handled()
				return
		match ke.keycode:
			KEY_UP:
				if ke.ctrl_pressed:
					player_controller.nudge_vertical_position(2.0)
				else:
					player_controller.set_subtitle_pos_y(player_controller.subtitle_pos_deg + 1.0)
				get_viewport().set_input_as_handled()
			KEY_DOWN:
				if ke.ctrl_pressed:
					player_controller.nudge_vertical_position(-2.0)
				else:
					player_controller.set_subtitle_pos_y(player_controller.subtitle_pos_deg - 1.0)
				get_viewport().set_input_as_handled()
			KEY_LEFT:
				if ke.ctrl_pressed:
					player_controller.nudge_horizontal_position(-2.0)
				elif not ke.echo:
					player_controller.seek_relative(-10000)
				get_viewport().set_input_as_handled()
			KEY_RIGHT:
				if ke.ctrl_pressed:
					player_controller.nudge_horizontal_position(2.0)
				elif not ke.echo:
					player_controller.seek_relative(30000)
				get_viewport().set_input_as_handled()
			KEY_PAGEUP:
				if not ke.echo:
					player_controller.play_previous_in_folder()
				get_viewport().set_input_as_handled()
			KEY_PAGEDOWN:
				if not ke.echo:
					player_controller.play_next_in_folder()
				get_viewport().set_input_as_handled()
			KEY_ESCAPE:
				if not ke.echo:
					player_controller.toggle_ui()
				get_viewport().set_input_as_handled()
			KEY_HOME, KEY_END:
				if not ke.echo:
					if player_controller._has_video_loaded:
						player_controller.recenter_video()
					else:
						player_controller.center_ui()
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				if not ke.echo and DisplayServer.get_name() != "headless":
					var cur_mode := DisplayServer.window_get_mode()
					if cur_mode == DisplayServer.WINDOW_MODE_MAXIMIZED or cur_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or cur_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
						DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
					else:
						DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
				get_viewport().set_input_as_handled()
			KEY_F1, KEY_F2, KEY_F3, KEY_F4:
				if not ke.echo and not player_controller.kiosk_mode_active:
					if player_controller.is_webview_open():
						player_controller.set_webview_open(false)
					if ui_anchor != null and not ui_anchor.visible:
						player_controller.show_ui()
					if vr_ui != null:
						var tab_idx := 0
						match ke.keycode:
							KEY_F1: tab_idx = 0 # Player
							KEY_F2: tab_idx = 1 # Network
							KEY_F3: tab_idx = 2 # Local Files
							KEY_F4: tab_idx = 4 # Help
						vr_ui._select_tab(tab_idx)
				get_viewport().set_input_as_handled()

func _forward_win_key_to_webview(ke: InputEventKey) -> bool:
	if player_controller == null:
		return false
	# Keep Esc, F1-F4, and Ctrl+Arrows for window/VR navigation
	if ke.keycode in [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4]:
		return false
	if ke.ctrl_pressed and ke.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]:
		return false
	var mods := 0
	if ke.alt_pressed:
		mods |= 1
	if ke.ctrl_pressed:
		mods |= 2
	if ke.meta_pressed:
		mods |= 4
	if ke.shift_pressed:
		mods |= 8
	if ke.ctrl_pressed and not ke.alt_pressed:
		if ke.keycode == KEY_A:
			player_controller.webview_send_key(65, "a", "KeyA", mods)
			return true
		elif ke.keycode == KEY_V:
			var clip := DisplayServer.clipboard_get()
			if not clip.is_empty():
				player_controller.webview_inject_text(clip)
			return true
		elif ke.keycode == KEY_C:
			player_controller.webview_send_key(67, "c", "KeyC", mods)
			return true
		elif ke.keycode == KEY_X:
			player_controller.webview_send_key(88, "x", "KeyX", mods)
			return true
	match ke.keycode:
		KEY_BACKSPACE:
			player_controller.webview_send_key(8, "Backspace", "Backspace", mods)
			return true
		KEY_ENTER, KEY_KP_ENTER:
			player_controller.webview_send_key(13, "Enter", "Enter", mods)
			return true
		KEY_TAB:
			player_controller.webview_send_key(9, "Tab", "Tab", mods)
			return true
		KEY_DELETE:
			player_controller.webview_send_key(46, "Delete", "Delete", mods)
			return true
		KEY_LEFT:
			player_controller.webview_send_key(37, "ArrowLeft", "ArrowLeft", mods)
			return true
		KEY_UP:
			player_controller.webview_send_key(38, "ArrowUp", "ArrowUp", mods)
			return true
		KEY_RIGHT:
			player_controller.webview_send_key(39, "ArrowRight", "ArrowRight", mods)
			return true
		KEY_DOWN:
			player_controller.webview_send_key(40, "ArrowDown", "ArrowDown", mods)
			return true
		KEY_HOME:
			player_controller.webview_send_key(36, "Home", "Home", mods)
			return true
		KEY_END:
			player_controller.webview_send_key(35, "End", "End", mods)
			return true
		KEY_PAGEUP:
			player_controller.webview_send_key(33, "PageUp", "PageUp", mods)
			return true
		KEY_PAGEDOWN:
			player_controller.webview_send_key(34, "PageDown", "PageDown", mods)
			return true
	if not ke.ctrl_pressed and not ke.alt_pressed and not ke.meta_pressed and ke.unicode >= 32:
		player_controller.webview_inject_text(String.chr(ke.unicode))
		return true
	return false

func _process(delta: float) -> void:
	# Windows: auto-hide both controllers if idle for >5s while a video is playing;
	# wake both immediately on any movement or button press from either controller.
	if _is_windows:
		if ui_anchor != null:
			var ui_vis_now := ui_anchor.visible
			if _win_last_ui_visible and not ui_vis_now:
				_win_hide_ui_cooldown = WIN_HIDE_UI_WAKE_COOLDOWN_SEC
			elif ui_vis_now:
				_win_hide_ui_cooldown = 0.0
			_win_last_ui_visible = ui_vis_now
		if _win_hide_ui_cooldown > 0.0:
			_win_hide_ui_cooldown = maxf(0.0, _win_hide_ui_cooldown - delta)
		if _win_seek_hud != null and _win_seek_hud.visible:
			if (ui_anchor != null and ui_anchor.visible) or player_controller == null or not player_controller._has_video_loaded:
				_win_seek_hud.visible = false
				_win_seek_hud_timer = 0.0
			else:
				_win_seek_hud_timer -= delta
				if _win_seek_hud_timer <= 0.0:
					_win_seek_hud.visible = false
					_win_seek_hud_timer = 0.0
		_update_win_outside_mouse_cursor()
	if _win_sub_pos_hud != null and _win_sub_pos_hud.visible:
		_win_sub_pos_hud_timer -= delta
		if _win_sub_pos_hud_timer <= 0.0:
			_win_sub_pos_hud.visible = false
			_win_sub_pos_hud_timer = 0.0
	if _is_windows and left_pointer and right_pointer:
		if _win_desktop_mouse_timer > 0.0:
			_win_desktop_mouse_timer = maxf(0.0, _win_desktop_mouse_timer - delta)
		var desk_prio := _win_desktop_mouse_timer > 0.0
		left_pointer.desktop_mouse_priority = desk_prio
		right_pointer.desktop_mouse_priority = desk_prio

		var has_video := player_controller != null and player_controller._has_video_loaded
		if _win_desktop_tex_rect != null and ui_anchor != null:
			var main_or_wv := ui_anchor.visible or (player_controller != null and player_controller.is_webview_open())
			_win_desktop_tex_rect.modulate = Color.WHITE if main_or_wv else Color(0.48, 0.52, 0.60, 1.0)
		if not has_video:
			_win_mouse_exit_hide_timer = -1.0
		elif _win_mouse_exit_hide_timer >= 0.0:
			if _win_mouse_in_window or ui_anchor == null or not ui_anchor.visible:
				_win_mouse_exit_hide_timer = -1.0
			else:
				_win_mouse_exit_hide_timer -= delta
				if _win_mouse_exit_hide_timer <= 0.0:
					_win_mouse_exit_hide_timer = -1.0
					if player_controller:
						player_controller.hide_ui()

		var any_ctrl_activity := left_pointer.consume_controller_activity() or right_pointer.consume_controller_activity()
		var video_playing := player_controller != null and player_controller._has_video_loaded and player_controller.is_playing
		if not video_playing or any_ctrl_activity:
			_win_ctrl_idle_timer = 0.0
			_win_ctrls_hidden = false
		else:
			_win_ctrl_idle_timer += delta
			if _win_ctrl_idle_timer >= WIN_CTRL_IDLE_HIDE_SEC:
				_win_ctrls_hidden = true
		left_pointer.hide_controller_visuals = _win_ctrls_hidden
		right_pointer.hide_controller_visuals = _win_ctrls_hidden

	if _palm_menu:
		# Don't pop up the quick playback menu when left hand is actively pointing at / clicking any UI window.
		var any_ui_vis := (ui_anchor != null and ui_anchor.visible) or (_wv_anchor != null and _wv_anchor.visible) or (_adj_anchor != null and _adj_anchor.visible) or (_pin_anchor != null and _pin_anchor.visible)
		_palm_menu.suppress_open = (any_ui_vis and left_pointer != null and left_pointer._hovering_ui)
		if right_pointer:
			right_pointer.external_interaction_active = _palm_menu.is_interacting()
	# In hand tracking mode:
	# - When UI is hidden: both hands pinch + release shows the main UI (or PIN pad in Kiosk mode).
	# - When UI is visible and a media (image or video) is playing: both hands pinch + release hides the UI.
	var ht_allowed := player_controller != null and player_controller.hand_tracking_enabled
	var palm_open := _palm_menu != null and _palm_menu.is_menu_visible()
	var dragging_title := left_pointer.is_dragging_ui_title() or right_pointer.is_dragging_ui_title()
	var left_pinch := left_pointer.is_hand_pinching()
	var right_pinch := right_pointer.is_hand_pinching()
	var any_pinch := ht_allowed and (not palm_open) and (not dragging_title) and (left_pinch or right_pinch)
	if any_pinch and not _any_hand_was_pinching:
		_ui_visible_at_pinch_start = (ui_anchor != null and ui_anchor.visible)
	_any_hand_was_pinching = any_pinch

	var both_pinching := ht_allowed and (not palm_open) and (not dragging_title) and left_pinch and right_pinch
	var media_playing := player_controller != null and player_controller._has_video_loaded and (player_controller.is_playing or player_controller._viewing_image)
	if both_pinching:
		if not _both_hands_pinch_latched:
			_both_hands_pinch_latched = true
			if _ui_visible_at_pinch_start:
				if media_playing and ui_anchor != null and ui_anchor.visible:
					_both_hands_pinch_action = 2
					left_pointer.suppress_until_release()
					right_pointer.suppress_until_release()
				else:
					_both_hands_pinch_action = 0
			else:
				_both_hands_pinch_action = 1
	elif _both_hands_pinch_latched and (not left_pinch) and (not right_pinch):
		var act := _both_hands_pinch_action
		_both_hands_pinch_latched = false
		_both_hands_pinch_action = 0
		if act == 2:
			if ui_anchor != null and ui_anchor.visible and media_playing:
				left_pointer.suppress_until_release()
				right_pointer.suppress_until_release()
				player_controller.hide_ui()
		elif act == 1:
			if ui_anchor != null and not ui_anchor.visible:
				left_pointer.suppress_until_release()
				right_pointer.suppress_until_release()
				player_controller.show_ui()

func _unhandled_input(event: InputEvent) -> void:
	# Handy desktop keyboard shortcuts when previewing outside the headset.
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				player_controller.toggle_play_pause()
			KEY_R:
				player_controller.recenter_view()
			KEY_H:
				player_controller.toggle_ui()
			KEY_P:
				player_controller.toggle_passthrough()
