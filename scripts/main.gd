extends Node3D

const HandPalmMenuScript := preload("res://scripts/hand_palm_menu.gd")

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
var _palm_menu: HandPalmMenuScript = null
var _is_windows: bool = false
var _win_xr_viewport: SubViewport = null
var _win_desktop_layer: CanvasLayer = null
var _win_desktop_tex_rect: TextureRect = null
var _win_vr_mouse_cursor: TextureRect = null
var _win_ctrl_idle_timer: float = 0.0
var _win_ctrls_hidden: bool = false
var _win_desktop_mouse_timer: float = 0.0
var _win_mouse_in_window: bool = false
var _win_mouse_exit_hide_timer: float = -1.0

const WIN_CTRL_IDLE_HIDE_SEC := 5.0
const WIN_DESKTOP_MOUSE_PRIORITY_SEC := 1.5
const WIN_MOUSE_EXIT_HIDE_UI_SEC := 5.0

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
	left_pointer.clicked_outside_ui.connect(player_controller.toggle_ui)
	left_pointer.drag_updated.connect(player_controller.handle_surface_drag)
	left_pointer.scroll_updated.connect(vr_ui.handle_stick_scroll)
	left_pointer.seek_requested.connect(player_controller.handle_stick_horizontal)
	left_pointer.webview_resize_updated.connect(player_controller.handle_webview_resize)
	left_pointer.user_button_or_pinch_pressed.connect(func():
		_win_desktop_mouse_timer = 0.0
		_win_mouse_exit_hide_timer = -1.0
		if _win_vr_mouse_cursor:
			_win_vr_mouse_cursor.visible = false
		player_controller.notify_user_button_or_pinch()
	)
	right_pointer.primary_pressed.connect(player_controller.toggle_play_pause)
	right_pointer.secondary_pressed.connect(player_controller.recenter_view)
	right_pointer.clicked_outside_ui.connect(player_controller.toggle_ui)
	right_pointer.drag_updated.connect(player_controller.handle_surface_drag)
	right_pointer.scroll_updated.connect(vr_ui.handle_stick_scroll)
	right_pointer.seek_requested.connect(player_controller.handle_stick_horizontal)
	right_pointer.webview_resize_updated.connect(player_controller.handle_webview_resize)
	right_pointer.user_button_or_pinch_pressed.connect(func():
		_win_desktop_mouse_timer = 0.0
		_win_mouse_exit_hide_timer = -1.0
		if _win_vr_mouse_cursor:
			_win_vr_mouse_cursor.visible = false
		player_controller.notify_user_button_or_pinch()
	)

	# Keep XRPointer bounds, curve state, and WebView border-resize state synced with PlayerController.
	player_controller.ui_panel_size_changed.connect(func(sz: Vector2):
		left_pointer.ui_panel_size = sz
		right_pointer.ui_panel_size = sz
	)
	player_controller.ui_panel_curve_changed.connect(func(curve_r: float):
		left_pointer.ui_curve_radius = curve_r
		right_pointer.ui_curve_radius = curve_r
	)
	player_controller.webview_state_changed.connect(func(is_open: bool):
		left_pointer.webview_resize_enabled = is_open
		right_pointer.webview_resize_enabled = is_open
	)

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
	_palm_menu.show_ui_pressed.connect(func():
		left_pointer.suppress_until_release()
		right_pointer.suppress_until_release()
		player_controller.show_ui()
	)
	_palm_menu.set_passthrough_state(player_controller.passthrough_enabled)
	player_controller.environment_changed.connect(func(pt_enabled: bool):
		if _palm_menu:
			_palm_menu.set_passthrough_state(pt_enabled)
	)
	player_controller.state_updated.connect(func(_st: String, playing: bool):
		if _palm_menu:
			_palm_menu.set_playing_state(playing)
	)
	player_controller.timeline_updated.connect(func(pos_ms: int, dur_ms: int, playing: bool):
		if _palm_menu:
			_palm_menu.update_timeline(pos_ms, dur_ms, playing)
	)
	player_controller.video_closed.connect(func():
		if _palm_menu:
			_palm_menu.update_timeline(0, 0, false)
	)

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
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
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

	# Crisp virtual mouse cursor rendered inside UISubViewport so moving the desktop mouse
	# also shows a visible pointer moving across the main UI inside the VR headset.
	var cursor_layer := CanvasLayer.new()
	cursor_layer.name = "VRMouseCursorLayer"
	cursor_layer.layer = 100
	ui_viewport.add_child(cursor_layer)

	_win_vr_mouse_cursor = TextureRect.new()
	_win_vr_mouse_cursor.name = "VRMouseCursor"
	_win_vr_mouse_cursor.texture = _make_vr_mouse_cursor_texture()
	_win_vr_mouse_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_win_vr_mouse_cursor.visible = false
	cursor_layer.add_child(_win_vr_mouse_cursor)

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
	_win_mouse_exit_hide_timer = -1.0
	_win_desktop_mouse_timer = WIN_DESKTOP_MOUSE_PRIORITY_SEC
	if left_pointer:
		left_pointer.desktop_mouse_priority = true
	if right_pointer:
		right_pointer.desktop_mouse_priority = true
	if _win_vr_mouse_cursor:
		_win_vr_mouse_cursor.position = vp_pos - Vector2(2.0, 2.0)
		_win_vr_mouse_cursor.visible = true
	if player_controller != null:
		if ui_anchor != null and not ui_anchor.visible:
			player_controller.show_ui()
		else:
			player_controller.notify_user_button_or_pinch()

