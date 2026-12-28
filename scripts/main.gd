extends Node3D

@onready var player_controller: PlayerController = $PlayerController
@onready var ui_anchor: Node3D = $UIAnchor
@onready var ui_viewport: SubViewport = $UIAnchor/UISubViewport
@onready var vr_ui: VRPlayerUI = $UIAnchor/UISubViewport/VRPlayerUI
@onready var left_pointer: XRPointer = $XROrigin3D/LeftController/LeftPointer
@onready var right_pointer: XRPointer = $XROrigin3D/RightController/RightPointer
@onready var ui_panel_mesh: MeshInstance3D = $UIAnchor/UIPanelMesh
@onready var dark_dome: MeshInstance3D = $DarkVoidDome

var _desktop_hint_shown: bool = false
var _both_hands_pinch_latched: bool = false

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

func _process(_delta: float) -> void:
	# In hand tracking mode, require BOTH hands pinching simultaneously to re-open a hidden UI.
	var both_pinching := left_pointer.is_hand_pinching() and right_pointer.is_hand_pinching()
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
