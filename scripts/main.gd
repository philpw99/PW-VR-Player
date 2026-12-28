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

func _ready() -> void:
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
	right_pointer.primary_pressed.connect(player_controller.toggle_play_pause)
	right_pointer.secondary_pressed.connect(player_controller.recenter_view)
	right_pointer.clicked_outside_ui.connect(player_controller.toggle_ui)
	right_pointer.drag_updated.connect(player_controller.handle_surface_drag)
	right_pointer.scroll_updated.connect(vr_ui.handle_stick_scroll)
	right_pointer.seek_requested.connect(player_controller.handle_stick_horizontal)
	right_pointer.webview_resize_updated.connect(player_controller.handle_webview_resize)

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

func _process(_delta: float) -> void:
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