func _on_desktop_mouse_exited() -> void:
	if not _is_windows:
		return
	_win_mouse_in_window = false
	if _win_vr_mouse_cursor:
		_win_vr_mouse_cursor.visible = false
	var has_video := player_controller != null and player_controller._has_video_loaded
	if has_video and ui_anchor != null and ui_anchor.visible:
		_win_mouse_exit_hide_timer = WIN_MOUSE_EXIT_HIDE_UI_SEC
	else:
		_win_mouse_exit_hide_timer = -1.0

func _desktop_pos_to_ui_vp(local_pos: Vector2) -> Dictionary:
	if _win_desktop_tex_rect == null or ui_viewport == null:
		return { "inside": false, "pos": Vector2.ZERO, "scale": Vector2.ONE }
	var rect_sz := _win_desktop_tex_rect.size
	var vp_sz := Vector2(ui_viewport.size)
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

func _on_desktop_ui_gui_input(event: InputEvent) -> void:
	if ui_viewport == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var mapped := _desktop_pos_to_ui_vp(mb.position)
		if not bool(mapped["inside"]) and mb.pressed:
			return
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
		var focus_owner := ui_viewport.gui_get_focus_owner()
		if focus_owner != null and focus_owner.is_visible_in_tree() and (focus_owner is LineEdit or focus_owner is TextEdit):
			ui_viewport.push_input(ke)
			get_viewport().set_input_as_handled()
			return
		if not ke.pressed or player_controller == null:
			return
		match ke.keycode:
			KEY_UP:
				player_controller.set_subtitle_pos_y(player_controller.subtitle_pos_deg + 1.0)
				get_viewport().set_input_as_handled()
			KEY_DOWN:
				player_controller.set_subtitle_pos_y(player_controller.subtitle_pos_deg - 1.0)
				get_viewport().set_input_as_handled()
			KEY_LEFT:
				if not ke.echo:
					if ke.ctrl_pressed:
						player_controller.play_previous_in_folder()
					else:
						player_controller.seek_relative(-10000)
				get_viewport().set_input_as_handled()
			KEY_RIGHT:
				if not ke.echo:
					if ke.ctrl_pressed:
						player_controller.play_next_in_folder()
					else:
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
					player_controller.close_video()
				get_viewport().set_input_as_handled()
			KEY_HOME:
				if not ke.echo:
					if player_controller._has_video_loaded:
						player_controller.recenter_video()
					else:
						player_controller.recenter_view()
				get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	# Windows: auto-hide both controllers if idle for >5s while a video is playing;
	# wake both immediately on any movement or button press from either controller.
	if _is_windows and left_pointer and right_pointer:
		if _win_desktop_mouse_timer > 0.0:
			_win_desktop_mouse_timer = maxf(0.0, _win_desktop_mouse_timer - delta)
		var desk_prio := _win_desktop_mouse_timer > 0.0
		left_pointer.desktop_mouse_priority = desk_prio
		right_pointer.desktop_mouse_priority = desk_prio

		var has_video := player_controller != null and player_controller._has_video_loaded
		if not has_video:
			_win_mouse_exit_hide_timer = -1.0
			if ui_anchor != null and not ui_anchor.visible and player_controller != null:
				player_controller.show_ui()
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
		# Don't pop up the quick playback menu when left hand is actively pointing at / clicking the main UI.
		_palm_menu.suppress_open = (ui_anchor != null and ui_anchor.visible and left_pointer != null and left_pointer._hovering_ui)
		if right_pointer:
			right_pointer.external_interaction_active = _palm_menu.is_interacting()
	# In hand tracking mode, require BOTH hands pinching simultaneously to re-open a hidden UI.
	var palm_open := _palm_menu != null and _palm_menu.is_menu_visible()
	var both_pinching := (not palm_open) and left_pointer.is_hand_pinching() and right_pointer.is_hand_pinching()
	if both_pinching:
		if not _both_hands_pinch_latched:
			_both_hands_pinch_latched = true
			if ui_anchor and not ui_anchor.visible:
				left_pointer.suppress_until_release()
				right_pointer.suppress_until_release()
				player_controller.toggle_ui()
	else:
		_both_hands_pinch_latched = false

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
