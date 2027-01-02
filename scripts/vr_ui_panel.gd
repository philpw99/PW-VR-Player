extends Control
class_name VRPlayerUI

## Builds the crisp, high-contrast VR Control Panel, Local File Browser, and
## Stream URL input + on-screen VR keyboard inside the SubViewport.

const I18nScript := preload("res://scripts/i18n.gd")

var controller: PlayerController
var _lang: String = "en"
var _i18n_bindings: Array[Dictionary] = []
var _is_playing_state: bool = false
var _last_proj: int = 0
var _last_sub_mode: int = 0
var _last_stereo: int = 0
var _last_swap: bool = false
var _last_state: String = "idle"
var _has_custom_status: bool = false
var _has_loaded_title: bool = false
var _lang_dropdown: OptionButton
var _web_kb_space_btn: Button
var _smb_kb_active_key: String = "smb_server_lbl"

var _title_label: Label
var _res_label: Label
var _status_label: Label
var _battery_icon_rect: TextureRect
var _battery_label: Label
var _battery_timer: float = 0.0
var _fps_label: Label
var _fps_timer: float = 0.0
var _video_w: int = 0
var _video_h: int = 0
var _video_codec: String = ""
var _audio_codec: String = ""
var _passthrough_btn: Button
var _boundary_btn: Button
var _hand_tracking_btn: Button
var _adjust_btn: Button
var _kiosk_btn: Button
var _pin_btn: Button
var _close_video_btn: Button
var _tab_bar_btns: Array[Button] = []
var _pages: Array[Control] = []
var _main_panel_bg: PanelContainer
var _title_box: Control

# WebView overlay widgets
const MAX_WEB_URL_HISTORY := 5
const WEBVIEW_HISTORY_PATH := "user://webview_history.cfg"
enum WebKbTarget { ADDRESS_BAR, WEBPAGE }
var _webview_root: Control
var _web_url_input: LineEdit
var _web_history_btn: Button
var _web_history_panel: PanelContainer
var _web_history_list: VBoxContainer
var _web_url_history: Array[String] = []
var _web_kb_toggle_btn: Button
var _web_curve_btn: Button
var _web_touch_area: Control
var _web_tex_rect: TextureRect = null
var _web_kb_panel: PanelContainer
var _web_kb_target: int = WebKbTarget.ADDRESS_BAR
var _web_kb_addr_btn: Button
var _web_kb_page_btn: Button
var _web_kb_action_btn: Button
var _web_kb_letter_btns: Array[Button] = []
var _web_touch_down: bool = false

# Player tab widgets
var _audio_track_dropdown: OptionButton
var _play_btn: Button
var _timeline: HSlider
var _time_label: Label
var _duration_ms: int = 0
var _seeking_by_user: bool = false
var _loop_btn: Button
var _swap_btn: Button
var _proj_btns: Array[Button] = []
var _sub_mode_btns: Array[Button] = []
var _alpha_pack_btn: Button
var _stereo_btns: Array[Button] = []
var _sub_enable_btn: Button
var _sub_track_btn: Button
var _sub_load_btn: Button
var _sub_size_slider: HSlider
var _sub_pos_slider: HSlider
var _sub_pos_val_label: Label
var _sub_color_btn: OptionButton
var _sub_color_key: String = "white"
var _sub_picker_panel: PanelContainer
var _sub_picker_title_label: Label
var _sub_picker_scroll: ScrollContainer
var _sub_picker_list: VBoxContainer
var _embedded_sub_tracks: Array = []
var _active_embedded_sub_idx: int = -1
var _speed_dropdown: OptionButton
var _flat_only_label: Label
var _flat_full_btn: Button
var _flat_half_btn: Button
var _size_label: Label
var _dist_label: Label
var _pos_y_label: Label
var _size_slider: HSlider
var _dist_slider: HSlider
var _dist_val_label: Label
var _pos_y_slider: HSlider
var _pos_y_val_label: Label

# Network (SMB) tab widgets
const MAX_SMB_SERVERS := 10
const SMB_SERVERS_PATH := "user://smb_servers.cfg"
var _smb_server_input: LineEdit
var _smb_user_input: LineEdit
var _smb_pass_input: LineEdit
var _smb_active_input: LineEdit
var _smb_add_btn: Button
var _smb_add_panel: PanelContainer
var _smb_add_kb_toggle_btn: Button
var _smb_prev_list: VBoxContainer
var _smb_prev_scroll: ScrollContainer
var _smb_file_list: VBoxContainer
var _smb_file_scroll: ScrollContainer
var _smb_path_label: Label
var _smb_up_btn: Button
var _smb_kb_panel: PanelContainer
var _smb_kb_title_label: Label
var _smb_kb_letter_btns: Array[Button] = []
var _smb_servers: Array = [] # Array of Dictionary { server, user, pass }
var _smb_cur_server: String = ""
var _smb_cur_user: String = ""
var _smb_cur_pass: String = ""
var _smb_cur_host: String = ""
var _smb_cur_share: String = ""
var _smb_cur_path: String = ""
var _smb_last_server: String = ""
var _smb_last_user: String = ""
var _smb_last_pass: String = ""
var _smb_last_share: String = ""
var _smb_last_path: String = ""
var _smb_scroll_positions: Dictionary = {} # "host|share|path" -> int scroll_vertical
var _smb_loaded_this_session: bool = false
var _smb_restore_scroll_on_load: bool = false
var _smb_restoring_scroll: bool = false
var _smb_target_scroll: int = 0
var _smb_scroll_restore_frames: int = 0
var _smb_scroll_save_timer: float = -1.0

# Library tab widgets
const WIN_LOCAL_BROWSER_PATH := "user://win_local_browser.cfg"
var _lib_scroll: ScrollContainer
var _file_list: VBoxContainer
var _lib_empty_label: Label
var _stick_scroll_accum: float = 0.0
var _is_windows_local_browser: bool = false
var _win_drive_scroll: ScrollContainer
var _win_drive_list: VBoxContainer
var _win_local_up_btn: Button
var _win_local_path_label: Label
var _win_local_drives: Array = []
var _android_storage_col: VBoxContainer
var _android_storage_list: VBoxContainer
var _android_usb_btn: Button
var _android_storage_volumes: Array = []
var _local_dir_read_only: bool = false
var _win_local_cur_dir: String = ""
var _win_local_parent_dir: String = ""
var _win_local_last_dir: String = ""
var _win_local_scroll_positions: Dictionary = {} # lowercased dir path -> int scroll_vertical
var _win_local_loaded_this_session: bool = false
var _win_local_restore_scroll_on_load: bool = false
var _win_local_restoring_scroll: bool = false
var _win_local_target_scroll: int = 0
var _win_local_scroll_restore_frames: int = 0
var _win_local_scroll_save_timer: float = -1.0

# Stream tab widgets
const MAX_URL_HISTORY := 5
const STREAM_HISTORY_PATH := "user://stream_history.cfg"
var _url_input: LineEdit
var _history_btn: Button
var _history_panel: PanelContainer
var _history_list: VBoxContainer
var _url_history: Array[String] = []
var _url_kb_panel: PanelContainer
var _url_kb_title_label: Label
var _shift_on: bool = false
var _kb_letter_btns: Array[Button] = []

# Network tab sub-panels (SMB, DLNA & Jellyfin)
var _net_sub_btns: Array[Button] = []
var _net_sub_pages: Array[Control] = []
var _net_active_sub: int = 0

# DLNA panel widgets
var _dlna_scan_btn: Button
var _dlna_server_scroll: ScrollContainer
var _dlna_server_list: VBoxContainer
var _dlna_up_btn: Button
var _dlna_path_label: Label
var _dlna_file_scroll: ScrollContainer
var _dlna_file_list: VBoxContainer
var _dlna_servers: Array = []
var _dlna_scanning: bool = false
var _dlna_scanned_once: bool = false
var _dlna_cur_server: Dictionary = {}
var _dlna_nav_stack: Array[Dictionary] = []
var _dlna_restore_scroll_on_load: bool = false
var _dlna_target_scroll: int = 0
var _dlna_scroll_restore_frames: int = 0
var _show_images: bool = true
var _show_image_btns: Array[Button] = []
var _smb_last_items: Array = []
var _smb_has_items: bool = false
var _dlna_last_items: Array = []
var _dlna_has_items: bool = false
var _win_local_last_items: Array = []
var _win_local_has_items: bool = false

# Jellyfin Cast tab widgets
var _jf_server_input: LineEdit
var _jf_user_input: LineEdit
var _jf_pass_input: LineEdit
var _jf_active_input: LineEdit
var _jf_connect_btn: Button
var _jf_auto_btn: Button
var _jf_status_dot: ColorRect
var _jf_status_label: Label
var _jf_activity_scroll: ScrollContainer
var _jf_activity_list: VBoxContainer
var _jf_activity_empty: Label
var _jf_kb_panel: PanelContainer
var _jf_kb_title_label: Label
var _jf_kb_active_key: String = "jf_server_lbl"
var _jf_kb_letter_btns: Array[Button] = []
var _jf_connected: bool = false
var _jf_has_custom_status: bool = false

# Emby Cast tab widgets
var _emby_server_input: LineEdit
var _emby_user_input: LineEdit
var _emby_pass_input: LineEdit
var _emby_active_input: LineEdit
var _emby_connect_btn: Button
var _emby_auto_btn: Button
var _emby_status_dot: ColorRect
var _emby_status_label: Label
var _emby_activity_scroll: ScrollContainer
var _emby_activity_list: VBoxContainer
var _emby_activity_empty: Label
var _emby_kb_panel: PanelContainer
var _emby_kb_title_label: Label
var _emby_kb_active_key: String = "jf_server_lbl"
var _emby_kb_letter_btns: Array[Button] = []
var _emby_connected: bool = false
var _emby_has_custom_status: bool = false

# Help tab widgets
var _help_btn_map_btn: Button
var _help_key_map_btn: Button
var _help_card_panel: PanelContainer
var _help_card_title: Label
var _help_scroll: ScrollContainer
var _help_btn_map_box: VBoxContainer
var _help_key_map_box: VBoxContainer
var _help_active_view: int = 0 # 0 = none, 1 = button map, 2 = key map
var _privacy_panel: PanelContainer
var _privacy_scroll: ScrollContainer
var _privacy_title_label: Label
var _privacy_body_label: Label
var _privacy_popup_mode: String = "" # "privacy" or "changelog"
var _sub_badge_icon: ImageTexture = null
var _browser_theme: Theme

# File List Toolbar — Search, Sort, Modify & Clipboard
const FILE_SORT_MODES := ["name_asc", "name_desc", "date_desc", "date_asc", "size_desc", "size_asc"]
var _file_sort_mode: String = "name_asc"
var _sort_menu_btns: Array[MenuButton] = []
var _dlna_search_btn: Button
var _smb_search_btn: Button
var _smb_modify_btn: Button
var _local_search_btn: Button
var _local_modify_btn: Button

var _local_modify_mode: bool = false
var _local_selected: Dictionary = {}
var _local_modify_bar: PanelContainer
var _local_sel_all_btn: Button
var _local_sel_lbl: Label
var _local_copy_btn: Button
var _local_move_btn: Button
var _local_del_btn: Button
var _local_clip_bar: PanelContainer
var _local_clip_lbl: Label
var _local_paste_btn: Button

var _smb_modify_mode: bool = false
var _smb_selected: Dictionary = {}
var _smb_modify_bar: PanelContainer
var _smb_sel_all_btn: Button
var _smb_sel_lbl: Label
var _smb_copy_btn: Button
var _smb_move_btn: Button
var _smb_del_btn: Button
var _smb_clip_bar: PanelContainer
var _smb_clip_lbl: Label
var _smb_paste_btn: Button

var _fm_clip_source: String = ""
var _fm_clip_op: String = ""
var _fm_clip_items: Array = []
var _fm_clip_smb_server: String = ""
var _fm_clip_smb_user: String = ""
var _fm_clip_smb_pass: String = ""
var _fm_op_busy: bool = false

var _search_highlight_source: String = ""
var _search_highlight_key: String = ""
var _search_scroll_target: Control = null
var _search_scroll_container: ScrollContainer = null
var _search_scroll_frames: int = 0

var _search_panel: PanelContainer
var _search_title_lbl: Label
var _search_scope_lbl: Label
var _search_input: LineEdit
var _search_go_btn: Button
var _search_status_lbl: Label
var _search_results_scroll: ScrollContainer
var _search_results_list: VBoxContainer
var _search_kb_panel: PanelContainer
var _search_kb_toggle_btn: Button
var _search_kb_letter_btns: Array[Button] = []
var _search_source: String = ""
var _search_busy: bool = false

var _confirm_del_panel: PanelContainer
var _confirm_del_title: Label
var _confirm_del_msg: Label
var _confirm_del_preview: Label
var _confirm_del_ok_btn: Button
var _confirm_del_source: String = ""
var _confirm_del_items: Array = []

var _boundary_warn_panel: PanelContainer

func _ready() -> void:
	_is_windows_local_browser = (OS.get_name() == "Windows")
	_load_url_history()
	_load_web_url_history()
	_load_smb_servers()
	_load_win_local_state()
	_build_theme()
	_browser_theme = _build_browser_theme()
	_build_ui()

func _process(delta: float) -> void:
	_fps_timer += delta
	if _fps_timer >= 0.5:
		_fps_timer = 0.0
		if _fps_label:
			_fps_label.text = "%d FPS" % int(round(Engine.get_frames_per_second()))

	_battery_timer += delta
	if _battery_timer >= 2.0:
		_battery_timer = 0.0
		_refresh_battery_label()

	if _smb_scroll_restore_frames > 0 and _smb_file_scroll:
		_smb_scroll_restore_frames -= 1
		_smb_file_scroll.scroll_vertical = _smb_target_scroll
		if _smb_scroll_restore_frames == 0:
			_smb_restoring_scroll = false

	if _smb_scroll_save_timer >= 0.0:
		_smb_scroll_save_timer -= delta
		if _smb_scroll_save_timer <= 0.0:
			_smb_scroll_save_timer = -1.0
			_save_smb_servers()

	if _win_local_scroll_restore_frames > 0 and _lib_scroll:
		_win_local_scroll_restore_frames -= 1
		_lib_scroll.scroll_vertical = _win_local_target_scroll
		if _win_local_scroll_restore_frames == 0:
			_win_local_restoring_scroll = false

	if _win_local_scroll_save_timer >= 0.0:
		_win_local_scroll_save_timer -= delta
		if _win_local_scroll_save_timer <= 0.0:
			_win_local_scroll_save_timer = -1.0
			_save_win_local_state()

	if _dlna_scroll_restore_frames > 0 and _dlna_file_scroll:
		_dlna_scroll_restore_frames -= 1
		_dlna_file_scroll.scroll_vertical = _dlna_target_scroll

	if _search_scroll_frames > 0 and is_instance_valid(_search_scroll_container) and is_instance_valid(_search_scroll_target):
		_search_scroll_frames -= 1
		var target_y := int(_search_scroll_target.position.y) - 90
		var vbar := _search_scroll_container.get_v_scroll_bar()
		var max_v := maxi(0, int(ceil(vbar.max_value - vbar.page))) if vbar else 100000
		_search_scroll_container.scroll_vertical = clampi(target_y, 0, max_v)
		if _search_scroll_frames == 0:
			_search_scroll_target = null
			_search_scroll_container = null

func attach_controller(pc: PlayerController) -> void:
	controller = pc
	pc.video_info_updated.connect(_on_video_info_updated)
	pc.codec_info_updated.connect(_on_codec_info_updated)
	pc.video_closed.connect(_on_video_closed)
	pc.state_updated.connect(_on_state_updated)
	pc.status_message.connect(_on_status_message)
	pc.media_list_received.connect(_on_media_list_received)
	pc.local_dir_list_received.connect(_on_win_local_dir_received)
	pc.usb_volumes_changed.connect(_on_android_usb_volumes_changed)
	pc.smb_list_received.connect(_on_smb_list_received)
	pc.smb_sub_list_received.connect(_on_smb_sub_list_received)
	pc.subtitle_status_changed.connect(_on_subtitle_status_changed)
	pc.subtitle_color_changed.connect(_on_subtitle_color_changed)
	pc.embedded_sub_tracks_updated.connect(_on_embedded_sub_tracks_updated)
	pc.audio_tracks_updated.connect(_on_audio_tracks_updated)
	pc.webview_video_link_clicked.connect(_on_webview_video_link_clicked)
	pc.jellyfin_state_changed.connect(_on_jellyfin_state_changed)
	pc.jellyfin_activity.connect(_on_jellyfin_activity)
	pc.jellyfin_cast_started.connect(_on_jellyfin_cast_started)
	pc.emby_state_changed.connect(_on_emby_state_changed)
	pc.emby_activity.connect(_on_emby_activity)
	pc.emby_cast_started.connect(_on_emby_cast_started)
	pc.dlna_servers_updated.connect(_on_dlna_servers_updated)
	pc.dlna_browse_received.connect(_on_dlna_browse_received)
	pc.file_search_results_received.connect(_on_file_search_results_received)
	pc.file_op_completed.connect(_on_file_op_completed)
	pc.environment_changed.connect(_on_environment_changed)
	pc.boundary_changed.connect(_on_boundary_changed)
	pc.hand_tracking_changed.connect(_on_hand_tracking_changed)
	pc.adjustment_state_changed.connect(_on_adjustment_state_changed)
	pc.last_played_changed.connect(func(_key: String): _refresh_all_last_played_highlights())
	pc.settings_changed.connect(_on_settings_changed)
	pc.player_controls_synced.connect(_sync_player_controls)
	pc.language_changed.connect(set_language)
	_on_settings_changed(pc.projection_mode, pc.get_active_sub_mode(), pc.stereo_mode, pc.swap_eyes)
	_on_environment_changed(pc.passthrough_enabled)
	_on_boundary_changed(true if not pc.passthrough_enabled else pc.boundary_visible, pc.passthrough_enabled)
	_on_hand_tracking_changed(pc.hand_tracking_enabled)
	_on_adjustment_state_changed(pc.is_adjustment_open())
	_show_images = pc.show_images
	for sib in _show_image_btns:
		if is_instance_valid(sib):
			sib.set_pressed_no_signal(_show_images)
	_file_sort_mode = pc.file_sort_mode
	_refresh_sort_menu_buttons()
	set_language(pc.language)
	_sync_player_controls()
	_on_subtitle_color_changed(pc.subtitle_color_key)
	if _web_url_input and not pc.get_webview_last_url().is_empty():
		_web_url_input.text = pc.get_webview_last_url()
	_on_webview_curved_changed(pc.is_webview_curved())
	var jf_cfg := pc.get_jellyfin_config()
	if _jf_server_input:
		_jf_server_input.text = str(jf_cfg.get("server_url", ""))
	if _jf_user_input:
		_jf_user_input.text = str(jf_cfg.get("username", ""))
	if _jf_pass_input:
		_jf_pass_input.text = str(jf_cfg.get("password", ""))
	if _jf_auto_btn:
		_jf_auto_btn.set_pressed_no_signal(bool(jf_cfg.get("auto_connect", true)))
	if bool(jf_cfg.get("connected", false)):
		_on_jellyfin_state_changed(true, "Connected (WebSocket) • Ready for Jellyfin Cast")
	var emby_cfg := pc.get_emby_config()
	if _emby_server_input:
		_emby_server_input.text = str(emby_cfg.get("server_url", ""))
	if _emby_user_input:
		_emby_user_input.text = str(emby_cfg.get("username", ""))
	if _emby_pass_input:
		_emby_pass_input.text = str(emby_cfg.get("password", ""))
	if _emby_auto_btn:
		_emby_auto_btn.set_pressed_no_signal(bool(emby_cfg.get("auto_connect", true)))
	if bool(emby_cfg.get("connected", false)):
		_on_emby_state_changed(true, "Connected (WebSocket) • Ready for Emby Cast")
	_refresh_battery_label()
	_refresh_close_video_btn()

func _sync_player_controls() -> void:
	if controller == null:
		return
	if _loop_btn:
		_loop_btn.set_pressed_no_signal(controller.looping_enabled)
		_loop_btn.text = _tr("loop_on") if controller.looping_enabled else _tr("loop_off")
	if _speed_dropdown:
		var speeds := [0.5, 1.0, 1.25, 1.5, 2.0]
		for idx in range(speeds.size()):
			if absf(speeds[idx] - controller.playback_speed) < 0.02:
				if _speed_dropdown.selected != idx:
					_speed_dropdown.select(idx)
				break
	if _size_slider:
		_size_slider.set_value_no_signal(controller.screen_scale)
	if _dist_slider:
		var dist_val := controller.alpha_pack_distance if controller.is_alpha_pack_active() else controller.screen_distance
		_dist_slider.set_value_no_signal(dist_val)
		_update_dist_val_label(dist_val)
	if _pos_y_slider:
		_pos_y_slider.set_value_no_signal(controller.screen_pos_y_deg)
	_update_screen_pos_y_label(controller.screen_pos_y_deg)
	if _sub_size_slider:
		_sub_size_slider.set_value_no_signal(controller.subtitle_size)
	if _sub_pos_slider:
		_sub_pos_slider.set_value_no_signal(controller.subtitle_pos_deg)
	_update_sub_pos_label(controller.subtitle_pos_deg)
	if _alpha_pack_btn:
		_alpha_pack_btn.set_pressed_no_signal(controller.alpha_pack_enabled)

func _build_theme() -> void:
	var th := Theme.new()
	th.default_font = I18nScript.build_multilingual_font()
	th.default_font_size = 20

	var btn_norm := StyleBoxFlat.new()
	btn_norm.bg_color = Color(0.16, 0.20, 0.28, 0.95)
	btn_norm.corner_radius_top_left = 10
	btn_norm.corner_radius_top_right = 10
	btn_norm.corner_radius_bottom_left = 10
	btn_norm.corner_radius_bottom_right = 10
	btn_norm.content_margin_left = 14
	btn_norm.content_margin_right = 14
	btn_norm.content_margin_top = 8
	btn_norm.content_margin_bottom = 8
	btn_norm.border_width_bottom = 1
	btn_norm.border_width_top = 1
	btn_norm.border_width_left = 1
	btn_norm.border_width_right = 1
	btn_norm.border_color = Color(0.28, 0.35, 0.46, 0.7)

	var btn_hover := btn_norm.duplicate() as StyleBoxFlat
	btn_hover.bg_color = Color(0.24, 0.32, 0.45, 1.0)
	btn_hover.border_color = Color(0.35, 0.78, 1.0, 0.95)

	var btn_press := btn_norm.duplicate() as StyleBoxFlat
	btn_press.bg_color = Color(0.18, 0.50, 0.80, 1.0)
	btn_press.border_color = Color(0.55, 0.90, 1.0, 1.0)

	var btn_disabled := btn_norm.duplicate() as StyleBoxFlat
	btn_disabled.bg_color = Color(0.11, 0.13, 0.18, 0.65)
	btn_disabled.border_color = Color(0.22, 0.26, 0.34, 0.45)

	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("focus", "Button", btn_hover)
	th.set_stylebox("disabled", "Button", btn_disabled)

	# Share the three segment shapes without changing standalone buttons.
	for shape: String in ["PlayerLeft", "PlayerMiddle", "PlayerRight"]:
		th.set_type_variation(shape, "Button")
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			var source := "pressed" if state == "hover_pressed" else state
			var box := th.get_stylebox(source, "Button").duplicate() as StyleBoxFlat
			if shape != "PlayerLeft":
				box.corner_radius_top_left = 0
				box.corner_radius_bottom_left = 0
			if shape != "PlayerRight":
				box.corner_radius_top_right = 0
				box.corner_radius_bottom_right = 0
			if state == "focus":
				box.draw_center = false
			else:
				box.set_border_width_all(0)
			th.set_stylebox(state, shape, box)

	th.set_color("font_color", "Button", Color(0.95, 0.97, 1.0))
	th.set_color("font_hover_color", "Button", Color(1.0, 1.0, 1.0))
	th.set_color("font_pressed_color", "Button", Color(1.0, 1.0, 1.0))
	th.set_color("font_disabled_color", "Button", Color(0.46, 0.51, 0.60, 0.78))
	th.set_color("icon_disabled_color", "Button", Color(0.45, 0.49, 0.56, 0.48))

	th.set_stylebox("normal", "OptionButton", btn_norm)
	th.set_stylebox("hover", "OptionButton", btn_hover)
	th.set_stylebox("pressed", "OptionButton", btn_press)
	th.set_stylebox("focus", "OptionButton", btn_hover)
	th.set_color("font_color", "OptionButton", Color(0.95, 0.97, 1.0))
	th.set_color("font_hover_color", "OptionButton", Color(1.0, 1.0, 1.0))
	th.set_stylebox("normal", "MenuButton", btn_norm)
	th.set_stylebox("hover", "MenuButton", btn_hover)
	th.set_stylebox("pressed", "MenuButton", btn_press)
	th.set_stylebox("focus", "MenuButton", btn_hover)
	th.set_stylebox("disabled", "MenuButton", btn_disabled)
	th.set_color("font_color", "MenuButton", Color(0.95, 0.97, 1.0))
	th.set_color("font_hover_color", "MenuButton", Color(1.0, 1.0, 1.0))
	th.set_color("font_pressed_color", "MenuButton", Color(1.0, 1.0, 1.0))
	th.set_color("font_disabled_color", "MenuButton", Color(0.46, 0.51, 0.60, 0.78))
	th.set_stylebox("panel", "PopupMenu", btn_norm)
	th.set_stylebox("hover", "PopupMenu", btn_hover)
	th.set_color("font_color", "PopupMenu", Color(0.95, 0.97, 1.0))

	var le_bg := StyleBoxFlat.new()
	le_bg.bg_color = Color(0.08, 0.11, 0.16, 1.0)
	le_bg.corner_radius_top_left = 8
	le_bg.corner_radius_top_right = 8
	le_bg.corner_radius_bottom_left = 8
	le_bg.corner_radius_bottom_right = 8
	le_bg.border_width_bottom = 2
	le_bg.border_width_top = 2
	le_bg.border_width_left = 2
	le_bg.border_width_right = 2
	le_bg.border_color = Color(0.30, 0.45, 0.65, 0.9)
	le_bg.content_margin_left = 12
	le_bg.content_margin_right = 12
	le_bg.content_margin_top = 8
	le_bg.content_margin_bottom = 8
	th.set_stylebox("normal", "LineEdit", le_bg)
	th.set_stylebox("focus", "LineEdit", le_bg)

	# Wide, VR-friendly vertical scrollbar for easy grabbing/dragging and visual feedback
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(0.10, 0.14, 0.21, 0.85)
	sb_track.corner_radius_top_left = 8
	sb_track.corner_radius_top_right = 8
	sb_track.corner_radius_bottom_left = 8
	sb_track.corner_radius_bottom_right = 8
	sb_track.content_margin_left = 10
	sb_track.content_margin_right = 10

	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.32, 0.50, 0.72, 0.95)
	sb_grab.corner_radius_top_left = 8
	sb_grab.corner_radius_top_right = 8
	sb_grab.corner_radius_bottom_left = 8
	sb_grab.corner_radius_bottom_right = 8

	var sb_grab_hl := sb_grab.duplicate() as StyleBoxFlat
	sb_grab_hl.bg_color = Color(0.45, 0.75, 0.98, 1.0)

	var sb_grab_pr := sb_grab.duplicate() as StyleBoxFlat
	sb_grab_pr.bg_color = Color(0.55, 0.88, 1.0, 1.0)

	th.set_stylebox("scroll", "VScrollBar", sb_track)
	th.set_stylebox("scroll_focus", "VScrollBar", sb_track)
	th.set_stylebox("grabber", "VScrollBar", sb_grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", sb_grab_hl)
	th.set_stylebox("grabber_pressed", "VScrollBar", sb_grab_pr)

	theme = th

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := PanelContainer.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_panel_bg = bg
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.06, 0.08, 0.12, 0.94)
	bg_style.corner_radius_top_left = 24
	bg_style.corner_radius_top_right = 24
	bg_style.corner_radius_bottom_left = 24
	bg_style.corner_radius_bottom_right = 24
	bg_style.border_width_top = 2
	bg_style.border_width_bottom = 2
	bg_style.border_width_left = 2
	bg_style.border_width_right = 2
	bg_style.border_color = Color(0.28, 0.65, 0.95, 0.45)
	bg_style.content_margin_left = 24
	bg_style.content_margin_right = 24
	bg_style.content_margin_top = 20
	bg_style.content_margin_bottom = 18
	bg.add_theme_stylebox_override("panel", bg_style)
	add_child(bg)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 14)
	bg.add_child(root_vbox)

	# --- HEADER BAR ---
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_box)
	_title_box = title_box

	var app_row := HBoxContainer.new()
	app_row.add_theme_constant_override("separation", 10)
	title_box.add_child(app_row)

	var brand := Label.new()
	brand.text = "PW VR PLAYER"
	brand.add_theme_font_size_override("font_size", 22)
	brand.add_theme_color_override("font_color", Color(0.35, 0.80, 1.0))
	app_row.add_child(brand)

	var app_ver := str(ProjectSettings.get_setting("application/config/version", "1.5.0")).strip_edges()
	var ver_lbl := Label.new()
	ver_lbl.text = "v" + app_ver if not app_ver.begins_with("v") else app_ver
	ver_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	ver_lbl.add_theme_font_size_override("font_size", 15)
	ver_lbl.add_theme_color_override("font_color", Color(0.62, 0.75, 0.90))
	app_row.add_child(ver_lbl)

	_title_label = Label.new()
	_title_label.text = _tr("no_video")
	_title_label.add_theme_font_size_override("font_size", 24)
	_title_label.clip_text = true
	title_box.add_child(_title_label)

	var hide_ui_btn := Button.new()
	_bind_tr(hide_ui_btn, "hide_ui")
	hide_ui_btn.icon = _make_hide_ui_icon()
	hide_ui_btn.add_theme_constant_override("h_separation", 8)
	hide_ui_btn.pressed.connect(func(): if controller: controller.hide_ui())
	header.add_child(hide_ui_btn)

	_close_video_btn = Button.new()
	_bind_tr(_close_video_btn, "close_video")
	_close_video_btn.icon = _make_close_media_icon()
	_close_video_btn.add_theme_constant_override("h_separation", 8)
	_close_video_btn.pressed.connect(func(): if controller: controller.close_video())
	header.add_child(_close_video_btn)
	_refresh_close_video_btn()

	var recenter_btn := Button.new()
	_bind_tr(recenter_btn, "recenter")
	recenter_btn.icon = _make_recenter_icon()
	recenter_btn.add_theme_constant_override("h_separation", 8)
	recenter_btn.pressed.connect(func():
		if controller:
			if controller._has_video_loaded:
				controller.recenter_video()
			else:
				controller.center_ui()
	)
	header.add_child(recenter_btn)

	var quit_btn := Button.new()
	_bind_tr(quit_btn, "quit")
	var quit_style := StyleBoxFlat.new()
	quit_style.bg_color = Color(0.55, 0.16, 0.18, 0.95)
	quit_style.corner_radius_top_left = 10
	quit_style.corner_radius_top_right = 10
	quit_style.corner_radius_bottom_left = 10
	quit_style.corner_radius_bottom_right = 10
	quit_style.content_margin_left = 16
	quit_style.content_margin_right = 16
	quit_style.content_margin_top = 8
	quit_style.content_margin_bottom = 8
	quit_style.border_width_bottom = 1
	quit_style.border_width_top = 1
	quit_style.border_width_left = 1
	quit_style.border_width_right = 1
	quit_style.border_color = Color(0.95, 0.40, 0.42, 0.85)
	var quit_hover := quit_style.duplicate() as StyleBoxFlat
	quit_hover.bg_color = Color(0.72, 0.22, 0.24, 1.0)
	quit_btn.add_theme_stylebox_override("normal", quit_style)
	quit_btn.add_theme_stylebox_override("hover", quit_hover)
	quit_btn.add_theme_stylebox_override("pressed", quit_hover)
	quit_btn.pressed.connect(func():
		if controller:
			controller.quit_app()
		else:
			get_tree().quit()
	)
	header.add_child(quit_btn)

	# --- TABBED PANEL SECTION (4 connected tab panels + standalone WebView button) ---
	var tab_section := VBoxContainer.new()
	tab_section.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab_section.add_theme_constant_override("separation", 0)
	root_vbox.add_child(tab_section)

	var tab_header_row := HBoxContainer.new()
	tab_header_row.add_theme_constant_override("separation", 18)
	tab_section.add_child(tab_header_row)

	var tab_strip := HBoxContainer.new()
	tab_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_strip.add_theme_constant_override("separation", 4)
	tab_header_row.add_child(tab_strip)

	var tab_panel_bg := Color(0.095, 0.13, 0.19, 0.98)
	var tab_panel_border := Color(0.30, 0.66, 0.95, 0.62)

	var tab_inactive := StyleBoxFlat.new()
	tab_inactive.bg_color = Color(0.062, 0.085, 0.13, 0.92)
	tab_inactive.corner_radius_top_left = 12
	tab_inactive.corner_radius_top_right = 12
	tab_inactive.corner_radius_bottom_left = 0
	tab_inactive.corner_radius_bottom_right = 0
	tab_inactive.border_width_top = 1
	tab_inactive.border_width_left = 1
	tab_inactive.border_width_right = 1
	tab_inactive.border_width_bottom = 0
	tab_inactive.border_color = Color(0.24, 0.36, 0.52, 0.45)
	tab_inactive.content_margin_left = 16
	tab_inactive.content_margin_right = 16
	tab_inactive.content_margin_top = 10
	tab_inactive.content_margin_bottom = 10

	var tab_hover := tab_inactive.duplicate() as StyleBoxFlat
	tab_hover.bg_color = Color(0.082, 0.112, 0.168, 0.96)
	tab_hover.border_color = Color(0.30, 0.55, 0.80, 0.65)

	var tab_active := StyleBoxFlat.new()
	tab_active.bg_color = tab_panel_bg
	tab_active.corner_radius_top_left = 12
	tab_active.corner_radius_top_right = 12
	tab_active.corner_radius_bottom_left = 0
	tab_active.corner_radius_bottom_right = 0
	tab_active.border_width_top = 3
	tab_active.border_width_left = 2
	tab_active.border_width_right = 2
	tab_active.border_width_bottom = 0
	tab_active.border_color = tab_panel_border
	tab_active.content_margin_left = 16
	tab_active.content_margin_right = 16
	tab_active.content_margin_top = 11
	tab_active.content_margin_bottom = 11
	tab_active.expand_margin_bottom = 2.0

	var tab_keys := ["tab_player", "tab_network", "tab_local", "tab_stream", "tab_help"]
	for i in range(tab_keys.size()):
		var b := Button.new()
		_bind_tr(b, tab_keys[i])
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		b.custom_minimum_size = Vector2(0, 48)
		b.add_theme_stylebox_override("normal", tab_inactive)
		b.add_theme_stylebox_override("hover", tab_hover)
		b.add_theme_stylebox_override("pressed", tab_active)
		b.add_theme_stylebox_override("hover_pressed", tab_active)
		b.add_theme_color_override("font_color", Color(0.68, 0.77, 0.88))
		b.add_theme_color_override("font_hover_color", Color(0.88, 0.94, 1.0))
		b.add_theme_color_override("font_pressed_color", Color(0.97, 0.99, 1.0))
		b.add_theme_color_override("font_hover_pressed_color", Color(0.97, 0.99, 1.0))
		b.pressed.connect(_select_tab.bind(i))
		tab_strip.add_child(b)
		_tab_bar_btns.append(b)

	# Keep WebView as a distinct standalone rounded action button beside the tab panels
	var webview_btn_wrap := MarginContainer.new()
	webview_btn_wrap.add_theme_constant_override("margin_bottom", 6)
	webview_btn_wrap.size_flags_vertical = Control.SIZE_SHRINK_END
	webview_btn_wrap.visible = true
	tab_header_row.add_child(webview_btn_wrap)

	var webview_tab_btn := Button.new()
	_bind_tr(webview_tab_btn, "tab_webview")
	webview_tab_btn.focus_mode = Control.FOCUS_NONE
	webview_tab_btn.custom_minimum_size = Vector2(180, 44)
	var wv_btn_normal := StyleBoxFlat.new()
	wv_btn_normal.bg_color = Color(0.14, 0.24, 0.36, 0.96)
	wv_btn_normal.corner_radius_top_left = 10
	wv_btn_normal.corner_radius_top_right = 10
	wv_btn_normal.corner_radius_bottom_left = 10
	wv_btn_normal.corner_radius_bottom_right = 10
	wv_btn_normal.border_width_top = 1
	wv_btn_normal.border_width_bottom = 1
	wv_btn_normal.border_width_left = 1
	wv_btn_normal.border_width_right = 1
	wv_btn_normal.border_color = Color(0.36, 0.76, 1.0, 0.75)
	wv_btn_normal.content_margin_left = 16
	wv_btn_normal.content_margin_right = 16
	wv_btn_normal.content_margin_top = 8
	wv_btn_normal.content_margin_bottom = 8
	var wv_btn_hover := wv_btn_normal.duplicate() as StyleBoxFlat
	wv_btn_hover.bg_color = Color(0.18, 0.34, 0.50, 1.0)
	wv_btn_hover.border_color = Color(0.50, 0.86, 1.0, 0.95)
	webview_tab_btn.add_theme_stylebox_override("normal", wv_btn_normal)
	webview_tab_btn.add_theme_stylebox_override("hover", wv_btn_hover)
	webview_tab_btn.add_theme_stylebox_override("pressed", wv_btn_hover)
	webview_tab_btn.pressed.connect(func():
		if controller:
			if controller.is_webview_open():
				_close_webview()
			else:
				_open_webview()
	)
	webview_btn_wrap.add_child(webview_tab_btn)

	# --- PAGES CONTAINER (connected panel body below the 4 tabs) ---
	var page_panel := PanelContainer.new()
	page_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pp_style := StyleBoxFlat.new()
	pp_style.bg_color = tab_panel_bg
	pp_style.corner_radius_top_left = 0
	pp_style.corner_radius_top_right = 12
	pp_style.corner_radius_bottom_left = 14
	pp_style.corner_radius_bottom_right = 14
	pp_style.border_width_top = 2
	pp_style.border_width_bottom = 2
	pp_style.border_width_left = 2
	pp_style.border_width_right = 2
	pp_style.border_color = tab_panel_border
	pp_style.content_margin_left = 16
	pp_style.content_margin_right = 16
	pp_style.content_margin_top = 12
	pp_style.content_margin_bottom = 10
	page_panel.add_theme_stylebox_override("panel", pp_style)
	tab_section.add_child(page_panel)

	var page_stack := Control.new()
	page_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_panel.add_child(page_stack)

	_pages.append(_build_player_page(page_stack))
	_pages.append(_build_network_page(page_stack))
	_pages.append(_build_library_page(page_stack))
	_pages.append(_build_stream_page(page_stack))
	_pages.append(_build_help_page(page_stack))

	# --- FOOTER STATUS & FPS ---
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 16)
	root_vbox.add_child(footer)

	_status_label = Label.new()
	_status_label.text = _tr("footer_tip")
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 16)
	_status_label.add_theme_color_override("font_color", Color(0.62, 0.72, 0.85))
	_status_label.clip_text = true
	footer.add_child(_status_label)

	_res_label = Label.new()
	_res_label.text = _tr("ready")
	_res_label.add_theme_font_size_override("font_size", 16)
	_res_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.96))
	footer.add_child(_res_label)

	var res_sep := Label.new()
	res_sep.text = "•"
	res_sep.add_theme_font_size_override("font_size", 16)
	res_sep.add_theme_color_override("font_color", Color(0.45, 0.55, 0.68))
	footer.add_child(res_sep)

	var bat_box := HBoxContainer.new()
	bat_box.add_theme_constant_override("separation", 6)
	footer.add_child(bat_box)

	_battery_icon_rect = TextureRect.new()
	_battery_icon_rect.name = "BatteryIcon"
	_battery_icon_rect.custom_minimum_size = Vector2(28, 16)
	_battery_icon_rect.expand_mode = TextureRect.EXPAND_KEEP_SIZE
	_battery_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_battery_icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bat_box.add_child(_battery_icon_rect)

	_battery_label = Label.new()
	_battery_label.text = _tr("bat_na")
	_battery_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_battery_label.add_theme_font_size_override("font_size", 16)
	_battery_label.add_theme_color_override("font_color", Color(0.55, 0.90, 0.72))
	bat_box.add_child(_battery_label)

	var footer_sep := Label.new()
	footer_sep.text = "•"
	footer_sep.add_theme_font_size_override("font_size", 16)
	footer_sep.add_theme_color_override("font_color", Color(0.45, 0.55, 0.68))
	footer.add_child(footer_sep)

	_fps_label = Label.new()
	_fps_label.text = "%d FPS" % int(round(Engine.get_frames_per_second()))
	_fps_label.custom_minimum_size = Vector2(78, 0)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.add_theme_font_size_override("font_size", 16)
	_fps_label.add_theme_color_override("font_color", Color(0.45, 0.88, 0.65))
	footer.add_child(_fps_label)

	_refresh_battery_label()
	_refresh_close_video_btn()
	# WebView is now hosted in its own independent WebViewAnchor / WebViewPanelUI window.
	_build_file_manager_overlays()
	_build_smb_add_dialog()
	_select_tab(0)

func _refresh_battery_label() -> void:
	if _battery_label == null:
		return
	var pct: int = controller.get_battery_percent() if controller else -1
	var charging: bool = controller.is_battery_charging() if controller else false
	var col := Color(0.62, 0.72, 0.85)
	if pct >= 0:
		_battery_label.text = _tr("bat_chg_fmt", [pct]) if charging else _tr("bat_fmt", [pct])
		if pct <= 15 and not charging:
			col = Color(1.0, 0.38, 0.38)
		elif pct <= 30 and not charging:
			col = Color(1.0, 0.78, 0.30)
		else:
			col = Color(0.55, 0.90, 0.72)
	else:
		_battery_label.text = _tr("bat_na")
	_battery_label.add_theme_color_override("font_color", col)
	if _battery_icon_rect:
		_battery_icon_rect.texture = _make_battery_icon(pct, charging, col)

func _add_player_segments(row: HBoxContainer, buttons: Array[Button]) -> void:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 2)
	row.add_child(group)
	for button in buttons:
		button.theme_type_variation = &"PlayerMiddle"
		group.add_child(button)
	buttons.front().theme_type_variation = &"PlayerLeft"
	buttons.back().theme_type_variation = &"PlayerRight"

func _build_player_page(parent: Control) -> Control:
	var page_root := Control.new()
	page_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(page_root)

	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 10)
	page_root.add_child(page)

	# Timeline row
	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 14)
	page.add_child(time_row)

	_timeline = HSlider.new()
	_timeline.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_timeline.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_timeline.min_value = 0.0
	_timeline.max_value = 1000.0
	_timeline.step = 1.0
	_timeline.custom_minimum_size = Vector2(0, 52)
	var tl_track := StyleBoxFlat.new()
	tl_track.bg_color = Color(0.14, 0.19, 0.28, 0.96)
	tl_track.border_width_top = 1
	tl_track.border_width_bottom = 1
	tl_track.border_width_left = 1
	tl_track.border_width_right = 1
	tl_track.border_color = Color(0.32, 0.45, 0.62, 0.9)
	tl_track.corner_radius_top_left = 6
	tl_track.corner_radius_top_right = 6
	tl_track.corner_radius_bottom_left = 6
	tl_track.corner_radius_bottom_right = 6
	tl_track.content_margin_top = 10
	tl_track.content_margin_bottom = 10
	var tl_fill := StyleBoxFlat.new()
	tl_fill.bg_color = Color(0.24, 0.68, 0.96, 1.0)
	tl_fill.corner_radius_top_left = 6
	tl_fill.corner_radius_top_right = 6
	tl_fill.corner_radius_bottom_left = 6
	tl_fill.corner_radius_bottom_right = 6
	tl_fill.content_margin_top = 10
	tl_fill.content_margin_bottom = 10
	var tl_fill_hl := tl_fill.duplicate() as StyleBoxFlat
	tl_fill_hl.bg_color = Color(0.38, 0.82, 1.0, 1.0)
	_timeline.add_theme_stylebox_override("slider", tl_track)
	_timeline.add_theme_stylebox_override("grabber_area", tl_fill)
	_timeline.add_theme_stylebox_override("grabber_area_highlight", tl_fill_hl)
	_timeline.add_theme_icon_override("grabber", _make_rect_grabber_icon(24, 44, Color(0.92, 0.97, 1.0, 1.0), Color(0.22, 0.68, 0.98, 1.0)))
	_timeline.add_theme_icon_override("grabber_highlight", _make_rect_grabber_icon(24, 44, Color(1.0, 1.0, 1.0, 1.0), Color(0.45, 0.92, 1.0, 1.0)))
	_timeline.add_theme_icon_override("grabber_disabled", _make_rect_grabber_icon(24, 44, Color(0.45, 0.50, 0.58, 0.85), Color(0.30, 0.35, 0.42, 0.85)))
	_timeline.drag_started.connect(func(): _seeking_by_user = true)
	_timeline.drag_ended.connect(func(value_changed: bool):
		_seeking_by_user = false
		if value_changed and controller and _duration_ms > 0:
			var target := int((_timeline.value / 1000.0) * _duration_ms)
			controller.seek_to_ms(target)
	)
	time_row.add_child(_timeline)

	_time_label = Label.new()
	_time_label.text = "00:00 / 00:00"
	_time_label.custom_minimum_size = Vector2(180, 0)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	time_row.add_child(_time_label)

	# Transport buttons + Speed selector to the right of Loop
	var transport := HBoxContainer.new()
	transport.add_theme_constant_override("separation", 10)
	transport.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_child(transport)

	var prev_btn := Button.new()
	_bind_tr(prev_btn, "prev_video")
	prev_btn.custom_minimum_size = Vector2(138, 56)
	prev_btn.pressed.connect(func(): if controller: controller.play_previous_in_folder())

	var rw_btn := Button.new()
	rw_btn.text = "−10s"
	rw_btn.custom_minimum_size = Vector2(96, 56)
	rw_btn.pressed.connect(func(): if controller: controller.seek_relative(-10000))

	_play_btn = Button.new()
	_play_btn.text = _tr("play")
	_play_btn.custom_minimum_size = Vector2(178, 58)
	_play_btn.add_theme_font_size_override("font_size", 24)
	_play_btn.pressed.connect(func(): if controller: controller.toggle_play_pause())

	var ff_btn := Button.new()
	ff_btn.text = "+30s"
	ff_btn.custom_minimum_size = Vector2(96, 56)
	ff_btn.pressed.connect(func(): if controller: controller.seek_relative(30000))

	var next_btn := Button.new()
	_bind_tr(next_btn, "next_video")
	next_btn.custom_minimum_size = Vector2(118, 56)
	next_btn.pressed.connect(func(): if controller: controller.play_next_in_folder())
	_add_player_segments(transport, [prev_btn, rw_btn, _play_btn, ff_btn, next_btn])

	_loop_btn = Button.new()
	_loop_btn.text = _tr("loop_off")
	_loop_btn.toggle_mode = true
	_loop_btn.custom_minimum_size = Vector2(124, 56)
	_loop_btn.toggled.connect(func(on: bool):
		_loop_btn.text = _tr("loop_on") if on else _tr("loop_off")
		if controller: controller.set_looping(on)
	)
	transport.add_child(_loop_btn)

	var speed_gap := Control.new()
	speed_gap.custom_minimum_size = Vector2(8, 0)
	transport.add_child(speed_gap)

	var sp_lbl := Label.new()
	_bind_tr(sp_lbl, "speed")
	sp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	transport.add_child(sp_lbl)

	var speeds := [0.5, 1.0, 1.25, 1.5, 2.0]
	_speed_dropdown = OptionButton.new()
	for idx in range(speeds.size()):
		_speed_dropdown.add_item("%sx" % str(speeds[idx]), idx)
	_speed_dropdown.select(1) # 1.0x default
	_speed_dropdown.custom_minimum_size = Vector2(116, 54)
	_speed_dropdown.item_selected.connect(func(idx: int):
		if controller and idx >= 0 and idx < speeds.size():
			controller.set_speed(speeds[idx])
	)
	transport.add_child(_speed_dropdown)

	# Single compact row for Projection (Flat / VR180 / VR360) + contextual Mode
	#   Flat  -> Flat | Curve
	#   VR180 -> EquiRect | Fisheye
	#   VR360 -> EquiRect (only option)
	var proj_mode_row := HBoxContainer.new()
	proj_mode_row.add_theme_constant_override("separation", 8)
	page.add_child(proj_mode_row)

	var p_lbl := Label.new()
	_bind_tr(p_lbl, "projection")
	p_lbl.custom_minimum_size = Vector2(128, 0)
	proj_mode_row.add_child(p_lbl)

	var proj_keys := ["proj_flat", "proj_vr180", "proj_vr360"]
	for i in range(proj_keys.size()):
		var b := Button.new()
		_bind_tr(b, proj_keys[i])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(114, 42)
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(func(): if controller: controller.set_projection_mode(i))
		_proj_btns.append(b)
	_add_player_segments(proj_mode_row, _proj_btns)

	var pm_gap := Control.new()
	pm_gap.custom_minimum_size = Vector2(28, 0)
	proj_mode_row.add_child(pm_gap)

	var sm_lbl := Label.new()
	_bind_tr(sm_lbl, "mode")
	sm_lbl.custom_minimum_size = Vector2(64, 0)
	proj_mode_row.add_child(sm_lbl)

	for i in range(2):
		var sb := Button.new()
		sb.toggle_mode = true
		sb.custom_minimum_size = Vector2(126, 42)
		sb.add_theme_font_size_override("font_size", 18)
		sb.pressed.connect(func(): if controller: controller.set_sub_mode(i))
		_sub_mode_btns.append(sb)
	_add_player_segments(proj_mode_row, _sub_mode_btns)

	var pm_spacer := Control.new()
	pm_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pm_spacer.custom_minimum_size = Vector2(24, 0)
	proj_mode_row.add_child(pm_spacer)

	_alpha_pack_btn = Button.new()
	_bind_tr(_alpha_pack_btn, "alpha_pack")
	_alpha_pack_btn.toggle_mode = true
	_alpha_pack_btn.visible = false
	_alpha_pack_btn.custom_minimum_size = Vector2(126, 42)
	_alpha_pack_btn.add_theme_font_size_override("font_size", 18)
	_alpha_pack_btn.toggled.connect(func(on: bool):
		if controller:
			controller.set_alpha_pack(on)
	)
	proj_mode_row.add_child(_alpha_pack_btn)

	# Stereo mode row (compact buttons sized to fit their labels)
	var stereo_row := HBoxContainer.new()
	stereo_row.add_theme_constant_override("separation", 8)
	page.add_child(stereo_row)

	var s_lbl := Label.new()
	_bind_tr(s_lbl, "stereo_mode")
	s_lbl.custom_minimum_size = Vector2(128, 0)
	stereo_row.add_child(s_lbl)

	var stereo_keys := ["stereo_mono", "stereo_sbs", "stereo_tb", "stereo_fs"]
	for i in range(stereo_keys.size()):
		var b := Button.new()
		_bind_tr(b, stereo_keys[i])
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(0, 42)
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_constant_override("h_separation", 8)
		b.icon = _make_stereo_mode_icon(i)
		b.pressed.connect(func(): if controller: controller.set_stereo_mode(i))
		_stereo_btns.append(b)
	_add_player_segments(stereo_row, _stereo_btns)

	var stereo_gap := Control.new()
	stereo_gap.custom_minimum_size = Vector2(16, 0)
	stereo_row.add_child(stereo_gap)

	_swap_btn = Button.new()
	_bind_tr(_swap_btn, "swap_eyes")
	_swap_btn.toggle_mode = true
	_swap_btn.custom_minimum_size = Vector2(0, 42)
	_swap_btn.add_theme_font_size_override("font_size", 18)
	_swap_btn.toggled.connect(func(on: bool): if controller: controller.set_swap_eyes(on))
	stereo_row.add_child(_swap_btn)

	var stereo_spacer := Control.new()
	stereo_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stereo_row.add_child(stereo_spacer)

	# Subtitle controls row (under Stereo Mode)
	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 10)
	page.add_child(sub_row)

	var sub_lbl := Label.new()
	_bind_tr(sub_lbl, "subtitles")
	sub_lbl.custom_minimum_size = Vector2(128, 0)
	sub_row.add_child(sub_lbl)

	_sub_enable_btn = Button.new()
	_sub_enable_btn.text = _tr("sub_on")
	_sub_enable_btn.toggle_mode = true
	_sub_enable_btn.button_pressed = true
	_sub_enable_btn.custom_minimum_size = Vector2(106, 42)
	_sub_enable_btn.add_theme_font_size_override("font_size", 18)
	_sub_enable_btn.toggled.connect(func(on: bool):
		_sub_enable_btn.text = _tr("sub_on") if on else _tr("sub_off")
		if controller:
			controller.set_subtitle_enabled(on)
	)
	sub_row.add_child(_sub_enable_btn)

	_sub_track_btn = Button.new()
	_sub_track_btn.text = _tr("sub_track")
	_sub_track_btn.visible = false
	_sub_track_btn.custom_minimum_size = Vector2(114, 42)
	_sub_track_btn.add_theme_font_size_override("font_size", 18)
	_sub_track_btn.pressed.connect(_open_embedded_sub_picker)
	sub_row.add_child(_sub_track_btn)

	_sub_load_btn = Button.new()
	_bind_tr(_sub_load_btn, "load_sub")
	_sub_load_btn.custom_minimum_size = Vector2(114, 42)
	_sub_load_btn.add_theme_font_size_override("font_size", 18)
	_sub_load_btn.pressed.connect(_open_subtitle_picker)
	sub_row.add_child(_sub_load_btn)

	var sub_sz_lbl := Label.new()
	_bind_tr(sub_sz_lbl, "size")
	sub_row.add_child(sub_sz_lbl)

	_sub_size_slider = HSlider.new()
	_sub_size_slider.min_value = 0.5
	_sub_size_slider.max_value = 2.0
	_sub_size_slider.step = 0.05
	_sub_size_slider.value = 1.0
	_sub_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_size_slider.custom_minimum_size = Vector2(96, 38)
	_sub_size_slider.value_changed.connect(func(v: float): if controller: controller.set_subtitle_size(v))
	sub_row.add_child(_sub_size_slider)

	var sub_pos_lbl := Label.new()
	_bind_tr(sub_pos_lbl, "pos_y")
	sub_row.add_child(sub_pos_lbl)

	_sub_pos_slider = HSlider.new()
	_sub_pos_slider.min_value = -80.0
	_sub_pos_slider.max_value = 80.0
	_sub_pos_slider.step = 1.0
	_sub_pos_slider.value = PlayerController.SUBTITLE_DEFAULT_DEG
	_sub_pos_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_pos_slider.custom_minimum_size = Vector2(96, 38)
	_sub_pos_slider.value_changed.connect(func(v: float):
		_update_sub_pos_label(v)
		if controller:
			controller.set_subtitle_pos_y(v)
	)
	sub_row.add_child(_sub_pos_slider)

	_sub_pos_val_label = Label.new()
	_sub_pos_val_label.custom_minimum_size = Vector2(46, 0)
	_sub_pos_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sub_pos_val_label.add_theme_font_size_override("font_size", 17)
	_sub_pos_val_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.96))
	_update_sub_pos_label(PlayerController.SUBTITLE_DEFAULT_DEG)
	sub_row.add_child(_sub_pos_val_label)

	_sub_color_btn = OptionButton.new()
	_sub_color_btn.focus_mode = Control.FOCUS_NONE
	_sub_color_btn.clip_text = true
	_sub_color_btn.custom_minimum_size = Vector2(146, 42)
	_sub_color_btn.add_theme_font_size_override("font_size", 18)
	_sub_color_btn.add_theme_constant_override("h_separation", 8)
	var color_order := PlayerController.SUBTITLE_COLOR_ORDER
	for idx in range(color_order.size()):
		var ckey: String = color_order[idx]
		var col: Color = PlayerController.SUBTITLE_COLORS[ckey]
		_sub_color_btn.add_icon_item(_make_color_swatch_icon(col, 18), _tr("color_" + ckey), idx)
	_sub_color_btn.item_selected.connect(func(idx: int):
		if idx >= 0 and idx < color_order.size():
			var ckey: String = color_order[idx]
			_on_subtitle_color_changed(ckey)
			if controller:
				controller.set_subtitle_color(ckey)
	)
	sub_row.add_child(_sub_color_btn)
	_on_subtitle_color_changed(_sub_color_key)

	# Sound Track row (always visible whether 1 track or multiple)
	var audio_row := HBoxContainer.new()
	audio_row.add_theme_constant_override("separation", 10)
	page.add_child(audio_row)

	var aud_lbl := Label.new()
	_bind_tr(aud_lbl, "sound_track")
	aud_lbl.custom_minimum_size = Vector2(128, 0)
	audio_row.add_child(aud_lbl)

	_audio_track_dropdown = OptionButton.new()
	_audio_track_dropdown.clip_text = true
	_audio_track_dropdown.custom_minimum_size = Vector2(280, 42)
	_audio_track_dropdown.add_theme_font_size_override("font_size", 18)
	_audio_track_dropdown.add_item("—", 0)
	_audio_track_dropdown.select(0)
	_audio_track_dropdown.disabled = true
	_audio_track_dropdown.item_selected.connect(func(idx: int):
		if controller:
			controller.select_audio_track(idx)
	)
	audio_row.add_child(_audio_track_dropdown)

	var aud_spacer := Control.new()
	aud_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	audio_row.add_child(aud_spacer)

	# Flat Only: Full / Half pixel aspect + compact Size & Distance sliders
	var screen_row := HBoxContainer.new()
	screen_row.add_theme_constant_override("separation", 10)
	page.add_child(screen_row)

	_flat_only_label = Label.new()
	_bind_tr(_flat_only_label, "flat_only")
	_flat_only_label.custom_minimum_size = Vector2(128, 0)
	screen_row.add_child(_flat_only_label)

	_flat_full_btn = Button.new()
	_bind_tr(_flat_full_btn, "flat_full")
	_flat_full_btn.toggle_mode = true
	_flat_full_btn.button_pressed = true
	_flat_full_btn.custom_minimum_size = Vector2(72, 40)
	_flat_full_btn.add_theme_font_size_override("font_size", 18)
	_flat_full_btn.pressed.connect(func(): if controller: controller.set_flat_half_mode(false))

	_flat_half_btn = Button.new()
	_bind_tr(_flat_half_btn, "flat_half")
	_flat_half_btn.toggle_mode = true
	_flat_half_btn.button_pressed = false
	_flat_half_btn.custom_minimum_size = Vector2(72, 40)
	_flat_half_btn.add_theme_font_size_override("font_size", 18)
	_flat_half_btn.pressed.connect(func(): if controller: controller.set_flat_half_mode(true))
	_add_player_segments(screen_row, [_flat_full_btn, _flat_half_btn])

	var flat_gap := Control.new()
	flat_gap.custom_minimum_size = Vector2(10, 0)
	screen_row.add_child(flat_gap)

	_size_label = Label.new()
	_bind_tr(_size_label, "screen_size")
	screen_row.add_child(_size_label)

	_size_slider = HSlider.new()
	_size_slider.min_value = 0.6
	_size_slider.max_value = 2.0
	_size_slider.step = 0.05
	_size_slider.value = 1.0
	_size_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_size_slider.custom_minimum_size = Vector2(100, 36)
	_size_slider.value_changed.connect(func(v: float): if controller: controller.set_screen_scale(v))
	screen_row.add_child(_size_slider)

	var dist_gap := Control.new()
	dist_gap.custom_minimum_size = Vector2(10, 0)
	screen_row.add_child(dist_gap)

	_dist_label = Label.new()
	_bind_tr(_dist_label, "distance")
	screen_row.add_child(_dist_label)

	_dist_slider = HSlider.new()
	_dist_slider.min_value = 1.6
	_dist_slider.max_value = 7.5
	_dist_slider.step = 0.1
	_dist_slider.value = 3.2
	_dist_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dist_slider.custom_minimum_size = Vector2(100, 36)
	_dist_slider.value_changed.connect(func(v: float):
		_update_dist_val_label(v)
		if controller:
			if controller.is_alpha_pack_active():
				controller.set_alpha_pack_distance(v)
			else:
				controller.set_screen_distance(v)
	)
	screen_row.add_child(_dist_slider)

	_dist_val_label = Label.new()
	_dist_val_label.custom_minimum_size = Vector2(54, 0)
	_dist_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_dist_val_label.add_theme_font_size_override("font_size", 17)
	_dist_val_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.96))
	_update_dist_val_label(3.2)
	screen_row.add_child(_dist_val_label)

	var pos_y_gap := Control.new()
	pos_y_gap.custom_minimum_size = Vector2(10, 0)
	screen_row.add_child(pos_y_gap)

	_pos_y_label = Label.new()
	_bind_tr(_pos_y_label, "pos_y")
	screen_row.add_child(_pos_y_label)

	_pos_y_slider = HSlider.new()
	_pos_y_slider.min_value = PlayerController.SCREEN_POS_Y_MIN_DEG
	_pos_y_slider.max_value = PlayerController.SCREEN_POS_Y_MAX_DEG
	_pos_y_slider.step = 1.0
	_pos_y_slider.value = PlayerController.SCREEN_POS_Y_DEFAULT_DEG
	_pos_y_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pos_y_slider.custom_minimum_size = Vector2(100, 36)
	_pos_y_slider.value_changed.connect(func(v: float):
		_update_screen_pos_y_label(v)
		if controller:
			controller.set_screen_pos_y(v)
	)
	screen_row.add_child(_pos_y_slider)

	_pos_y_val_label = Label.new()
	_pos_y_val_label.custom_minimum_size = Vector2(46, 0)
	_pos_y_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pos_y_val_label.add_theme_font_size_override("font_size", 17)
	_pos_y_val_label.add_theme_color_override("font_color", Color(0.75, 0.85, 0.96))
	_update_screen_pos_y_label(PlayerController.SCREEN_POS_Y_DEFAULT_DEG)
	screen_row.add_child(_pos_y_val_label)

	# Passthrough toggle row directly under the Flat Only "Full" button
	var pt_row := HBoxContainer.new()
	pt_row.add_theme_constant_override("separation", 8)
	page.add_child(pt_row)

	var pt_indent := Control.new()
	pt_indent.custom_minimum_size = Vector2(128, 0)
	pt_row.add_child(pt_indent)

	_passthrough_btn = Button.new()
	_passthrough_btn.text = _tr("passthrough_on")
	_passthrough_btn.toggle_mode = true
	_passthrough_btn.custom_minimum_size = Vector2(148, 40)
	_passthrough_btn.add_theme_font_size_override("font_size", 18)
	_passthrough_btn.pressed.connect(func(): if controller: controller.toggle_passthrough())
	pt_row.add_child(_passthrough_btn)

	_boundary_btn = Button.new()
	_boundary_btn.text = _tr("boundary_on")
	_boundary_btn.toggle_mode = true
	_boundary_btn.button_pressed = true
	_boundary_btn.custom_minimum_size = Vector2(148, 40)
	_boundary_btn.add_theme_font_size_override("font_size", 18)
	_boundary_btn.pressed.connect(_on_boundary_btn_pressed)
	pt_row.add_child(_boundary_btn)

	_hand_tracking_btn = Button.new()
	_hand_tracking_btn.text = _tr("hand_tracking_off")
	_hand_tracking_btn.toggle_mode = true
	_hand_tracking_btn.visible = (OS.get_name() != "Windows")
	_hand_tracking_btn.custom_minimum_size = Vector2(192, 40)
	_hand_tracking_btn.add_theme_font_size_override("font_size", 18)
	_hand_tracking_btn.toggled.connect(func(on: bool):
		_hand_tracking_btn.text = _tr("hand_tracking_on") if on else _tr("hand_tracking_off")
		if controller:
			controller.set_hand_tracking_enabled(on)
	)
	pt_row.add_child(_hand_tracking_btn)

	_adjust_btn = Button.new()
	_bind_tr(_adjust_btn, "adjustment")
	_adjust_btn.toggle_mode = true
	_adjust_btn.custom_minimum_size = Vector2(138, 40)
	_adjust_btn.add_theme_font_size_override("font_size", 18)
	_adjust_btn.toggled.connect(func(on: bool):
		if controller:
			controller.set_adjustment_open(on)
	)
	pt_row.add_child(_adjust_btn)

	var pt_spacer := Control.new()
	pt_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pt_row.add_child(pt_spacer)

	_kiosk_btn = Button.new()
	_bind_tr(_kiosk_btn, "kiosk")
	_kiosk_btn.custom_minimum_size = Vector2(110, 40)
	_kiosk_btn.add_theme_font_size_override("font_size", 18)
	_kiosk_btn.pressed.connect(func():
		if controller:
			controller.request_enter_kiosk()
	)

	_pin_btn = Button.new()
	_bind_tr(_pin_btn, "pin")
	_pin_btn.custom_minimum_size = Vector2(84, 40)
	_pin_btn.add_theme_font_size_override("font_size", 18)
	_pin_btn.pressed.connect(func():
		if controller:
			controller.request_change_pin()
	)
	_add_player_segments(pt_row, [_kiosk_btn, _pin_btn])

	# Push Language selector to the lower-right corner of the Player tab
	var bottom_spacer := Control.new()
	bottom_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(bottom_spacer)

	var lang_row := HBoxContainer.new()
	lang_row.alignment = BoxContainer.ALIGNMENT_END
	lang_row.add_theme_constant_override("separation", 10)
	page.add_child(lang_row)

	var lang_icon := TextureRect.new()
	lang_icon.name = "LanguageIcon"
	lang_icon.texture = _make_globe_icon()
	lang_icon.custom_minimum_size = Vector2(26, 26)
	lang_icon.expand_mode = TextureRect.EXPAND_KEEP_SIZE
	lang_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	lang_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lang_row.add_child(lang_icon)

	var lang_lbl := Label.new()
	_bind_tr(lang_lbl, "language")
	lang_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lang_row.add_child(lang_lbl)

	_lang_dropdown = OptionButton.new()
	for i in range(I18nScript.LANG_DISPLAY_NAMES.size()):
		_lang_dropdown.add_item(I18nScript.LANG_DISPLAY_NAMES[i], i)
	_lang_dropdown.select(I18nScript.lang_to_index(_lang))
	_lang_dropdown.custom_minimum_size = Vector2(220, 42)
	_lang_dropdown.item_selected.connect(func(idx: int):
		var code := I18nScript.index_to_lang(idx)
		if controller:
			controller.set_language(code)
		else:
			set_language(code)
	)
	lang_row.add_child(_lang_dropdown)

	# Floating SMB subtitle file picker overlay
	_sub_picker_panel = PanelContainer.new()
	_sub_picker_panel.visible = false
	_sub_picker_panel.anchor_left = 0.10
	_sub_picker_panel.anchor_right = 0.90
	_sub_picker_panel.anchor_top = 0.06
	_sub_picker_panel.anchor_bottom = 0.92
	var sp_style := StyleBoxFlat.new()
	sp_style.bg_color = Color(0.07, 0.10, 0.16, 0.98)
	sp_style.corner_radius_top_left = 14
	sp_style.corner_radius_top_right = 14
	sp_style.corner_radius_bottom_left = 14
	sp_style.corner_radius_bottom_right = 14
	sp_style.border_width_top = 2
	sp_style.border_width_bottom = 2
	sp_style.border_width_left = 2
	sp_style.border_width_right = 2
	sp_style.border_color = Color(0.35, 0.72, 1.0, 0.85)
	sp_style.content_margin_left = 16
	sp_style.content_margin_right = 16
	sp_style.content_margin_top = 14
	sp_style.content_margin_bottom = 14
	_sub_picker_panel.add_theme_stylebox_override("panel", sp_style)
	page_root.add_child(_sub_picker_panel)

	var sp_vbox := VBoxContainer.new()
	sp_vbox.add_theme_constant_override("separation", 10)
	_sub_picker_panel.add_child(sp_vbox)

	var sp_hdr := HBoxContainer.new()
	sp_hdr.add_theme_constant_override("separation", 10)
	sp_vbox.add_child(sp_hdr)

	_sub_picker_title_label = Label.new()
	_sub_picker_title_label.text = "Subtitles in Current SMB Folder"
	_sub_picker_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_picker_title_label.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0))
	sp_hdr.add_child(_sub_picker_title_label)

	var sp_close_btn := Button.new()
	_bind_tr(sp_close_btn, "close")
	sp_close_btn.custom_minimum_size = Vector2(110, 40)
	sp_close_btn.pressed.connect(_close_subtitle_picker)
	sp_hdr.add_child(sp_close_btn)

	_sub_picker_scroll = ScrollContainer.new()
	_sub_picker_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sub_picker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sp_vbox.add_child(_sub_picker_scroll)

	_sub_picker_list = VBoxContainer.new()
	_sub_picker_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub_picker_list.add_theme_constant_override("separation", 6)
	_sub_picker_scroll.add_child(_sub_picker_list)

	return page_root

func _open_embedded_sub_picker() -> void:
	if _sub_picker_panel == null or _sub_picker_list == null:
		return
	for child in _sub_picker_list.get_children():
		child.queue_free()
	if _sub_picker_title_label:
		_sub_picker_title_label.text = _tr("sub_picker_embedded", [_embedded_sub_tracks.size()])
	if _embedded_sub_tracks.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = _tr("sub_picker_no_embedded")
		empty_lbl.add_theme_color_override("font_color", Color(0.70, 0.78, 0.88))
		_sub_picker_list.add_child(empty_lbl)
	else:
		for i in range(_embedded_sub_tracks.size()):
			var item = _embedded_sub_tracks[i]
			if not (item is Dictionary):
				continue
			var lbl: String = str(item.get("label", "Track %d" % (i + 1)))
			var is_sel := (i == _active_embedded_sub_idx)
			var b := Button.new()
			b.text = ("✓  %s" % lbl) if is_sel else lbl
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.custom_minimum_size = Vector2(0, 48)
			var track_list_idx := i
			b.pressed.connect(func():
				_close_subtitle_picker()
				if controller:
					controller.select_embedded_subtitle(track_list_idx)
			)
			_sub_picker_list.add_child(b)
	_close_subtitle_color_picker()
	_sub_picker_panel.visible = true

func _on_embedded_sub_tracks_updated(tracks: Array, active_idx: int) -> void:
	_embedded_sub_tracks = tracks
	_active_embedded_sub_idx = active_idx
	if _sub_track_btn:
		_sub_track_btn.visible = not tracks.is_empty()
		_sub_track_btn.text = _tr("sub_track_n", [tracks.size()]) if tracks.size() > 1 else _tr("sub_track")

func _on_audio_tracks_updated(tracks: Array, active_idx: int) -> void:
	if _audio_track_dropdown == null:
		return
	_audio_track_dropdown.clear()
	_audio_track_dropdown.visible = true
	if tracks.is_empty():
		_audio_track_dropdown.add_item("—", 0)
		_audio_track_dropdown.select(0)
		_audio_track_dropdown.disabled = true
		return
	for i in range(tracks.size()):
		var item = tracks[i]
		var lbl := str(item.get("label", "Track %d" % (i + 1))) if item is Dictionary else ("Track %d" % (i + 1))
		_audio_track_dropdown.add_item(lbl, i)
	if active_idx >= 0 and active_idx < tracks.size():
		_audio_track_dropdown.select(active_idx)
	else:
		_audio_track_dropdown.select(0)
	_audio_track_dropdown.disabled = false

func _make_stereo_mode_icon(mode_idx: int) -> ImageTexture:
	var w := 24
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var stroke := Color(0.92, 0.96, 1.0, 0.96)
	var fill_a := Color(0.45, 0.80, 1.0, 0.34)
	var fill_b := Color(0.75, 0.92, 1.0, 0.24)

	var draw_rect_box := func(x0: int, y0: int, x1: int, y1: int, fill_col: Color):
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				var is_border := (x == x0 or x == x1 or y == y0 or y == y1)
				var is_corner := ((x == x0 or x == x1) and (y == y0 or y == y1))
				if is_corner:
					continue
				if is_border:
					img.set_pixel(x, y, stroke)
				else:
					img.set_pixel(x, y, fill_col)

	if mode_idx == 0:
		# Mono: single full frame
		draw_rect_box.call(1, 1, w - 2, h - 2, fill_a)
	elif mode_idx == 1:
		# SBS: two frames side by side (left | right)
		draw_rect_box.call(0, 1, 10, h - 2, fill_a)
		draw_rect_box.call(13, 1, w - 1, h - 2, fill_b)
	elif mode_idx == 2:
		# Top-Bottom: two frames stacked vertically (top / bottom)
		draw_rect_box.call(2, 0, w - 3, 6, fill_a)
		draw_rect_box.call(2, 9, w - 3, h - 1, fill_b)
	else:
		# Frame Sequential: two overlapping offset frames (alternating L / R frames)
		draw_rect_box.call(0, 0, 15, 11, fill_b)
		draw_rect_box.call(7, 4, w - 1, h - 1, fill_a)

	return ImageTexture.create_from_image(img)

func _open_subtitle_picker() -> void:
	if _sub_picker_panel == null:
		return
	for child in _sub_picker_list.get_children():
		child.queue_free()
	var is_local := controller != null and controller.active_source == PlayerController.MediaSource.LOCAL
	var is_smb := controller != null and controller.active_source == PlayerController.MediaSource.SMB
	if _sub_picker_title_label:
		if is_local:
			_sub_picker_title_label.text = _tr("sub_picker_local")
		elif is_smb:
			_sub_picker_title_label.text = _tr("sub_picker_smb")
		else:
			_sub_picker_title_label.text = _tr("subtitles")
	var loading := Label.new()
	loading.text = (
		_tr("sub_picker_scanning_local")
		if is_local
		else _tr("sub_picker_scanning_smb")
	)
	loading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	loading.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
	_sub_picker_list.add_child(loading)
	_close_subtitle_color_picker()
	_sub_picker_panel.visible = true
	if controller:
		controller.list_subtitles()

func _close_subtitle_picker() -> void:
	if _sub_picker_panel:
		_sub_picker_panel.visible = false

func _make_color_swatch_icon(col: Color, sz: int = 16) -> ImageTexture:
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var border := Color(0.10, 0.14, 0.22, 0.95)
	var rim := Color(0.95, 0.98, 1.0, 0.55)
	for y in range(sz):
		for x in range(sz):
			var edge := (x == 0 or y == 0 or x == sz - 1 or y == sz - 1)
			var corner := ((x == 0 or x == sz - 1) and (y == 0 or y == sz - 1))
			if corner:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
			elif edge:
				img.set_pixel(x, y, rim if col.get_luminance() < 0.35 else border)
			else:
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)

func is_point_on_title_bar(vp_pos: Vector2) -> bool:
	if _main_panel_bg == null or not _main_panel_bg.visible:
		return false
	if _title_box == null or not _title_box.is_visible_in_tree():
		return false
	var r := _title_box.get_global_rect()
	return vp_pos.x >= 0.0 and vp_pos.x <= r.end.x and vp_pos.y >= 0.0 and vp_pos.y <= r.end.y + 4.0

func _on_adjustment_state_changed(is_open: bool) -> void:
	if _adjust_btn:
		_adjust_btn.set_pressed_no_signal(is_open)

func _close_subtitle_color_picker() -> void:
	if _sub_color_btn:
		var pop := _sub_color_btn.get_popup()
		if pop and pop.visible:
			pop.hide()

func _on_subtitle_color_changed(color_key: String) -> void:
	var norm := color_key.to_lower()
	if not PlayerController.SUBTITLE_COLORS.has(norm):
		norm = "white"
	_sub_color_key = norm
	if _sub_color_btn:
		var idx := PlayerController.SUBTITLE_COLOR_ORDER.find(norm)
		if idx >= 0 and _sub_color_btn.selected != idx:
			_sub_color_btn.select(idx)

func _on_smb_sub_list_received(result: Dictionary) -> void:
	if _sub_picker_list == null or _sub_picker_panel == null or not _sub_picker_panel.visible:
		return
	for child in _sub_picker_list.get_children():
		child.queue_free()

	var src: String = str(result.get("source", ""))
	var dir_label: String = str(result.get("dir", ""))
	if _sub_picker_title_label and not dir_label.is_empty():
		_sub_picker_title_label.text = (
			_tr("sub_picker_local_dir", [dir_label])
			if src == "local"
			else _tr("sub_picker_smb_dir", [dir_label])
		)

	if not bool(result.get("ok", false)):
		var err_lbl := Label.new()
		err_lbl.text = str(result.get("error", "Could not list subtitle files."))
		err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		err_lbl.add_theme_color_override("font_color", Color(1.0, 0.58, 0.54))
		_sub_picker_list.add_child(err_lbl)
		return

	var items: Array = result.get("items", [])
	if items.is_empty():
		var empty_lbl := Label.new()
		if src == "local":
			empty_lbl.text = _tr("sub_picker_no_local")
		else:
			empty_lbl.text = _tr("sub_picker_no_smb")
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_color_override("font_color", Color(0.70, 0.78, 0.88))
		_sub_picker_list.add_child(empty_lbl)

		if src == "local" and bool(result.get("needs_all_files_permission", false)):
			var perm_hint := Label.new()
			perm_hint.text = _tr("sub_picker_perm_hint")
			perm_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			perm_hint.add_theme_color_override("font_color", Color(0.95, 0.80, 0.45))
			_sub_picker_list.add_child(perm_hint)

			var perm_row := HBoxContainer.new()
			perm_row.add_theme_constant_override("separation", 10)
			_sub_picker_list.add_child(perm_row)

			var grant_btn := Button.new()
			grant_btn.text = "Allow All Files Access"
			grant_btn.custom_minimum_size = Vector2(230, 44)
			grant_btn.pressed.connect(func():
				if controller:
					controller.request_all_files_permission()
			)
			perm_row.add_child(grant_btn)

			var retry_btn := Button.new()
			retry_btn.text = "Refresh"
			retry_btn.custom_minimum_size = Vector2(120, 44)
			retry_btn.pressed.connect(_open_subtitle_picker)
			perm_row.add_child(retry_btn)
		return

	for item in items:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var sub_name: String = str(d.get("name", ""))
		var size_kb := float(int(d.get("size", 0))) / 1024.0
		var b := Button.new()
		b.text = "%s  (%.1f KB)" % [sub_name, size_kb]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 48)
		b.pressed.connect(func():
			_close_subtitle_picker()
			if controller:
				controller.load_subtitle_item(d)
		)
		_sub_picker_list.add_child(b)

func _on_subtitle_status_changed(enabled: bool, loaded_name: String) -> void:
	if _sub_enable_btn:
		_sub_enable_btn.set_pressed_no_signal(enabled)
		_sub_enable_btn.text = _tr("sub_on") if enabled else _tr("sub_off")
	if _sub_load_btn:
		_sub_load_btn.tooltip_text = loaded_name if not loaded_name.is_empty() else _tr("load_sub")

func _update_sub_pos_label(angle_deg: float) -> void:
	if _sub_pos_val_label:
		var deg_i := int(round(angle_deg))
		_sub_pos_val_label.text = "+%d°" % deg_i if deg_i > 0 else "%d°" % deg_i

func _browser_surface(fill: Color, padding: int = 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(10)
	style.set_content_margin_all(padding)
	return style

func _make_file_check_icon(checked: bool) -> ImageTexture:
	var img := Image.create(24, 24, false, Image.FORMAT_RGBA8)
	var fill := Color("3085da") if checked else Color("97b3d1")
	for y in 24:
		for x in 24:
			var p := Vector2(x + 0.5, y + 0.5)
			# Signed distance to the rounded square; leave a 2 px ring when empty.
			var q := (p - Vector2(12, 12)).abs() - Vector2(7, 7)
			var edge := q.max(Vector2.ZERO).length() + minf(maxf(q.x, q.y), 0.0) - 5.0
			var pixel := fill
			pixel.a = clampf(0.5 - edge, 0.0, 1.0)
			if checked:
				var a := Geometry2D.get_closest_point_to_segment(p, Vector2(5.5, 12), Vector2(10, 16.5))
				var b := Geometry2D.get_closest_point_to_segment(p, Vector2(10, 16.5), Vector2(18.5, 7.5))
				pixel = pixel.lerp(Color.WHITE, clampf(2.0 - minf(p.distance_to(a), p.distance_to(b)), 0.0, 1.0))
			else:
				pixel.a *= clampf(edge + 2.5, 0.0, 1.0)
			img.set_pixel(x, y, pixel)
	return ImageTexture.create_from_image(img)

func _build_browser_theme() -> Theme:
	# Shared by Network and Local Files, including dynamically populated rows.
	var th := Theme.new()
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var source := "pressed" if state == "hover_pressed" else state
		var style := theme.get_stylebox(source, "Button").duplicate() as StyleBoxFlat
		style.set_border_width_all(0)
		style.content_margin_left = 11
		style.content_margin_right = 11
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		for kind in ["Button", "MenuButton"]:
			th.set_stylebox(state, kind, style)
		# File and server rows share a surface. Only hover and selection need a fill.
		var row := style.duplicate() as StyleBoxFlat
		if state == "normal":
			row.bg_color = Color.TRANSPARENT
		elif state in ["pressed", "hover_pressed"]:
			row.bg_color = Color(0.12, 0.32, 0.52)
		th.set_stylebox(state, "BrowserRow", row)
		var captioned := row.duplicate() as StyleBoxFlat
		captioned.content_margin_right = 50
		th.set_stylebox(state, "BrowserCaptionRow", captioned)
	th.set_type_variation("BrowserRow", "Button")
	th.set_type_variation("BrowserCaptionRow", "Button")
	# Center a 24 px checkbox in a larger target without painting a second button.
	th.set_type_variation("LocalFileCheck", "CheckBox")
	th.set_icon("unchecked", "LocalFileCheck", _make_file_check_icon(false))
	th.set_icon("checked", "LocalFileCheck", _make_file_check_icon(true))
	var clear := _browser_surface(Color.TRANSPARENT, 10)
	var hover := _browser_surface(Color(0.27, 0.52, 0.79, 0.28), 10)
	hover.expand_margin_left = -4
	hover.expand_margin_right = -4
	hover.expand_margin_top = -7
	hover.expand_margin_bottom = -7
	for state: String in ["normal", "pressed", "hover", "hover_pressed"]:
		th.set_stylebox(state, "LocalFileCheck", hover if state.begins_with("hover") else clear)
	var field := theme.get_stylebox("normal", "LineEdit").duplicate() as StyleBoxFlat
	field.bg_color = Color(0.055, 0.078, 0.12)
	field.set_border_width_all(0)
	th.set_stylebox("normal", "LineEdit", field)
	# Keep the original focus outline for text entry and keyboard navigation.
	return th

func _build_network_page(parent: Control) -> Control:
	var net_root := VBoxContainer.new()
	net_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	net_root.add_theme_constant_override("separation", 14)
	net_root.theme = _browser_theme
	parent.add_child(net_root)

	var sub_bar := HBoxContainer.new()
	sub_bar.add_theme_constant_override("separation", 6)
	net_root.add_child(sub_bar)

	var sub_inactive := _browser_surface(Color.TRANSPARENT, 6)
	var sub_hover := _browser_surface(Color(0.18, 0.25, 0.35), 6)
	var sub_active := _browser_surface(Color(0.12, 0.27, 0.42), 6)

	_net_sub_btns.clear()
	_net_sub_pages.clear()
	var sub_keys := ["tab_smb", "tab_dlna", "tab_jellyfin", "tab_emby"]
	for i in range(sub_keys.size()):
		var sb := Button.new()
		_bind_tr(sb, sub_keys[i])
		sb.toggle_mode = true
		sb.focus_mode = Control.FOCUS_NONE
		sb.custom_minimum_size = Vector2(140, 42)
		sb.add_theme_font_size_override("font_size", 18)
		sb.add_theme_stylebox_override("normal", sub_inactive)
		sb.add_theme_stylebox_override("hover", sub_hover)
		sb.add_theme_stylebox_override("pressed", sub_active)
		sb.add_theme_stylebox_override("hover_pressed", sub_active)
		sb.add_theme_color_override("font_color", Color(0.68, 0.77, 0.88))
		sb.add_theme_color_override("font_hover_color", Color(0.88, 0.94, 1.0))
		sb.add_theme_color_override("font_pressed_color", Color(0.55, 0.88, 1.0))
		sb.add_theme_color_override("font_hover_pressed_color", Color(0.97, 0.99, 1.0))
		sb.pressed.connect(_select_network_subtab.bind(i))
		sub_bar.add_child(sb)
		_net_sub_btns.append(sb)

	var sub_stack := Control.new()
	sub_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	net_root.add_child(sub_stack)

	_net_sub_pages.append(_build_smb_panel(sub_stack))
	_net_sub_pages.append(_build_dlna_panel(sub_stack))
	_net_sub_pages.append(_build_jellyfin_page(sub_stack))
	_net_sub_pages.append(_build_emby_page(sub_stack))
	_select_network_subtab(0)

	return net_root

func _select_network_subtab(sub_idx: int) -> void:
	if _net_active_sub == 0 and sub_idx != 0 and _pages.size() > 1 and _pages[1].visible:
		_record_current_smb_scroll(true)
	_close_smb_keyboard()
	_close_smb_add_dialog()
	_close_jf_keyboard()
	_close_emby_keyboard()
	_net_active_sub = clampi(sub_idx, 0, maxi(0, _net_sub_pages.size() - 1))
	for i in range(_net_sub_pages.size()):
		var is_active := (i == _net_active_sub)
		_net_sub_pages[i].visible = is_active
		if i < _net_sub_btns.size():
			_net_sub_btns[i].button_pressed = is_active
			_net_sub_btns[i].z_index = 2 if is_active else 0
	if _pages.size() > 1 and _pages[1].visible:
		if _net_active_sub == 0:
			_restore_smb_on_enter()
		elif _net_active_sub == 1:
			_enter_dlna_panel()

func _enter_dlna_panel() -> void:
	if not _dlna_scanned_once and controller:
		_dlna_scanned_once = true
		_start_dlna_scan()

func _make_show_image_toggle() -> Button:
	var btn := Button.new()
	_bind_tr(btn, "show_image")
	btn.icon = _make_images_icon()
	btn.add_theme_constant_override("h_separation", 6)
	btn.toggle_mode = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.button_pressed = _show_images
	btn.custom_minimum_size = Vector2(102, 38)
	btn.add_theme_font_size_override("font_size", 16)
	btn.toggled.connect(_on_show_image_toggled)
	_show_image_btns.append(btn)
	return btn

func _on_show_image_toggled(enabled: bool) -> void:
	_show_images = enabled
	for sib in _show_image_btns:
		if is_instance_valid(sib):
			sib.set_pressed_no_signal(enabled)
	if controller:
		controller.set_show_images(enabled)
	if _smb_has_items:
		var smb_scroll := _smb_file_scroll.scroll_vertical if _smb_file_scroll else 0
		_render_smb_file_list(_smb_last_items, smb_scroll)
	if _dlna_has_items:
		var dlna_scroll := _dlna_file_scroll.scroll_vertical if _dlna_file_scroll else 0
		_render_dlna_file_list(_dlna_last_items, dlna_scroll)
	if _win_local_has_items:
		var loc_scroll := _lib_scroll.scroll_vertical if _lib_scroll else 0
		_render_win_local_file_list(_win_local_last_items, loc_scroll)

func _build_dlna_panel(parent: Control) -> Control:
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 18)
	parent.add_child(cols)

	var box_style := _browser_surface(Color(0.068, 0.095, 0.145))

	# --- Left Column: Discovered DLNA Servers + Scan button ---
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.32
	left_col.add_theme_constant_override("separation", 8)
	cols.add_child(left_col)

	var srv_hdr := HBoxContainer.new()
	srv_hdr.add_theme_constant_override("separation", 10)
	left_col.add_child(srv_hdr)

	var srv_lbl := Label.new()
	_bind_tr(srv_lbl, "dlna_servers_title")
	srv_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srv_lbl.add_theme_font_size_override("font_size", 18)
	srv_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	srv_lbl.custom_minimum_size = Vector2(0, 38)
	srv_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	srv_hdr.add_child(srv_lbl)

	_dlna_scan_btn = Button.new()
	_dlna_scan_btn.text = _tr("dlna_scan")
	_dlna_scan_btn.add_theme_font_size_override("font_size", 17)
	_dlna_scan_btn.custom_minimum_size = Vector2(104, 40)
	_dlna_scan_btn.pressed.connect(_start_dlna_scan)
	srv_hdr.add_child(_dlna_scan_btn)

	var srv_panel := PanelContainer.new()
	srv_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	srv_panel.add_theme_stylebox_override("panel", box_style)
	left_col.add_child(srv_panel)

	_dlna_server_scroll = ScrollContainer.new()
	_dlna_server_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlna_server_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	srv_panel.add_child(_dlna_server_scroll)

	_dlna_server_list = VBoxContainer.new()
	_dlna_server_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlna_server_list.add_theme_constant_override("separation", 6)
	_dlna_server_scroll.add_child(_dlna_server_list)

	# --- Right Column: Folder / Media List + UP ---
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.68
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)

	var list_hdr := HBoxContainer.new()
	list_hdr.add_theme_constant_override("separation", 6)
	right_col.add_child(list_hdr)

	_dlna_up_btn = Button.new()
	_bind_tr(_dlna_up_btn, "smb_up")
	_dlna_up_btn.icon = _make_folder_up_icon()
	_dlna_up_btn.add_theme_constant_override("h_separation", 6)
	_dlna_up_btn.add_theme_font_size_override("font_size", 16)
	_dlna_up_btn.custom_minimum_size = Vector2(84, 40)
	_dlna_up_btn.disabled = true
	_dlna_up_btn.pressed.connect(_dlna_go_up)
	list_hdr.add_child(_dlna_up_btn)

	list_hdr.add_child(_make_show_image_toggle())

	_dlna_search_btn = Button.new()
	_bind_tr(_dlna_search_btn, "fm_search")
	_dlna_search_btn.icon = _make_search_icon()
	_dlna_search_btn.add_theme_constant_override("h_separation", 6)
	_dlna_search_btn.add_theme_font_size_override("font_size", 16)
	_dlna_search_btn.custom_minimum_size = Vector2(96, 38)
	_dlna_search_btn.disabled = true
	_dlna_search_btn.pressed.connect(func(): _open_search_overlay("dlna"))
	list_hdr.add_child(_dlna_search_btn)

	list_hdr.add_child(_make_sort_menu_btn())

	_dlna_path_label = Label.new()
	_dlna_path_label.text = ""
	_dlna_path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlna_path_label.clip_text = true
	_dlna_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_dlna_path_label.add_theme_font_size_override("font_size", 16)
	_dlna_path_label.add_theme_color_override("font_color", Color(0.55, 0.78, 0.98))
	list_hdr.add_child(_dlna_path_label)

	var file_panel := PanelContainer.new()
	file_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	file_panel.add_theme_stylebox_override("panel", box_style)
	right_col.add_child(file_panel)

	_dlna_file_scroll = ScrollContainer.new()
	_dlna_file_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlna_file_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dlna_file_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_dlna_file_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	file_panel.add_child(_dlna_file_scroll)

	_dlna_file_list = VBoxContainer.new()
	_dlna_file_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dlna_file_list.add_theme_constant_override("separation", 6)
	_dlna_file_scroll.add_child(_dlna_file_list)

	_refresh_dlna_server_list()
	_show_dlna_file_hint(_tr("dlna_init_hint"))
	return cols

func _start_dlna_scan() -> void:
	_dlna_scanned_once = true
	_dlna_scanning = true
	if _dlna_scan_btn:
		_dlna_scan_btn.disabled = true
		_dlna_scan_btn.text = _tr("dlna_scanning")
	_refresh_dlna_server_list()
	if controller:
		controller.dlna_discover()

func _show_dlna_file_hint(msg: String, is_error: bool = false) -> void:
	if _dlna_file_list == null:
		return
	for child in _dlna_file_list.get_children():
		_dlna_file_list.remove_child(child)
		child.queue_free()
	var lbl := Label.new()
	lbl.text = msg
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.52) if is_error else Color(0.65, 0.72, 0.82))
	_dlna_file_list.add_child(lbl)

func _refresh_dlna_server_list() -> void:
	if _dlna_server_list == null:
		return
	for child in _dlna_server_list.get_children():
		_dlna_server_list.remove_child(child)
		child.queue_free()
	if _dlna_servers.is_empty():
		var empty := Label.new()
		empty.text = _tr("dlna_scanning") if _dlna_scanning else _tr("dlna_no_servers")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color", Color(0.65, 0.75, 0.88))
		_dlna_server_list.add_child(empty)
		return

	var cur_ctrl := str(_dlna_cur_server.get("control_url", ""))
	for entry in _dlna_servers:
		if not (entry is Dictionary):
			continue
		var srv: Dictionary = entry
		var sname: String = str(srv.get("name", "DLNA Server"))
		var shost: String = str(srv.get("host", ""))
		var is_sel := (not cur_ctrl.is_empty() and str(srv.get("control_url", "")) == cur_ctrl)
		var b := Button.new()
		b.theme_type_variation = &"BrowserRow"
		b.toggle_mode = true
		b.button_pressed = is_sel
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 52)
		b.text = ("📡  %s\n%s" % [sname, shost]) if not shost.is_empty() else ("📡  %s" % sname)
		b.pressed.connect(func():
			_dlna_select_server(srv)
		)
		_dlna_server_list.add_child(b)

func _on_dlna_servers_updated(servers: Array, scanning: bool) -> void:
	_dlna_servers = servers.duplicate()
	_dlna_scanning = scanning
	if _dlna_scan_btn:
		_dlna_scan_btn.disabled = scanning
		_dlna_scan_btn.text = _tr("dlna_scanning") if scanning else _tr("dlna_scan")
	_refresh_dlna_server_list()

func _dlna_select_server(server: Dictionary) -> void:
	_dlna_cur_server = server.duplicate()
	var sname := str(server.get("name", "DLNA Server"))
	_dlna_nav_stack = [{ "object_id": "0", "name": sname, "scroll": 0 }]
	_dlna_restore_scroll_on_load = false
	_refresh_dlna_server_list()
	_dlna_update_breadcrumb()
	_show_dlna_file_hint(_tr("dlna_loading_folder"))
	if controller:
		controller.dlna_browse(_dlna_cur_server, "0")

func _dlna_update_breadcrumb() -> void:
	if _dlna_path_label:
		var parts: Array[String] = []
		for frame in _dlna_nav_stack:
			parts.append(str(frame.get("name", "")))
		_dlna_path_label.text = " / ".join(parts)
		_dlna_path_label.tooltip_text = _dlna_path_label.text
	if _dlna_up_btn:
		_dlna_up_btn.disabled = (_dlna_nav_stack.size() <= 1)
	if _dlna_search_btn:
		_dlna_search_btn.disabled = _dlna_cur_server.is_empty()

func _dlna_open_folder(object_id: String, folder_name: String) -> void:
	if _dlna_cur_server.is_empty():
		return
	if not _dlna_nav_stack.is_empty() and _dlna_file_scroll:
		_dlna_nav_stack[_dlna_nav_stack.size() - 1]["scroll"] = maxi(0, _dlna_file_scroll.scroll_vertical)
	_dlna_nav_stack.append({ "object_id": object_id, "name": folder_name, "scroll": 0 })
	_dlna_restore_scroll_on_load = false
	_dlna_update_breadcrumb()
	_show_dlna_file_hint(_tr("dlna_loading_folder"))
	if controller:
		controller.dlna_browse(_dlna_cur_server, object_id)

func _dlna_go_up() -> void:
	if _dlna_cur_server.is_empty() or _dlna_nav_stack.size() <= 1:
		return
	_dlna_nav_stack.pop_back()
	var top: Dictionary = _dlna_nav_stack[_dlna_nav_stack.size() - 1]
	_dlna_restore_scroll_on_load = true
	_dlna_update_breadcrumb()
	_show_dlna_file_hint(_tr("dlna_loading_folder"))
	if controller:
		controller.dlna_browse(_dlna_cur_server, str(top.get("object_id", "0")))

func _on_dlna_browse_received(result: Dictionary) -> void:
	if _dlna_file_list == null:
		return
	if not bool(result.get("ok", false)):
		_dlna_has_items = false
		_dlna_last_items = []
		_dlna_restore_scroll_on_load = false
		_show_dlna_file_hint("Error: " + str(result.get("error", "Browse failed")), true)
		return

	var items: Array = result.get("items", [])
	_dlna_last_items = items.duplicate()
	_dlna_has_items = true
	var restore_target := 0
	if _dlna_restore_scroll_on_load and not _dlna_nav_stack.is_empty():
		restore_target = maxi(0, int(_dlna_nav_stack[_dlna_nav_stack.size() - 1].get("scroll", 0)))
	_dlna_restore_scroll_on_load = false
	_render_dlna_file_list(_dlna_last_items, restore_target)

func _render_dlna_file_list(items: Array, target_scroll: int) -> void:
	if _dlna_file_list == null:
		return
	for child in _dlna_file_list.get_children():
		_dlna_file_list.remove_child(child)
		child.queue_free()
	if _dlna_file_scroll:
		_dlna_file_scroll.scroll_vertical = 0

	var dlna_playlist: Array[Dictionary] = []
	var sorted_items := _sort_file_list_items(items)
	var added_count := 0
	var search_hit_ctrl: Control = null
	for item in sorted_items:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var item_name: String = str(d.get("name", ""))
		var is_dir: bool = bool(d.get("is_dir", false))
		var is_img: bool = (not is_dir) and (bool(d.get("is_image", false)) or PlayerController.is_image_path(item_name))
		if is_img and not _show_images:
			continue

		var row_btn := Button.new()
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.clip_text = true
		row_btn.custom_minimum_size = Vector2(0, 50)
		row_btn.theme_type_variation = &"BrowserRow"
		if is_dir:
			var obj_id: String = str(d.get("object_id", ""))
			var cc: int = int(d.get("child_count", -1))
			row_btn.text = ("📁  %s  (%d)" % [item_name, cc]) if cc >= 0 else ("📁  %s" % item_name)
			row_btn.pressed.connect(func():
				_clear_search_highlight()
				_dlna_open_folder(obj_id, item_name)
			)
		else:
			var media_url: String = str(d.get("url", ""))
			var obj_id_f: String = str(d.get("object_id", ""))
			var media_ext: String = str(d.get("ext", ""))
			var sub_url: String = str(d.get("subtitle_url", ""))
			var sub_name: String = str(d.get("subtitle_name", ""))
			var size_bytes: int = int(d.get("size", 0))
			var dur_str: String = str(d.get("duration", "")).split(".")[0]
			var play_idx := dlna_playlist.size()
			dlna_playlist.append({
				"source": "dlna",
				"url": media_url,
				"name": item_name,
				"is_image": is_img,
				"ext": media_ext,
				"subtitle_url": sub_url,
				"subtitle_name": sub_name,
			})
			var meta_parts: Array[String] = []
			if size_bytes > 0:
				meta_parts.append(_format_file_size(size_bytes))
			if not is_img and not dur_str.is_empty():
				meta_parts.append(dur_str)
			var meta_suffix := ("  (%s)" % " • ".join(meta_parts)) if not meta_parts.is_empty() else ""
			row_btn.text = "%s  %s%s" % ["🖼️" if is_img else "🎬", item_name, meta_suffix]
			var has_sub := (not is_img) and (not sub_url.is_empty() or bool(d.get("has_sub", false)))
			row_btn.set_meta("has_sub_badge", has_sub)
			if has_sub:
				_attach_subtitle_badge(row_btn)
			if not is_img:
				row_btn.set_meta("media_key", "dlna:" + media_url.strip_edges())
				_apply_last_played_highlight(row_btn)
			if _apply_search_match_highlight(row_btn, "dlna", [media_url, obj_id_f, item_name]):
				search_hit_ctrl = row_btn
			row_btn.pressed.connect(func():
				if controller:
					controller.set_folder_playlist(dlna_playlist, play_idx)
					controller.dlna_play(media_url, item_name, is_img, media_ext, sub_url, sub_name)
					_select_tab(0)
			)
		_dlna_file_list.add_child(row_btn)
		added_count += 1

	if added_count == 0:
		_show_dlna_file_hint(_tr("dlna_empty_folder"))
		return

	if search_hit_ctrl != null:
		_dlna_scroll_restore_frames = 0
		_schedule_search_scroll(_dlna_file_scroll, search_hit_ctrl)
	else:
		_dlna_target_scroll = maxi(0, target_scroll)
		_dlna_scroll_restore_frames = 3
		if _dlna_file_scroll:
			_dlna_file_scroll.scroll_vertical = _dlna_target_scroll

func _restore_smb_on_enter() -> void:
	if not _smb_loaded_this_session and not _smb_last_server.is_empty() and controller:
		_smb_connect(_smb_last_server, _smb_last_user, _smb_last_pass, _smb_last_share, _smb_last_path, true)
	elif _smb_loaded_this_session:
		var saved_scroll := int(_smb_scroll_positions.get(_current_smb_folder_key(), 0))
		_schedule_smb_scroll_restore(saved_scroll)

func _build_smb_panel(parent: Control) -> Control:
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 18)
	parent.add_child(cols)

	# --- Left Column: Server List + Add (+) button ---
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.30
	left_col.add_theme_constant_override("separation", 8)
	cols.add_child(left_col)

	var srv_hdr := HBoxContainer.new()
	srv_hdr.add_theme_constant_override("separation", 8)
	left_col.add_child(srv_hdr)

	var prev_lbl := Label.new()
	_bind_tr(prev_lbl, "smb_prev_servers")
	prev_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prev_lbl.add_theme_font_size_override("font_size", 18)
	prev_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	prev_lbl.custom_minimum_size = Vector2(0, 38)
	prev_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	srv_hdr.add_child(prev_lbl)

	_smb_add_btn = Button.new()
	_smb_add_btn.icon = _make_plus_icon()
	_smb_add_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_smb_add_btn.focus_mode = Control.FOCUS_NONE
	_smb_add_btn.custom_minimum_size = Vector2(44, 40)
	_smb_add_btn.pressed.connect(_open_smb_add_dialog)
	srv_hdr.add_child(_smb_add_btn)

	var box_style := _browser_surface(Color(0.068, 0.095, 0.145))
	var prev_panel := PanelContainer.new()
	prev_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prev_panel.add_theme_stylebox_override("panel", box_style)
	left_col.add_child(prev_panel)

	_smb_prev_scroll = ScrollContainer.new()
	_smb_prev_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_smb_prev_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	prev_panel.add_child(_smb_prev_scroll)

	_smb_prev_list = VBoxContainer.new()
	_smb_prev_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_smb_prev_list.add_theme_constant_override("separation", 6)
	_smb_prev_scroll.add_child(_smb_prev_list)

	# --- Right Column: File/Folder List + UP ---
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.70
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)

	var list_hdr := HBoxContainer.new()
	list_hdr.add_theme_constant_override("separation", 6)
	right_col.add_child(list_hdr)

	_smb_up_btn = Button.new()
	_bind_tr(_smb_up_btn, "smb_up")
	_smb_up_btn.icon = _make_folder_up_icon()
	_smb_up_btn.add_theme_constant_override("h_separation", 6)
	_smb_up_btn.add_theme_font_size_override("font_size", 16)
	_smb_up_btn.custom_minimum_size = Vector2(84, 40)
	_smb_up_btn.disabled = true
	_smb_up_btn.pressed.connect(_smb_go_up)
	list_hdr.add_child(_smb_up_btn)

	list_hdr.add_child(_make_show_image_toggle())

	_smb_search_btn = Button.new()
	_bind_tr(_smb_search_btn, "fm_search")
	_smb_search_btn.icon = _make_search_icon()
	_smb_search_btn.add_theme_constant_override("h_separation", 6)
	_smb_search_btn.add_theme_font_size_override("font_size", 16)
	_smb_search_btn.custom_minimum_size = Vector2(96, 38)
	_smb_search_btn.disabled = true
	_smb_search_btn.pressed.connect(func(): _open_search_overlay("smb"))
	list_hdr.add_child(_smb_search_btn)

	list_hdr.add_child(_make_sort_menu_btn())

	_smb_modify_btn = Button.new()
	_smb_modify_btn.text = _tr("fm_modify")
	_smb_modify_btn.icon = _make_modify_icon()
	_smb_modify_btn.add_theme_constant_override("h_separation", 6)
	_smb_modify_btn.add_theme_font_size_override("font_size", 16)
	_smb_modify_btn.toggle_mode = true
	_smb_modify_btn.focus_mode = Control.FOCUS_NONE
	_smb_modify_btn.custom_minimum_size = Vector2(98, 38)
	_smb_modify_btn.disabled = true
	_smb_modify_btn.toggled.connect(func(on: bool): _set_modify_mode("smb", on))
	list_hdr.add_child(_smb_modify_btn)

	_smb_path_label = Label.new()
	_smb_path_label.text = ""
	_smb_path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_smb_path_label.clip_text = true
	_smb_path_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_smb_path_label.add_theme_font_size_override("font_size", 16)
	_smb_path_label.add_theme_color_override("font_color", Color(0.55, 0.78, 0.98))
	list_hdr.add_child(_smb_path_label)

	right_col.add_child(_build_modify_action_bar("smb"))
	right_col.add_child(_build_clipboard_bar("smb"))

	var file_panel := PanelContainer.new()
	file_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	file_panel.add_theme_stylebox_override("panel", box_style)
	right_col.add_child(file_panel)

	_smb_file_scroll = ScrollContainer.new()
	_smb_file_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_smb_file_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_smb_file_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_smb_file_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_smb_file_scroll.get_v_scroll_bar().value_changed.connect(_on_smb_scroll_changed)
	file_panel.add_child(_smb_file_scroll)

	_smb_file_list = VBoxContainer.new()
	_smb_file_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_smb_file_list.add_theme_constant_override("separation", 6)
	_smb_file_scroll.add_child(_smb_file_list)

	var init_lbl := Label.new()
	_bind_tr(init_lbl, "smb_init_hint")
	init_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	init_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
	_smb_file_list.add_child(init_lbl)

	_refresh_smb_prev_list()
	return cols

func _build_smb_add_dialog() -> void:
	_smb_add_panel = PanelContainer.new()
	_smb_add_panel.visible = false
	_smb_add_panel.z_index = 10
	_smb_add_panel.anchor_left = 0.12
	_smb_add_panel.anchor_right = 0.88
	_smb_add_panel.anchor_top = 0.08
	_smb_add_panel.anchor_bottom = 0.92
	var dlg_style := StyleBoxFlat.new()
	dlg_style.bg_color = Color(0.065, 0.095, 0.145, 0.99)
	dlg_style.corner_radius_top_left = 14
	dlg_style.corner_radius_top_right = 14
	dlg_style.corner_radius_bottom_left = 14
	dlg_style.corner_radius_bottom_right = 14
	dlg_style.border_width_top = 2
	dlg_style.border_width_bottom = 2
	dlg_style.border_width_left = 2
	dlg_style.border_width_right = 2
	dlg_style.border_color = Color(0.38, 0.78, 1.0, 0.92)
	dlg_style.content_margin_left = 20
	dlg_style.content_margin_right = 20
	dlg_style.content_margin_top = 16
	dlg_style.content_margin_bottom = 16
	_smb_add_panel.add_theme_stylebox_override("panel", dlg_style)
	add_child(_smb_add_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_smb_add_panel.add_child(vbox)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vbox.add_child(hdr)

	var title_lbl := Label.new()
	_bind_tr(title_lbl, "smb_add_title")
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 22)
	title_lbl.add_theme_color_override("font_color", Color(0.50, 0.85, 1.0))
	hdr.add_child(title_lbl)

	var close_btn := Button.new()
	_bind_tr(close_btn, "close")
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(96, 40)
	close_btn.pressed.connect(_close_smb_add_dialog)
	hdr.add_child(close_btn)

	# Server IP / Name row
	var r_srv := HBoxContainer.new()
	r_srv.add_theme_constant_override("separation", 12)
	vbox.add_child(r_srv)

	var srv_lbl := Label.new()
	_bind_tr(srv_lbl, "smb_server_lbl")
	srv_lbl.custom_minimum_size = Vector2(205, 0)
	srv_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	srv_lbl.add_theme_font_size_override("font_size", 18)
	srv_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	r_srv.add_child(srv_lbl)

	_smb_server_input = LineEdit.new()
	_smb_server_input.placeholder_text = "192.168.1.50"
	_smb_server_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_smb_server_input.custom_minimum_size = Vector2(0, 44)
	_smb_server_input.text_submitted.connect(func(_t: String): _submit_smb_add_dialog())
	_wire_smb_input(_smb_server_input, "smb_server_lbl")
	r_srv.add_child(_smb_server_input)
	_smb_active_input = _smb_server_input

	# User Name row
	var r_usr := HBoxContainer.new()
	r_usr.add_theme_constant_override("separation", 12)
	vbox.add_child(r_usr)

	var user_lbl := Label.new()
	_bind_tr(user_lbl, "smb_user_lbl")
	user_lbl.custom_minimum_size = Vector2(205, 0)
	user_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	user_lbl.add_theme_font_size_override("font_size", 18)
	user_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	r_usr.add_child(user_lbl)

	_smb_user_input = LineEdit.new()
	_smb_user_input.placeholder_text = "guest"
	_smb_user_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_smb_user_input.custom_minimum_size = Vector2(0, 44)
	_smb_user_input.text_submitted.connect(func(_t: String): _submit_smb_add_dialog())
	_wire_smb_input(_smb_user_input, "smb_user_lbl")
	r_usr.add_child(_smb_user_input)

	# Password row
	var r_pwd := HBoxContainer.new()
	r_pwd.add_theme_constant_override("separation", 12)
	vbox.add_child(r_pwd)

	var pass_lbl := Label.new()
	_bind_tr(pass_lbl, "smb_pass_lbl")
	pass_lbl.custom_minimum_size = Vector2(205, 0)
	pass_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	pass_lbl.add_theme_font_size_override("font_size", 18)
	pass_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	r_pwd.add_child(pass_lbl)

	_smb_pass_input = LineEdit.new()
	_smb_pass_input.secret = true
	_smb_pass_input.placeholder_text = _tr("smb_optional")
	_smb_pass_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_smb_pass_input.custom_minimum_size = Vector2(0, 44)
	_smb_pass_input.text_submitted.connect(func(_t: String): _submit_smb_add_dialog())
	_wire_smb_input(_smb_pass_input, "smb_pass_lbl")
	r_pwd.add_child(_smb_pass_input)

	# Action row (Keyboard toggle + Cancel + Connect)
	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 12)
	vbox.add_child(act_row)

	_smb_add_kb_toggle_btn = Button.new()
	_smb_add_kb_toggle_btn.icon = _make_keyboard_icon()
	_smb_add_kb_toggle_btn.toggle_mode = true
	_smb_add_kb_toggle_btn.focus_mode = Control.FOCUS_NONE
	_smb_add_kb_toggle_btn.custom_minimum_size = Vector2(56, 44)
	_smb_add_kb_toggle_btn.toggled.connect(func(on: bool):
		if on:
			_open_smb_keyboard(_smb_active_input if _smb_active_input else _smb_server_input, _smb_kb_active_key)
		else:
			_close_smb_keyboard()
	)
	act_row.add_child(_smb_add_kb_toggle_btn)

	var act_spacer := Control.new()
	act_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	act_row.add_child(act_spacer)

	var cancel_btn := Button.new()
	_bind_tr(cancel_btn, "fm_cancel")
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.custom_minimum_size = Vector2(112, 44)
	cancel_btn.pressed.connect(_close_smb_add_dialog)
	act_row.add_child(cancel_btn)

	var connect_btn := Button.new()
	_bind_tr(connect_btn, "smb_connect")
	connect_btn.focus_mode = Control.FOCUS_NONE
	connect_btn.custom_minimum_size = Vector2(138, 44)
	var conn_norm := StyleBoxFlat.new()
	conn_norm.bg_color = Color(0.16, 0.46, 0.76, 0.98)
	conn_norm.corner_radius_top_left = 10
	conn_norm.corner_radius_top_right = 10
	conn_norm.corner_radius_bottom_left = 10
	conn_norm.corner_radius_bottom_right = 10
	conn_norm.border_width_top = 1
	conn_norm.border_width_bottom = 1
	conn_norm.border_width_left = 1
	conn_norm.border_width_right = 1
	conn_norm.border_color = Color(0.45, 0.86, 1.0, 0.95)
	conn_norm.content_margin_left = 14
	conn_norm.content_margin_right = 14
	conn_norm.content_margin_top = 8
	conn_norm.content_margin_bottom = 8
	var conn_hov := conn_norm.duplicate() as StyleBoxFlat
	conn_hov.bg_color = Color(0.22, 0.58, 0.90, 1.0)
	connect_btn.add_theme_stylebox_override("normal", conn_norm)
	connect_btn.add_theme_stylebox_override("hover", conn_hov)
	connect_btn.add_theme_stylebox_override("pressed", conn_hov)
	connect_btn.pressed.connect(_submit_smb_add_dialog)
	act_row.add_child(connect_btn)

	# --- Built-in VR soft keyboard inside Add SMB Server dialog ---
	_smb_kb_panel = PanelContainer.new()
	_smb_kb_panel.visible = false
	_smb_kb_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var kbp_style := StyleBoxFlat.new()
	kbp_style.bg_color = Color(0.08, 0.11, 0.17, 0.98)
	kbp_style.corner_radius_top_left = 10
	kbp_style.corner_radius_top_right = 10
	kbp_style.corner_radius_bottom_left = 10
	kbp_style.corner_radius_bottom_right = 10
	kbp_style.border_width_top = 1
	kbp_style.border_width_bottom = 1
	kbp_style.border_width_left = 1
	kbp_style.border_width_right = 1
	kbp_style.border_color = Color(0.32, 0.68, 0.96, 0.82)
	kbp_style.content_margin_left = 10
	kbp_style.content_margin_right = 10
	kbp_style.content_margin_top = 8
	kbp_style.content_margin_bottom = 8
	_smb_kb_panel.add_theme_stylebox_override("panel", kbp_style)
	vbox.add_child(_smb_kb_panel)

	var kb_vbox := VBoxContainer.new()
	kb_vbox.add_theme_constant_override("separation", 5)
	_smb_kb_panel.add_child(kb_vbox)

	var kb_hdr := HBoxContainer.new()
	kb_hdr.add_theme_constant_override("separation", 10)
	kb_vbox.add_child(kb_hdr)

	_smb_kb_title_label = Label.new()
	_smb_kb_title_label.text = _tr("editing_fmt", [_tr("smb_server_lbl").trim_suffix(":")])
	_smb_kb_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_smb_kb_title_label.add_theme_font_size_override("font_size", 15)
	_smb_kb_title_label.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0))
	kb_hdr.add_child(_smb_kb_title_label)

	var close_kb_btn := Button.new()
	_bind_tr(close_kb_btn, "close")
	close_kb_btn.focus_mode = Control.FOCUS_NONE
	close_kb_btn.custom_minimum_size = Vector2(96, 34)
	close_kb_btn.pressed.connect(_close_smb_keyboard)
	kb_hdr.add_child(close_kb_btn)

	var smb_rows := [
		["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "_"],
		["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "/", "\\"],
		["a", "s", "d", "f", "g", "h", "j", "k", "l", ".", "@", ":"],
		["SHIFT", "z", "x", "c", "v", "b", "n", "m", "!", "%", "⌫"]
	]
	for r in smb_rows:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		kb_vbox.add_child(hbox)
		for key_label in r:
			var kb := Button.new()
			kb.text = key_label
			kb.focus_mode = Control.FOCUS_NONE
			kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kb.custom_minimum_size = Vector2(0, 44)
			if key_label == "SHIFT":
				kb.toggle_mode = true
				kb.toggled.connect(func(on: bool):
					for lb in _smb_kb_letter_btns:
						lb.text = lb.text.to_upper() if on else lb.text.to_lower()
				)
			elif key_label == "⌫":
				kb.pressed.connect(func():
					if _smb_active_input:
						_delete_char_left_of_caret(_smb_active_input)
				)
			else:
				if key_label.length() == 1 and key_label >= "a" and key_label <= "z":
					_smb_kb_letter_btns.append(kb)
				kb.pressed.connect(func():
					if _smb_active_input:
						_smb_active_input.grab_focus()
						_smb_active_input.insert_text_at_caret(kb.text)
				)
			hbox.add_child(kb)

func _open_smb_add_dialog() -> void:
	if _smb_add_panel == null:
		return
	_close_search_overlay()
	_close_confirm_delete()
	if _smb_server_input:
		_smb_server_input.text = ""
	if _smb_user_input:
		_smb_user_input.text = ""
	if _smb_pass_input:
		_smb_pass_input.text = ""
	_smb_active_input = _smb_server_input
	_smb_kb_active_key = "smb_server_lbl"
	_smb_add_panel.visible = true
	if OS.get_name() != "Windows":
		_open_smb_keyboard(_smb_server_input, "smb_server_lbl")
	else:
		_close_smb_keyboard()
	if _smb_server_input:
		_smb_server_input.grab_focus()

func _close_smb_add_dialog() -> void:
	_close_smb_keyboard()
	if _smb_add_panel:
		_smb_add_panel.visible = false

func _submit_smb_add_dialog() -> void:
	var srv := _smb_server_input.text.strip_edges() if _smb_server_input else ""
	var usr := _smb_user_input.text if _smb_user_input else ""
	var pwd := _smb_pass_input.text if _smb_pass_input else ""
	if srv.is_empty():
		if _status_label:
			_status_label.text = "Please enter an SMB Server IP/Name."
		return
	_close_smb_add_dialog()
	_smb_connect(srv, usr, pwd, "", "")

func _wire_smb_input(input: LineEdit, label_name: String) -> void:
	input.focus_entered.connect(func():
		_smb_active_input = input
		_smb_kb_active_key = label_name
		if _smb_kb_title_label:
			_smb_kb_title_label.text = _tr("editing_fmt", [_tr(label_name).trim_suffix(":")])
		if OS.get_name() != "Windows":
			_open_smb_keyboard(input, label_name)
	)
	input.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_open_smb_keyboard(input, label_name)
	)

func _open_smb_keyboard(target: LineEdit, label_key: String) -> void:
	_smb_active_input = target
	_smb_kb_active_key = label_key
	if _smb_kb_title_label:
		_smb_kb_title_label.text = _tr("editing_fmt", [_tr(label_key).trim_suffix(":")])
	if _smb_kb_panel:
		_smb_kb_panel.visible = true
	if _smb_add_panel:
		_smb_add_panel.anchor_top = 0.08
		_smb_add_panel.anchor_bottom = 0.92
	if _smb_add_kb_toggle_btn:
		_smb_add_kb_toggle_btn.set_pressed_no_signal(true)

func _close_smb_keyboard() -> void:
	if _smb_kb_panel:
		_smb_kb_panel.visible = false
	if _smb_add_panel:
		_smb_add_panel.anchor_top = 0.24
		_smb_add_panel.anchor_bottom = 0.72
	if _smb_add_kb_toggle_btn:
		_smb_add_kb_toggle_btn.set_pressed_no_signal(false)

func _delete_char_left_of_caret(target: LineEdit) -> void:
	target.grab_focus()
	if target.has_selection():
		var from_col := target.get_selection_from_column()
		var to_col := target.get_selection_to_column()
		target.delete_text(from_col, to_col)
		target.deselect()
		target.caret_column = from_col
		return
	var col := target.caret_column
	if col > 0:
		target.delete_text(col - 1, col)
		target.caret_column = col - 1

func _load_smb_servers() -> void:
	_smb_servers.clear()
	_smb_scroll_positions.clear()
	var cfg := ConfigFile.new()
	if cfg.load(SMB_SERVERS_PATH) == OK:
		var saved = cfg.get_value("smb", "servers", [])
		if saved is Array:
			for entry in saved:
				if entry is Dictionary and not str(entry.get("server", "")).strip_edges().is_empty():
					_smb_servers.append({
						"server": str(entry.get("server", "")),
						"user": str(entry.get("user", "")),
						"pass": str(entry.get("pass", ""))
					})
					if _smb_servers.size() >= MAX_SMB_SERVERS:
						break
		_smb_last_server = str(cfg.get_value("last_location", "server", "")).strip_edges()
		_smb_last_user = str(cfg.get_value("last_location", "user", ""))
		_smb_last_pass = str(cfg.get_value("last_location", "pass", ""))
		_smb_last_share = str(cfg.get_value("last_location", "share", ""))
		_smb_last_path = str(cfg.get_value("last_location", "path", ""))
		var saved_scrolls = cfg.get_value("scroll_positions", "map", {})
		if saved_scrolls is Dictionary:
			for k in saved_scrolls.keys():
				_smb_scroll_positions[str(k)] = maxi(0, int(saved_scrolls[k]))

func _save_smb_servers() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("smb", "servers", _smb_servers)
	if not _smb_last_server.is_empty():
		cfg.set_value("last_location", "server", _smb_last_server)
		cfg.set_value("last_location", "user", _smb_last_user)
		cfg.set_value("last_location", "pass", _smb_last_pass)
		cfg.set_value("last_location", "share", _smb_last_share)
		cfg.set_value("last_location", "path", _smb_last_path)
	# Trim scroll map if it grows large.
	if _smb_scroll_positions.size() > 60:
		var keys := _smb_scroll_positions.keys()
		for i in range(0, keys.size() - 60):
			_smb_scroll_positions.erase(keys[i])
	cfg.set_value("scroll_positions", "map", _smb_scroll_positions)
	cfg.save(SMB_SERVERS_PATH)

func _smb_folder_key(host: String, share: String, path: String) -> String:
	return "%s|%s|%s" % [host.strip_edges().to_lower(), share, path]

func _current_smb_folder_key() -> String:
	var host := _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
	return _smb_folder_key(host, _smb_cur_share, _smb_cur_path)

func _on_smb_scroll_changed(val: float) -> void:
	if _smb_restoring_scroll or not _smb_loaded_this_session:
		return
	var key := _current_smb_folder_key()
	if key.begins_with("|"):
		return
	_smb_scroll_positions[key] = maxi(0, int(round(val)))
	_smb_scroll_save_timer = 0.35

func _record_current_smb_scroll(save_now: bool) -> void:
	if _smb_file_scroll == null or not _smb_loaded_this_session:
		return
	var key := _current_smb_folder_key()
	if key.begins_with("|"):
		return
	_smb_scroll_positions[key] = maxi(0, _smb_file_scroll.scroll_vertical)
	if save_now:
		_smb_scroll_save_timer = -1.0
		_save_smb_servers()
	else:
		_smb_scroll_save_timer = 0.35

func _schedule_smb_scroll_restore(target_scroll: int) -> void:
	_smb_target_scroll = maxi(0, target_scroll)
	_smb_restoring_scroll = true
	_smb_scroll_restore_frames = 3
	if _smb_file_scroll:
		_smb_file_scroll.scroll_vertical = _smb_target_scroll

func _record_smb_server(server: String, user: String, pass_str: String) -> void:
	var trimmed := server.strip_edges()
	if trimmed.is_empty():
		return
	for i in range(_smb_servers.size() - 1, -1, -1):
		if str(_smb_servers[i].get("server", "")).to_lower() == trimmed.to_lower():
			_smb_servers.remove_at(i)
	_smb_servers.push_front({ "server": trimmed, "user": user, "pass": pass_str })
	if _smb_servers.size() > MAX_SMB_SERVERS:
		_smb_servers.resize(MAX_SMB_SERVERS)
	_save_smb_servers()
	_refresh_smb_prev_list()

func _refresh_smb_prev_list() -> void:
	if _smb_prev_list == null:
		return
	for child in _smb_prev_list.get_children():
		child.queue_free()
	if _smb_servers.is_empty():
		var empty := Label.new()
		empty.text = _tr("smb_no_saved")
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.add_theme_color_override("font_color", Color(0.60, 0.68, 0.78))
		_smb_prev_list.add_child(empty)
		return
	var active_srv := (_smb_cur_server if not _smb_cur_server.is_empty() else _smb_cur_host).strip_edges().to_lower()
	for entry in _smb_servers:
		var srv: String = str(entry.get("server", ""))
		var usr: String = str(entry.get("user", ""))
		var pwd: String = str(entry.get("pass", ""))
		var is_sel := (not active_srv.is_empty()) and (srv.strip_edges().to_lower() == active_srv)
		var b := Button.new()
		b.theme_type_variation = &"BrowserRow"
		b.toggle_mode = true
		b.button_pressed = is_sel
		b.text = srv if usr.is_empty() else "%s\n(%s)" % [srv, usr]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(func():
			_smb_connect(srv, usr, pwd, "", "")
		)
		_smb_prev_list.add_child(b)

func _smb_connect(server: String, user: String, pwd: String, share: String, rel_path: String, restore_scroll: bool = false) -> void:
	if server.is_empty():
		if _status_label:
			_status_label.text = "Please enter an SMB Server IP/Name."
		return
	_smb_cur_server = server
	_smb_cur_user = user
	_smb_cur_pass = pwd
	_smb_restore_scroll_on_load = restore_scroll
	_refresh_smb_prev_list()
	if _smb_file_list:
		for child in _smb_file_list.get_children():
			child.queue_free()
		var conn_lbl := Label.new()
		conn_lbl.text = "Connecting to %s…" % server
		conn_lbl.add_theme_color_override("font_color", Color(0.68, 0.80, 0.94))
		_smb_file_list.add_child(conn_lbl)
	if controller:
		controller.smb_list(server, user, pwd, share, rel_path)

func _smb_go_up() -> void:
	if _smb_cur_server.is_empty() and _smb_cur_host.is_empty():
		return
	_record_current_smb_scroll(true)
	var target_srv := _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
	if not _smb_cur_path.is_empty():
		var slash := _smb_cur_path.rfind("/")
		var parent_path := "" if slash < 0 else _smb_cur_path.left(slash)
		_smb_connect(target_srv, _smb_cur_user, _smb_cur_pass, _smb_cur_share, parent_path, true)
	elif not _smb_cur_share.is_empty():
		_smb_connect(target_srv, _smb_cur_user, _smb_cur_pass, "", "", true)

func _on_smb_list_received(result: Dictionary) -> void:
	_smb_restoring_scroll = true
	for child in _smb_file_list.get_children():
		_smb_file_list.remove_child(child)
		child.queue_free()
	_smb_file_scroll.scroll_vertical = 0

	if not bool(result.get("ok", false)):
		_smb_has_items = false
		_smb_last_items = []
		_smb_restoring_scroll = false
		_smb_restore_scroll_on_load = false
		var err_lbl := Label.new()
		err_lbl.text = "Error: " + str(result.get("error", "Connection failed"))
		err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		err_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.52))
		_smb_file_list.add_child(err_lbl)
		return

	_smb_cur_host = str(result.get("host", ""))
	_smb_cur_share = str(result.get("share", ""))
	_smb_cur_path = str(result.get("path", ""))
	_smb_loaded_this_session = true
	_smb_last_server = _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
	_smb_last_user = _smb_cur_user
	_smb_last_pass = _smb_cur_pass
	_smb_last_share = _smb_cur_share
	_smb_last_path = _smb_cur_path
	_record_smb_server(_smb_cur_server, _smb_cur_user, _smb_cur_pass)

	var path_disp := "//" + _smb_cur_host
	if not _smb_cur_share.is_empty():
		path_disp += "/" + _smb_cur_share
	if not _smb_cur_path.is_empty():
		path_disp += "/" + _smb_cur_path
	_smb_path_label.text = path_disp
	_smb_path_label.tooltip_text = path_disp
	_smb_up_btn.disabled = _smb_cur_share.is_empty()
	if _smb_search_btn:
		_smb_search_btn.disabled = _smb_cur_share.is_empty()
	if _smb_modify_btn:
		_smb_modify_btn.disabled = _smb_cur_share.is_empty()
	_smb_selected.clear()
	if _smb_cur_share.is_empty() and _smb_modify_mode:
		_smb_modify_mode = false
		if _smb_modify_btn:
			_smb_modify_btn.set_pressed_no_signal(false)
	_refresh_modify_ui("smb")

	var items: Array = result.get("items", [])
	_smb_last_items = items.duplicate()
	_smb_has_items = true
	var restore_target := 0
	if _smb_restore_scroll_on_load:
		restore_target = int(_smb_scroll_positions.get(_current_smb_folder_key(), 0))
	_smb_restore_scroll_on_load = false
	_render_smb_file_list(_smb_last_items, restore_target)

func _render_smb_file_list(items: Array, restore_target: int) -> void:
	if _smb_file_list == null or _smb_file_scroll == null:
		return
	_smb_restoring_scroll = true
	for child in _smb_file_list.get_children():
		_smb_file_list.remove_child(child)
		child.queue_free()
	_smb_file_scroll.scroll_vertical = 0

	var smb_video_entries: Array[Dictionary] = []
	var smb_srv_for_list := _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
	var smb_usr_for_list := _smb_cur_user
	var smb_pwd_for_list := _smb_cur_pass
	var can_modify := _smb_modify_mode and not _smb_cur_share.is_empty()
	var sorted_items := _sort_file_list_items(items)
	var added_count := 0
	var search_hit_ctrl: Control = null
	for item in sorted_items:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var item_name: String = str(d.get("name", ""))
		var item_share: String = str(d.get("share", _smb_cur_share))
		var item_path: String = str(d.get("path", ""))
		var is_dir: bool = bool(d.get("is_dir", false))
		var size_bytes: int = int(d.get("size", 0))
		var is_img := (not is_dir) and (bool(d.get("is_image", false)) or PlayerController.is_image_path(item_name))
		if is_img and not _show_images:
			continue

		var row_btn := Button.new()
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.clip_text = true
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.custom_minimum_size = Vector2(0, 50)
		row_btn.theme_type_variation = &"BrowserRow"

		var sel_key := _norm_match_key(item_share + "/" + item_path)
		var sel_desc := {
			"name": item_name,
			"share": item_share,
			"path": item_path,
			"is_dir": is_dir,
		}
		var cb: CheckBox = null
		var row_host: Control = row_btn
		if can_modify and not item_path.is_empty():
			var hbox := HBoxContainer.new()
			hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_theme_constant_override("separation", 8)
			cb = CheckBox.new()
			cb.focus_mode = Control.FOCUS_NONE
			cb.custom_minimum_size = Vector2(36, 50)
			cb.button_pressed = _smb_selected.has(sel_key)
			cb.toggled.connect(func(checked: bool):
				if checked:
					_smb_selected[sel_key] = sel_desc
				else:
					_smb_selected.erase(sel_key)
				_refresh_modify_ui("smb")
			)
			hbox.add_child(cb)
			hbox.add_child(row_btn)
			row_host = hbox

		if is_dir:
			row_btn.text = "📁  %s" % item_name
			row_btn.pressed.connect(func():
				_clear_search_highlight()
				_record_current_smb_scroll(true)
				var srv := _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
				_smb_connect(srv, _smb_cur_user, _smb_cur_pass, item_share, item_path, false)
			)
		else:
			var vid_idx := smb_video_entries.size()
			smb_video_entries.append({
				"source": "smb",
				"server": smb_srv_for_list,
				"user": smb_usr_for_list,
				"pass": smb_pwd_for_list,
				"share": item_share,
				"path": item_path,
				"name": item_name,
			})
			var size_str := _format_file_size(size_bytes)
			row_btn.text = "%s  %s  (%s)" % ["🖼️" if is_img else "🎬", item_name, size_str]
			var has_sub := (not is_img) and bool(d.get("has_sub", false))
			row_btn.set_meta("has_sub_badge", has_sub)
			if has_sub:
				_attach_subtitle_badge(row_btn)
			if not is_img:
				var norm_rel := item_path.replace("\\", "/")
				row_btn.set_meta("media_key", "smb:" + smb_srv_for_list.strip_edges().to_lower() + "/" + item_share + "/" + norm_rel)
				_apply_last_played_highlight(row_btn)
			if _apply_search_match_highlight(row_btn, "smb", [item_share + "/" + item_path, item_path, item_name]):
				search_hit_ctrl = row_host
			if cb != null:
				row_btn.pressed.connect(func():
					cb.button_pressed = not cb.button_pressed
				)
			else:
				row_btn.pressed.connect(func():
					_record_current_smb_scroll(true)
					if controller:
						controller.set_folder_playlist(smb_video_entries, vid_idx)
						controller.smb_play(smb_srv_for_list, smb_usr_for_list, smb_pwd_for_list, item_share, item_path, item_name)
						_select_tab(0)
				)
		_smb_file_list.add_child(row_host)
		added_count += 1

	_refresh_modify_ui("smb")
	if added_count == 0:
		_smb_restoring_scroll = false
		var empty := Label.new()
		empty.text = _tr("smb_empty_folder")
		empty.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
		_smb_file_list.add_child(empty)
		return

	if search_hit_ctrl != null:
		_smb_restoring_scroll = false
		_smb_scroll_restore_frames = 0
		_schedule_search_scroll(_smb_file_scroll, search_hit_ctrl)
	else:
		_schedule_smb_scroll_restore(restore_target)

func _build_library_page(parent: Control) -> Control:
	if _is_windows_local_browser:
		return _build_win_local_browser_page(parent)
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 14)
	parent.add_child(cols)

	cols.theme = _browser_theme
	var box_style := _browser_surface(Color(0.068, 0.095, 0.145))

	# --- Left Column: Android Storage Volumes (auto-shown when USB OTG drive is connected) ---
	_android_storage_col = VBoxContainer.new()
	_android_storage_col.custom_minimum_size = Vector2(182, 0)
	_android_storage_col.add_theme_constant_override("separation", 8)
	_android_storage_col.visible = false
	cols.add_child(_android_storage_col)

	var stor_lbl := Label.new()
	_bind_tr(stor_lbl, "local_storage_title")
	stor_lbl.clip_text = true
	stor_lbl.add_theme_font_size_override("font_size", 18)
	stor_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	stor_lbl.custom_minimum_size = Vector2(0, 40)
	stor_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_android_storage_col.add_child(stor_lbl)

	var stor_panel := PanelContainer.new()
	stor_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stor_panel.add_theme_stylebox_override("panel", box_style)
	_android_storage_col.add_child(stor_panel)

	var stor_scroll := ScrollContainer.new()
	stor_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stor_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stor_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	stor_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	stor_panel.add_child(stor_scroll)

	_android_storage_list = VBoxContainer.new()
	_android_storage_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_android_storage_list.add_theme_constant_override("separation", 6)
	stor_scroll.add_child(_android_storage_list)

	# --- Right Column: Toolbar & File List ---
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 8)
	cols.add_child(page)

	var list_hdr := HBoxContainer.new()
	list_hdr.add_theme_constant_override("separation", 6)
	page.add_child(list_hdr)

	_win_local_up_btn = Button.new()
	_bind_tr(_win_local_up_btn, "smb_up")
	_win_local_up_btn.icon = _make_folder_up_icon()
	_win_local_up_btn.add_theme_constant_override("h_separation", 6)
	_win_local_up_btn.add_theme_font_size_override("font_size", 16)
	_win_local_up_btn.custom_minimum_size = Vector2(84, 40)
	_win_local_up_btn.disabled = true
	_win_local_up_btn.pressed.connect(_win_local_go_up)
	list_hdr.add_child(_win_local_up_btn)

	_android_usb_btn = Button.new()
	_bind_tr(_android_usb_btn, "usb_scan")
	_android_usb_btn.icon = _make_usb_icon()
	_android_usb_btn.add_theme_constant_override("h_separation", 6)
	_android_usb_btn.add_theme_font_size_override("font_size", 16)
	_android_usb_btn.custom_minimum_size = Vector2(84, 38)
	_android_usb_btn.pressed.connect(func():
		if controller:
			controller.refresh_usb_devices()
	)
	list_hdr.add_child(_android_usb_btn)

	list_hdr.add_child(_make_show_image_toggle())

	_local_search_btn = Button.new()
	_bind_tr(_local_search_btn, "fm_search")
	_local_search_btn.icon = _make_search_icon()
	_local_search_btn.add_theme_constant_override("h_separation", 6)
	_local_search_btn.add_theme_font_size_override("font_size", 16)
	_local_search_btn.custom_minimum_size = Vector2(96, 38)
	_local_search_btn.pressed.connect(func(): _open_search_overlay("local"))
	list_hdr.add_child(_local_search_btn)

	list_hdr.add_child(_make_sort_menu_btn())

	_local_modify_btn = Button.new()
	_local_modify_btn.text = _tr("fm_modify")
	_local_modify_btn.icon = _make_modify_icon()
	_local_modify_btn.add_theme_constant_override("h_separation", 6)
	_local_modify_btn.add_theme_font_size_override("font_size", 16)
	_local_modify_btn.toggle_mode = true
	_local_modify_btn.focus_mode = Control.FOCUS_NONE
	_local_modify_btn.custom_minimum_size = Vector2(98, 38)
	_local_modify_btn.toggled.connect(func(on: bool): _set_modify_mode("local", on))
	list_hdr.add_child(_local_modify_btn)

	_win_local_path_label = Label.new()
	_win_local_path_label.text = "/sdcard"
	_win_local_path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_win_local_path_label.clip_text = true
	_win_local_path_label.add_theme_font_size_override("font_size", 16)
	_win_local_path_label.add_theme_color_override("font_color", Color(0.55, 0.78, 0.98))
	list_hdr.add_child(_win_local_path_label)

	page.add_child(_build_modify_action_bar("local"))
	page.add_child(_build_clipboard_bar("local"))

	var file_panel := PanelContainer.new()
	file_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	file_panel.add_theme_stylebox_override("panel", box_style)
	page.add_child(file_panel)

	_lib_scroll = ScrollContainer.new()
	_lib_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lib_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lib_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_lib_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_lib_scroll.get_v_scroll_bar().value_changed.connect(_on_win_local_scroll_changed)
	file_panel.add_child(_lib_scroll)

	_file_list = VBoxContainer.new()
	_file_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_list.add_theme_constant_override("separation", 6)
	_lib_scroll.add_child(_file_list)

	return cols

func _build_win_local_browser_page(parent: Control) -> Control:
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.add_theme_constant_override("separation", 18)
	parent.add_child(cols)

	cols.theme = _browser_theme
	var box_style := _browser_surface(Color(0.068, 0.095, 0.145))

	# --- Left Column: Windows Drive List ---
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.09
	left_col.custom_minimum_size = Vector2(108, 0)
	left_col.add_theme_constant_override("separation", 8)
	cols.add_child(left_col)

	var drv_lbl := Label.new()
	_bind_tr(drv_lbl, "local_drives_title")
	drv_lbl.clip_text = true
	drv_lbl.add_theme_font_size_override("font_size", 18)
	drv_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
	drv_lbl.custom_minimum_size = Vector2(0, 40)
	drv_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	left_col.add_child(drv_lbl)

	var drv_box_style := box_style.duplicate() as StyleBoxFlat
	drv_box_style.content_margin_left = 6
	drv_box_style.content_margin_right = 6
	var drv_panel := PanelContainer.new()
	drv_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	drv_panel.add_theme_stylebox_override("panel", drv_box_style)
	left_col.add_child(drv_panel)

	_win_drive_scroll = ScrollContainer.new()
	_win_drive_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_win_drive_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	drv_panel.add_child(_win_drive_scroll)

	_win_drive_list = VBoxContainer.new()
	_win_drive_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_win_drive_list.add_theme_constant_override("separation", 8)
	_win_drive_scroll.add_child(_win_drive_list)

	# --- Right Column: Folder / File List + UP ---
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 0.91
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)

	var list_hdr := HBoxContainer.new()
	list_hdr.add_theme_constant_override("separation", 6)
	right_col.add_child(list_hdr)

	_win_local_up_btn = Button.new()
	_bind_tr(_win_local_up_btn, "smb_up")
	_win_local_up_btn.icon = _make_folder_up_icon()
	_win_local_up_btn.add_theme_constant_override("h_separation", 6)
	_win_local_up_btn.add_theme_font_size_override("font_size", 16)
	_win_local_up_btn.custom_minimum_size = Vector2(84, 40)
	_win_local_up_btn.disabled = true
	_win_local_up_btn.pressed.connect(_win_local_go_up)
	list_hdr.add_child(_win_local_up_btn)

	list_hdr.add_child(_make_show_image_toggle())

	_local_search_btn = Button.new()
	_bind_tr(_local_search_btn, "fm_search")
	_local_search_btn.icon = _make_search_icon()
	_local_search_btn.add_theme_constant_override("h_separation", 6)
	_local_search_btn.add_theme_font_size_override("font_size", 16)
	_local_search_btn.custom_minimum_size = Vector2(96, 38)
	_local_search_btn.pressed.connect(func(): _open_search_overlay("local"))
	list_hdr.add_child(_local_search_btn)

	list_hdr.add_child(_make_sort_menu_btn())

	_local_modify_btn = Button.new()
	_local_modify_btn.text = _tr("fm_modify")
	_local_modify_btn.icon = _make_modify_icon()
	_local_modify_btn.add_theme_constant_override("h_separation", 6)
	_local_modify_btn.add_theme_font_size_override("font_size", 16)
	_local_modify_btn.toggle_mode = true
	_local_modify_btn.focus_mode = Control.FOCUS_NONE
	_local_modify_btn.custom_minimum_size = Vector2(98, 38)
	_local_modify_btn.toggled.connect(func(on: bool): _set_modify_mode("local", on))
	list_hdr.add_child(_local_modify_btn)

	_win_local_path_label = Label.new()
	_win_local_path_label.text = ""
	_win_local_path_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_win_local_path_label.clip_text = true
	_win_local_path_label.add_theme_font_size_override("font_size", 16)
	_win_local_path_label.add_theme_color_override("font_color", Color(0.55, 0.78, 0.98))
	list_hdr.add_child(_win_local_path_label)

	right_col.add_child(_build_modify_action_bar("local"))
	right_col.add_child(_build_clipboard_bar("local"))

	var file_panel := PanelContainer.new()
	file_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	file_panel.add_theme_stylebox_override("panel", box_style)
	right_col.add_child(file_panel)

	_lib_scroll = ScrollContainer.new()
	_lib_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lib_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lib_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_lib_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_lib_scroll.get_v_scroll_bar().value_changed.connect(_on_win_local_scroll_changed)
	file_panel.add_child(_lib_scroll)

	_file_list = VBoxContainer.new()
	_file_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_file_list.add_theme_constant_override("separation", 6)
	_lib_scroll.add_child(_file_list)

	return cols

func _load_win_local_state() -> void:
	_win_local_last_dir = ""
	_win_local_scroll_positions.clear()
	var cfg := ConfigFile.new()
	if cfg.load(WIN_LOCAL_BROWSER_PATH) != OK:
		return
	_win_local_last_dir = str(cfg.get_value("local", "last_dir", ""))
	var saved_scrolls = cfg.get_value("scroll_positions", "map", {})
	if saved_scrolls is Dictionary:
		for k in saved_scrolls.keys():
			_win_local_scroll_positions[str(k)] = int(saved_scrolls[k])

func _save_win_local_state() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("local", "last_dir", _win_local_last_dir)
	cfg.set_value("scroll_positions", "map", _win_local_scroll_positions)
	cfg.save(WIN_LOCAL_BROWSER_PATH)

func _current_win_local_key() -> String:
	return _win_local_cur_dir.strip_edges().replace("\\", "/").to_lower()

func _record_current_win_local_scroll(save_now: bool = false) -> void:
	if _win_local_restoring_scroll or _lib_scroll == null or _win_local_cur_dir.is_empty():
		return
	var key := _current_win_local_key()
	if key.is_empty():
		return
	_win_local_scroll_positions[key] = int(_lib_scroll.scroll_vertical)
	if save_now:
		_win_local_scroll_save_timer = -1.0
		_save_win_local_state()
	else:
		_win_local_scroll_save_timer = 0.6

func _on_win_local_scroll_changed(_val: float) -> void:
	if _win_local_restoring_scroll or not _win_local_loaded_this_session:
		return
	if _pages.size() <= 2 or not _pages[2].visible:
		return
	_record_current_win_local_scroll(false)

func _schedule_win_local_scroll_restore(target_scroll: int) -> void:
	_win_local_target_scroll = maxi(0, target_scroll)
	_win_local_restoring_scroll = true
	_win_local_scroll_restore_frames = 3
	if _lib_scroll:
		_lib_scroll.scroll_vertical = _win_local_target_scroll

func _refresh_win_drive_list() -> void:
	if not _is_windows_local_browser or _win_drive_list == null:
		return
	if controller:
		_win_local_drives = controller.get_local_drives()
	for child in _win_drive_list.get_children():
		child.queue_free()
	var active_prefix := _win_local_cur_dir.left(3).to_lower()
	for entry in _win_local_drives:
		var dname: String = str(entry.get("name", ""))
		var dpath: String = str(entry.get("path", ""))
		var b := Button.new()
		b.theme_type_variation = &"BrowserRow"
		b.text = dname
		b.icon = _make_hdd_icon()
		b.add_theme_constant_override("h_separation", 8)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 48)
		b.toggle_mode = true
		b.button_pressed = (not active_prefix.is_empty() and dpath.to_lower() == active_prefix)
		b.pressed.connect(func():
			_record_current_win_local_scroll(true)
			_win_open_local_dir(dpath, true)
		)
		_win_drive_list.add_child(b)

func _restore_win_local_on_enter() -> void:
	if controller == null:
		return
	if _is_windows_local_browser:
		if _win_local_drives.is_empty():
			_refresh_win_drive_list()
		if not _win_local_loaded_this_session:
			var start_dir := _win_local_last_dir
			if start_dir.is_empty() or not DirAccess.dir_exists_absolute(start_dir):
				if not _win_local_drives.is_empty():
					start_dir = str(_win_local_drives[0].get("path", ""))
			if not start_dir.is_empty():
				_win_open_local_dir(start_dir, true)
		else:
			var saved_scroll := int(_win_local_scroll_positions.get(_current_win_local_key(), 0))
			_schedule_win_local_scroll_restore(saved_scroll)
	else:
		if controller:
			var vols := controller.get_android_storage_volumes()
			if not vols.is_empty():
				_on_android_usb_volumes_changed(vols)
		if not _win_local_loaded_this_session:
			var start_dir := _win_local_last_dir
			if start_dir.begins_with("usb://"):
				start_dir = ""
			_win_open_local_dir(start_dir, true)
		else:
			var saved_scroll := int(_win_local_scroll_positions.get(_current_win_local_key(), 0))
			_schedule_win_local_scroll_restore(saved_scroll)

func _on_android_usb_volumes_changed(volumes: Array) -> void:
	if _is_windows_local_browser:
		return
	_android_storage_volumes = volumes.duplicate()
	_render_android_storage_sidebar()
	# If currently browsing a usb:// volume that was unplugged or ejected, smoothly return to Internal Storage
	if _win_local_cur_dir.begins_with("usb://"):
		var still_present := false
		for v in _android_storage_volumes:
			if v is Dictionary:
				var rp := str(v.get("root_path", ""))
				if not rp.is_empty() and (_win_local_cur_dir == rp or _win_local_cur_dir.begins_with(rp + "/")):
					still_present = true
					break
		if not still_present:
			_win_open_local_dir("", false)

func _render_android_storage_sidebar() -> void:
	if _android_storage_col == null or _android_storage_list == null:
		return
	var usb_count := 0
	for v in _android_storage_volumes:
		if v is Dictionary and bool(v.get("is_usb", false)):
			usb_count += 1
	_android_storage_col.visible = (usb_count > 0)
	if _android_usb_btn:
		_android_usb_btn.modulate = Color(0.55, 1.0, 0.78) if usb_count > 0 else Color.WHITE
	for child in _android_storage_list.get_children():
		child.queue_free()
	if usb_count == 0:
		return

	var cur_lower := _win_local_cur_dir.to_lower()
	for v in _android_storage_volumes:
		if not (v is Dictionary):
			continue
		var d: Dictionary = v
		var vol_id := str(d.get("id", ""))
		var is_usb := bool(d.get("is_usb", false))
		var needs_perm := bool(d.get("needs_permission", false))
		var dev_id := int(d.get("device_id", 0))
		var root_path := str(d.get("root_path", ""))
		var fs_type := str(d.get("fs_type", ""))
		var raw_lbl := str(d.get("label", ""))
		var is_ro := bool(d.get("read_only", false))

		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 50)
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_constant_override("h_separation", 8)
		b.theme_type_variation = &"BrowserRow"
		b.icon = _make_usb_icon() if is_usb else _make_hdd_icon()
		if not is_usb:
			b.text = _tr("local_internal")
		elif needs_perm:
			b.text = "%s\n%s" % [raw_lbl, _tr("usb_grant_access")]
		else:
			b.text = "%s\n%s" % [raw_lbl, fs_type] if not fs_type.is_empty() else raw_lbl

		var rp_lower := root_path.to_lower()
		var is_active := false
		if not needs_perm and not rp_lower.is_empty():
			if not is_usb:
				is_active = (not cur_lower.begins_with("usb://")) and (cur_lower.is_empty() or cur_lower == rp_lower or cur_lower.begins_with(rp_lower + "/"))
			else:
				is_active = (cur_lower == rp_lower or cur_lower.begins_with(rp_lower + "/"))
		b.toggle_mode = not needs_perm
		if not needs_perm:
			b.button_pressed = is_active

		if needs_perm:
			b.pressed.connect(func():
				if controller:
					controller.request_usb_permission(dev_id)
			)
		else:
			b.pressed.connect(func():
				_record_current_win_local_scroll(true)
				_win_open_local_dir(root_path, true)
			)
		_android_storage_list.add_child(b)

		# Safe Eject button for user-space mounted USB OTG volumes
		if is_usb and (not needs_perm) and is_ro and root_path.begins_with("usb://"):
			var ej := Button.new()
			ej.text = "⏏ " + _tr("usb_eject")
			ej.custom_minimum_size = Vector2(0, 32)
			ej.add_theme_font_size_override("font_size", 14)
			ej.pressed.connect(func():
				if controller:
					controller.eject_usb_volume(vol_id)
			)
			_android_storage_list.add_child(ej)

func _win_open_local_dir(dir_path: String, restore_scroll: bool = false) -> void:
	if controller == null:
		return
	if _is_windows_local_browser and dir_path.is_empty():
		return
	_win_local_restore_scroll_on_load = restore_scroll
	controller.list_local_dir(dir_path)

func _win_local_go_up() -> void:
	if _win_local_parent_dir.is_empty():
		return
	_record_current_win_local_scroll(true)
	_win_open_local_dir(_win_local_parent_dir, true)

func _on_win_local_dir_received(result: Dictionary) -> void:
	if _file_list == null or _lib_scroll == null:
		return
	_win_local_restoring_scroll = true
	for child in _file_list.get_children():
		_file_list.remove_child(child)
		child.queue_free()
	_lib_scroll.scroll_vertical = 0

	if not bool(result.get("ok", false)):
		_win_local_has_items = false
		_win_local_last_items = []
		_win_local_restoring_scroll = false
		_win_local_restore_scroll_on_load = false
		var err_lbl := Label.new()
		err_lbl.text = "Error: " + str(result.get("error", "Cannot open folder"))
		err_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		err_lbl.add_theme_color_override("font_color", Color(1.0, 0.55, 0.52))
		_file_list.add_child(err_lbl)
		return

	_win_local_cur_dir = str(result.get("dir", ""))
	_win_local_parent_dir = str(result.get("parent", ""))
	_local_dir_read_only = bool(result.get("read_only", false))
	_win_local_loaded_this_session = true
	if not _win_local_cur_dir.begins_with("usb://"):
		_win_local_last_dir = _win_local_cur_dir
		_save_win_local_state()

	if _win_local_path_label:
		_win_local_path_label.text = str(result.get("display_dir", _win_local_cur_dir))
	if _win_local_up_btn:
		_win_local_up_btn.disabled = _win_local_parent_dir.is_empty()
	if _local_modify_btn:
		if _local_dir_read_only and _local_modify_mode:
			_set_modify_mode("local", false)
		_local_modify_btn.disabled = _local_dir_read_only
	if _is_windows_local_browser:
		_refresh_win_drive_list()
	else:
		_render_android_storage_sidebar()
	_local_selected.clear()
	_refresh_modify_ui("local")

	var items: Array = result.get("items", [])
	_win_local_last_items = items.duplicate()
	_win_local_has_items = true
	var restore_target := 0
	if _win_local_restore_scroll_on_load:
		restore_target = int(_win_local_scroll_positions.get(_current_win_local_key(), 0))
	_win_local_restore_scroll_on_load = false
	_render_win_local_file_list(_win_local_last_items, restore_target)

func _render_win_local_file_list(items: Array, restore_target: int) -> void:
	if _file_list == null or _lib_scroll == null:
		return
	_win_local_restoring_scroll = true
	for child in _file_list.get_children():
		_file_list.remove_child(child)
		child.queue_free()
	_lib_scroll.scroll_vertical = 0

	var win_video_entries: Array[Dictionary] = []
	var cur_dir_snap := _win_local_cur_dir
	var sorted_items := _sort_file_list_items(items)
	var added_count := 0
	var search_hit_ctrl: Control = null
	for item in sorted_items:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var item_name: String = str(d.get("name", ""))
		var item_path: String = str(d.get("path", ""))
		var item_uri: String = str(d.get("uri", item_path))
		var item_file_path: String = str(d.get("file_path", item_path))
		var item_folder: String = str(d.get("folder", cur_dir_snap))
		var is_dir: bool = bool(d.get("is_dir", false))
		var size_bytes: int = int(d.get("size", 0))
		var is_img := (not is_dir) and (bool(d.get("is_image", false)) or PlayerController.is_image_path(item_name))
		if is_img and not _show_images:
			continue

		var row_btn := Button.new()
		row_btn.theme_type_variation = &"BrowserRow"
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.clip_text = true
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.custom_minimum_size = Vector2(0, 50)

		var target_p := item_file_path if not item_file_path.is_empty() else item_path
		var sel_key := _norm_match_key(target_p if not target_p.is_empty() else item_uri)
		var sel_desc := {
			"name": item_name,
			"path": item_path,
			"file_path": item_file_path,
			"uri": item_uri,
			"is_dir": is_dir,
		}
		var cb: CheckBox = null
		var row_host: Control = row_btn
		if _local_modify_mode and not sel_key.is_empty():
			var hbox := HBoxContainer.new()
			hbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hbox.add_theme_constant_override("separation", 0)
			cb = CheckBox.new()
			cb.theme_type_variation = &"LocalFileCheck"
			cb.focus_mode = Control.FOCUS_NONE
			cb.custom_minimum_size = Vector2(44, 50)
			cb.button_pressed = _local_selected.has(sel_key)
			cb.toggled.connect(func(checked: bool):
				if checked:
					_local_selected[sel_key] = sel_desc
				else:
					_local_selected.erase(sel_key)
				_refresh_modify_ui("local")
			)
			hbox.add_child(cb)
			hbox.add_child(row_btn)
			row_host = hbox

		if is_dir:
			row_btn.text = "📁  %s" % item_name
			row_btn.pressed.connect(func():
				_clear_search_highlight()
				_record_current_win_local_scroll(true)
				_win_open_local_dir(item_path, false)
			)
		else:
			var vid_idx := win_video_entries.size()
			win_video_entries.append({
				"source": "local",
				"uri": item_uri,
				"name": item_name,
				"file_path": item_file_path,
				"folder": item_folder,
			})
			var size_str := _format_file_size(size_bytes)
			row_btn.text = "%s  %s  (%s)" % ["🖼️" if is_img else "🎬", item_name, size_str]
			var has_sub := (not is_img) and bool(d.get("has_sub", false))
			row_btn.set_meta("has_sub_badge", has_sub)
			if has_sub:
				_attach_subtitle_badge(row_btn)
			if not is_img:
				var media_p := item_file_path if not item_file_path.is_empty() else item_uri
				row_btn.set_meta("media_key", "local:" + media_p.strip_edges())
				_apply_last_played_highlight(row_btn)
			if _apply_search_match_highlight(row_btn, "local", [item_file_path, item_path, item_uri, item_name]):
				search_hit_ctrl = row_host
			if cb != null:
				row_btn.pressed.connect(func():
					cb.button_pressed = not cb.button_pressed
				)
			else:
				row_btn.pressed.connect(func():
					_record_current_win_local_scroll(true)
					if controller:
						controller.set_folder_playlist(win_video_entries, vid_idx)
						controller.load_local_video(item_uri, item_name, item_file_path, item_folder)
						_select_tab(0)
				)
		_file_list.add_child(row_host)
		added_count += 1

	_refresh_modify_ui("local")
	if added_count == 0:
		_win_local_restoring_scroll = false
		var empty := Label.new()
		empty.text = _tr("local_empty_folder")
		empty.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
		_file_list.add_child(empty)
		return

	if search_hit_ctrl != null:
		_win_local_restoring_scroll = false
		_win_local_scroll_restore_frames = 0
		_schedule_search_scroll(_lib_scroll, search_hit_ctrl)
	else:
		_schedule_win_local_scroll_restore(restore_target)

func _build_stream_page(parent: Control) -> Control:
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)

	var url_row := HBoxContainer.new()
	url_row.add_theme_constant_override("separation", 10)
	page.add_child(url_row)

	_url_input = LineEdit.new()
	_url_input.placeholder_text = "https://example.com/video.mp4  or  stream.m3u8  or  manifest.mpd"
	_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_url_input.custom_minimum_size = Vector2(0, 50)
	_url_input.focus_entered.connect(_open_url_keyboard)
	_url_input.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_open_url_keyboard()
	)
	url_row.add_child(_url_input)

	_history_btn = Button.new()
	_history_btn.toggle_mode = true
	_history_btn.custom_minimum_size = Vector2(145, 50)
	_history_btn.toggled.connect(func(open: bool):
		if open:
			_close_url_keyboard()
		_refresh_history_ui()
		_history_panel.visible = open
	)
	url_row.add_child(_history_btn)

	var play_url_btn := Button.new()
	_bind_tr(play_url_btn, "stream_play_url")
	play_url_btn.custom_minimum_size = Vector2(130, 50)
	play_url_btn.pressed.connect(func():
		var u := _url_input.text.strip_edges()
		if not u.is_empty():
			_record_url_history(u)
			_close_history_dropdown()
			_close_url_keyboard()
			if controller:
				controller.load_video(u, u.get_file())
				_select_tab(0)
	)
	url_row.add_child(play_url_btn)

	var clear_btn := Button.new()
	_bind_tr(clear_btn, "clear")
	clear_btn.custom_minimum_size = Vector2(85, 50)
	clear_btn.pressed.connect(func():
		_url_input.text = ""
		_close_history_dropdown()
		_close_url_keyboard()
	)
	url_row.add_child(clear_btn)

	# Stack below address bar so both the History dropdown and floating soft keyboard overlay cleanly.
	var body_stack := Control.new()
	body_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body_stack)

	var hint_lbl := Label.new()
	_bind_tr(hint_lbl, "stream_hint")
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
	hint_lbl.position = Vector2(4, 10)
	hint_lbl.size = Vector2(960, 48)
	body_stack.add_child(hint_lbl)

	# Floating soft keyboard overlay matching the Network tab
	_url_kb_panel = PanelContainer.new()
	_url_kb_panel.visible = false
	_url_kb_panel.anchor_left = 0.0
	_url_kb_panel.anchor_right = 1.0
	_url_kb_panel.anchor_top = 1.0
	_url_kb_panel.anchor_bottom = 1.0
	_url_kb_panel.offset_top = -352.0
	var url_kb_style := StyleBoxFlat.new()
	url_kb_style.bg_color = Color(0.07, 0.10, 0.15, 0.98)
	url_kb_style.corner_radius_top_left = 14
	url_kb_style.corner_radius_top_right = 14
	url_kb_style.corner_radius_bottom_left = 14
	url_kb_style.corner_radius_bottom_right = 14
	url_kb_style.border_width_top = 2
	url_kb_style.border_width_bottom = 2
	url_kb_style.border_width_left = 2
	url_kb_style.border_width_right = 2
	url_kb_style.border_color = Color(0.35, 0.72, 1.0, 0.85)
	url_kb_style.content_margin_left = 12
	url_kb_style.content_margin_right = 12
	url_kb_style.content_margin_top = 10
	url_kb_style.content_margin_bottom = 10
	_url_kb_panel.add_theme_stylebox_override("panel", url_kb_style)
	body_stack.add_child(_url_kb_panel)

	var url_kb_vbox := VBoxContainer.new()
	url_kb_vbox.add_theme_constant_override("separation", 6)
	_url_kb_panel.add_child(url_kb_vbox)

	var url_kb_hdr := HBoxContainer.new()
	url_kb_hdr.add_theme_constant_override("separation", 10)
	url_kb_vbox.add_child(url_kb_hdr)

	_url_kb_title_label = Label.new()
	_bind_tr(_url_kb_title_label, "editing_stream_url")
	_url_kb_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_url_kb_title_label.add_theme_font_size_override("font_size", 16)
	_url_kb_title_label.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0))
	url_kb_hdr.add_child(_url_kb_title_label)

	var close_url_kb_btn := Button.new()
	_bind_tr(close_url_kb_btn, "close")
	close_url_kb_btn.focus_mode = Control.FOCUS_NONE
	close_url_kb_btn.custom_minimum_size = Vector2(110, 38)
	close_url_kb_btn.pressed.connect(_close_url_keyboard)
	url_kb_hdr.add_child(close_url_kb_btn)

	# Quick URL prefix / preset buttons inside the floating keyboard
	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	url_kb_vbox.add_child(preset_row)

	for prefix in ["https://", "http://", "192.168.", ".mp4", ".m3u8", ".mpd"]:
		var pb := Button.new()
		pb.text = prefix
		pb.focus_mode = Control.FOCUS_NONE
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 42)
		pb.pressed.connect(func():
			_url_input.grab_focus()
			_url_input.insert_text_at_caret(prefix)
		)
		preset_row.add_child(pb)

	# On-screen VR keyboard for standalone URL typing
	var rows := [
		["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "_"],
		["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "/", ":"],
		["a", "s", "d", "f", "g", "h", "j", "k", "l", ".", "?", "="],
		["SHIFT", "z", "x", "c", "v", "b", "n", "m", "&", "%", "⌫"]
	]
	for r in rows:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		url_kb_vbox.add_child(hbox)
		for key_label in r:
			var kb := Button.new()
			kb.text = key_label
			kb.focus_mode = Control.FOCUS_NONE
			kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kb.custom_minimum_size = Vector2(0, 48)
			if key_label == "SHIFT":
				kb.toggle_mode = true
				kb.toggled.connect(func(on: bool):
					_shift_on = on
					for lb in _kb_letter_btns:
						lb.text = lb.text.to_upper() if on else lb.text.to_lower()
				)
			elif key_label == "⌫":
				kb.pressed.connect(_delete_url_char_left_of_caret)
			else:
				if key_label.length() == 1 and key_label >= "a" and key_label <= "z":
					_kb_letter_btns.append(kb)
				kb.pressed.connect(func():
					var ch: String = kb.text
					_url_input.grab_focus()
					_url_input.insert_text_at_caret(ch)
				)
			hbox.add_child(kb)

	# Dropdown overlay for the last 5 Stream URLs
	_history_panel = PanelContainer.new()
	_history_panel.visible = false
	_history_panel.anchor_left = 0.0
	_history_panel.anchor_right = 1.0
	_history_panel.anchor_top = 0.0
	_history_panel.anchor_bottom = 0.0
	_history_panel.offset_bottom = 320.0
	var hp_style := StyleBoxFlat.new()
	hp_style.bg_color = Color(0.08, 0.11, 0.17, 0.98)
	hp_style.corner_radius_top_left = 12
	hp_style.corner_radius_top_right = 12
	hp_style.corner_radius_bottom_left = 12
	hp_style.corner_radius_bottom_right = 12
	hp_style.border_width_top = 2
	hp_style.border_width_bottom = 2
	hp_style.border_width_left = 2
	hp_style.border_width_right = 2
	hp_style.border_color = Color(0.35, 0.72, 1.0, 0.85)
	hp_style.content_margin_left = 14
	hp_style.content_margin_right = 14
	hp_style.content_margin_top = 12
	hp_style.content_margin_bottom = 12
	_history_panel.add_theme_stylebox_override("panel", hp_style)
	body_stack.add_child(_history_panel)

	var hp_vbox := VBoxContainer.new()
	hp_vbox.add_theme_constant_override("separation", 8)
	_history_panel.add_child(hp_vbox)

	var hp_header := HBoxContainer.new()
	hp_vbox.add_child(hp_header)

	var hp_title := Label.new()
	_bind_tr(hp_title, "stream_recent_title")
	hp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hp_title.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0))
	hp_header.add_child(hp_title)

	var clear_hist_btn := Button.new()
	_bind_tr(clear_hist_btn, "stream_clear_history")
	clear_hist_btn.pressed.connect(func():
		_url_history.clear()
		_save_url_history()
		_refresh_history_ui()
	)
	hp_header.add_child(clear_hist_btn)

	_history_list = VBoxContainer.new()
	_history_list.add_theme_constant_override("separation", 6)
	hp_vbox.add_child(_history_list)

	_refresh_history_ui()

	return page

func _build_jellyfin_page(parent: Control) -> Control:
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)

	# Single connection row: Server URL + User + Password + Connect/Disconnect
	var conn_row := HBoxContainer.new()
	conn_row.add_theme_constant_override("separation", 8)
	page.add_child(conn_row)

	var srv_lbl := Label.new()
	_bind_tr(srv_lbl, "jf_server_lbl")
	srv_lbl.add_theme_font_size_override("font_size", 17)
	conn_row.add_child(srv_lbl)

	_jf_server_input = LineEdit.new()
	_jf_server_input.placeholder_text = "http://192.168.1.100:8096"
	_jf_server_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jf_server_input.size_flags_stretch_ratio = 2.0
	_jf_server_input.custom_minimum_size = Vector2(220, 44)
	_jf_server_input.focus_entered.connect(func(): _open_jf_keyboard(_jf_server_input, "jf_server_lbl"))
	_jf_server_input.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_open_jf_keyboard(_jf_server_input, "jf_server_lbl")
	)
	conn_row.add_child(_jf_server_input)

	var usr_lbl := Label.new()
	_bind_tr(usr_lbl, "jf_user_lbl")
	usr_lbl.add_theme_font_size_override("font_size", 17)
	conn_row.add_child(usr_lbl)

	_jf_user_input = LineEdit.new()
	_jf_user_input.placeholder_text = "admin"
	_jf_user_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jf_user_input.size_flags_stretch_ratio = 0.85
	_jf_user_input.custom_minimum_size = Vector2(110, 44)
	_jf_user_input.focus_entered.connect(func(): _open_jf_keyboard(_jf_user_input, "jf_user_lbl"))
	_jf_user_input.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_open_jf_keyboard(_jf_user_input, "jf_user_lbl")
	)
	conn_row.add_child(_jf_user_input)

	var pass_lbl := Label.new()
	_bind_tr(pass_lbl, "jf_pass_lbl")
	pass_lbl.add_theme_font_size_override("font_size", 17)
	conn_row.add_child(pass_lbl)

	_jf_pass_input = LineEdit.new()
	_jf_pass_input.secret = true
	_jf_pass_input.placeholder_text = _tr("smb_optional")
	_jf_pass_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jf_pass_input.size_flags_stretch_ratio = 0.85
	_jf_pass_input.custom_minimum_size = Vector2(110, 44)
	_jf_pass_input.focus_entered.connect(func(): _open_jf_keyboard(_jf_pass_input, "jf_pass_lbl"))
	_jf_pass_input.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_open_jf_keyboard(_jf_pass_input, "jf_pass_lbl")
	)
	conn_row.add_child(_jf_pass_input)

	_jf_connect_btn = Button.new()
	_jf_connect_btn.text = _tr("jf_connect")
	_jf_connect_btn.focus_mode = Control.FOCUS_NONE
	_jf_connect_btn.custom_minimum_size = Vector2(126, 44)
	_jf_connect_btn.pressed.connect(func():
		_close_jf_keyboard()
		if controller == null:
			return
		if _jf_connected:
			controller.jellyfin_disconnect()
		else:
			var auto_on := _jf_auto_btn.button_pressed if _jf_auto_btn else true
			controller.jellyfin_connect(_jf_server_input.text, _jf_user_input.text, _jf_pass_input.text, auto_on)
	)
	conn_row.add_child(_jf_connect_btn)

	# Status + Auto-Connect row
	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 10)
	page.add_child(status_row)

	_jf_status_dot = ColorRect.new()
	_jf_status_dot.custom_minimum_size = Vector2(14, 14)
	_jf_status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_jf_status_dot.color = Color(0.55, 0.62, 0.72, 1.0)
	status_row.add_child(_jf_status_dot)

	_jf_status_label = Label.new()
	_jf_status_label.text = _tr("jf_status_disconnected")
	_jf_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jf_status_label.clip_text = true
	_jf_status_label.add_theme_font_size_override("font_size", 17)
	_jf_status_label.add_theme_color_override("font_color", Color(0.75, 0.83, 0.94))
	status_row.add_child(_jf_status_label)

	_jf_auto_btn = Button.new()
	_bind_tr(_jf_auto_btn, "jf_auto_connect")
	_jf_auto_btn.toggle_mode = true
	_jf_auto_btn.button_pressed = true
	_jf_auto_btn.focus_mode = Control.FOCUS_NONE
	_jf_auto_btn.custom_minimum_size = Vector2(150, 40)
	_jf_auto_btn.add_theme_font_size_override("font_size", 17)
	_jf_auto_btn.toggled.connect(func(on: bool):
		if controller:
			controller.jellyfin_set_auto_connect(on)
	)
	status_row.add_child(_jf_auto_btn)

	# Body stack: Hint + Live Cast Activity card + floating VR Soft Keyboard
	var body_stack := Control.new()
	body_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body_stack)

	var body_vbox := VBoxContainer.new()
	body_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_vbox.add_theme_constant_override("separation", 10)
	body_stack.add_child(body_vbox)

	var hint_lbl := Label.new()
	_bind_tr(hint_lbl, "jf_hint")
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.add_theme_font_size_override("font_size", 16)
	hint_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.88))
	body_vbox.add_child(hint_lbl)

	var act_panel := PanelContainer.new()
	act_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var act_style := _browser_surface(Color(0.068, 0.095, 0.145), 14)
	act_panel.add_theme_stylebox_override("panel", act_style)
	body_vbox.add_child(act_panel)

	var act_vbox := VBoxContainer.new()
	act_vbox.add_theme_constant_override("separation", 6)
	act_panel.add_child(act_vbox)

	var act_title := Label.new()
	_bind_tr(act_title, "jf_activity_title")
	act_title.add_theme_font_size_override("font_size", 16)
	act_title.add_theme_color_override("font_color", Color(0.48, 0.80, 1.0))
	act_vbox.add_child(act_title)

	_jf_activity_scroll = ScrollContainer.new()
	_jf_activity_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	act_vbox.add_child(_jf_activity_scroll)

	_jf_activity_list = VBoxContainer.new()
	_jf_activity_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jf_activity_list.add_theme_constant_override("separation", 4)
	_jf_activity_scroll.add_child(_jf_activity_list)

	_jf_activity_empty = Label.new()
	_bind_tr(_jf_activity_empty, "jf_waiting_cast")
	_jf_activity_empty.add_theme_font_size_override("font_size", 16)
	_jf_activity_empty.add_theme_color_override("font_color", Color(0.58, 0.68, 0.80))
	_jf_activity_list.add_child(_jf_activity_empty)

	# Floating soft keyboard overlay for Jellyfin inputs
	_jf_kb_panel = PanelContainer.new()
	_jf_kb_panel.visible = false
	_jf_kb_panel.anchor_left = 0.0
	_jf_kb_panel.anchor_right = 1.0
	_jf_kb_panel.anchor_top = 1.0
	_jf_kb_panel.anchor_bottom = 1.0
	_jf_kb_panel.offset_top = -340.0
	var jf_kb_style := StyleBoxFlat.new()
	jf_kb_style.bg_color = Color(0.07, 0.10, 0.15, 0.98)
	jf_kb_style.corner_radius_top_left = 14
	jf_kb_style.corner_radius_top_right = 14
	jf_kb_style.corner_radius_bottom_left = 14
	jf_kb_style.corner_radius_bottom_right = 14
	jf_kb_style.border_width_top = 2
	jf_kb_style.border_width_bottom = 2
	jf_kb_style.border_width_left = 2
	jf_kb_style.border_width_right = 2
	jf_kb_style.border_color = Color(0.35, 0.72, 1.0, 0.85)
	jf_kb_style.content_margin_left = 12
	jf_kb_style.content_margin_right = 12
	jf_kb_style.content_margin_top = 10
	jf_kb_style.content_margin_bottom = 10
	_jf_kb_panel.add_theme_stylebox_override("panel", jf_kb_style)
	body_stack.add_child(_jf_kb_panel)

	var jf_kb_vbox := VBoxContainer.new()
	jf_kb_vbox.add_theme_constant_override("separation", 6)
	_jf_kb_panel.add_child(jf_kb_vbox)

	var jf_kb_hdr := HBoxContainer.new()
	jf_kb_hdr.add_theme_constant_override("separation", 10)
	jf_kb_vbox.add_child(jf_kb_hdr)

	_jf_kb_title_label = Label.new()
	_jf_kb_title_label.text = _tr("editing_fmt", [_tr("jf_server_lbl").trim_suffix(":")])
	_jf_kb_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_jf_kb_title_label.add_theme_font_size_override("font_size", 16)
	_jf_kb_title_label.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0))
	jf_kb_hdr.add_child(_jf_kb_title_label)

	var close_jf_kb_btn := Button.new()
	_bind_tr(close_jf_kb_btn, "close")
	close_jf_kb_btn.focus_mode = Control.FOCUS_NONE
	close_jf_kb_btn.custom_minimum_size = Vector2(110, 36)
	close_jf_kb_btn.pressed.connect(_close_jf_keyboard)
	jf_kb_hdr.add_child(close_jf_kb_btn)

	var jf_presets := HBoxContainer.new()
	jf_presets.add_theme_constant_override("separation", 8)
	jf_kb_vbox.add_child(jf_presets)

	for prefix in ["http://", "https://", "192.168.", ":8096", ".local"]:
		var pb := Button.new()
		pb.text = prefix
		pb.focus_mode = Control.FOCUS_NONE
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 40)
		pb.pressed.connect(func():
			if _jf_active_input:
				_jf_active_input.grab_focus()
				_jf_active_input.insert_text_at_caret(prefix)
		)
		jf_presets.add_child(pb)

	var jf_rows := [
		["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "_"],
		["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "/", ":"],
		["a", "s", "d", "f", "g", "h", "j", "k", "l", ".", "@", "!"],
		["SHIFT", "z", "x", "c", "v", "b", "n", "m", "#", "$", "⌫"]
	]
	for r in jf_rows:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		jf_kb_vbox.add_child(hbox)
		for key_label in r:
			var kb := Button.new()
			kb.text = key_label
			kb.focus_mode = Control.FOCUS_NONE
			kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kb.custom_minimum_size = Vector2(0, 44)
			if key_label == "SHIFT":
				kb.toggle_mode = true
				kb.toggled.connect(func(on: bool):
					for lb in _jf_kb_letter_btns:
						lb.text = lb.text.to_upper() if on else lb.text.to_lower()
				)
			elif key_label == "⌫":
				kb.pressed.connect(func():
					if _jf_active_input:
						_delete_char_left_of_caret(_jf_active_input)
				)
			else:
				if key_label.length() == 1 and key_label >= "a" and key_label <= "z":
					_jf_kb_letter_btns.append(kb)
				kb.pressed.connect(func():
					if _jf_active_input:
						_jf_active_input.grab_focus()
						_jf_active_input.insert_text_at_caret(kb.text)
				)
			hbox.add_child(kb)

	return page

func _open_jf_keyboard(target: LineEdit, label_key: String) -> void:
	_jf_active_input = target
	_jf_kb_active_key = label_key
	if _jf_kb_title_label:
		_jf_kb_title_label.text = _tr("editing_fmt", [_tr(label_key).trim_suffix(":")])
	if _jf_kb_panel:
		_jf_kb_panel.visible = true

func _close_jf_keyboard() -> void:
	if _jf_kb_panel:
		_jf_kb_panel.visible = false

func _on_jellyfin_state_changed(connected: bool, status_text: String) -> void:
	_jf_connected = connected
	_jf_has_custom_status = true
	if _jf_status_dot:
		_jf_status_dot.color = Color(0.32, 0.92, 0.56, 1.0) if connected else Color(0.92, 0.55, 0.35, 1.0)
	if _jf_status_label:
		_jf_status_label.text = status_text
		_jf_status_label.add_theme_color_override(
			"font_color",
			Color(0.55, 0.95, 0.72) if connected else Color(0.95, 0.72, 0.55)
		)
	if _jf_connect_btn:
		_jf_connect_btn.text = _tr("jf_disconnect") if connected else _tr("jf_connect")

func _on_jellyfin_activity(msg: String) -> void:
	if _jf_activity_list == null:
		return
	if _jf_activity_empty and _jf_activity_empty.visible:
		_jf_activity_empty.visible = false
	var t := Time.get_time_dict_from_system()
	var line := Label.new()
	line.text = "[%02d:%02d:%02d]  %s" % [int(t["hour"]), int(t["minute"]), int(t["second"]), msg]
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 16)
	line.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	_jf_activity_list.add_child(line)
	_jf_activity_list.move_child(line, 0)
	while _jf_activity_list.get_child_count() > 25:
		var last := _jf_activity_list.get_child(_jf_activity_list.get_child_count() - 1)
		if last != _jf_activity_empty:
			_jf_activity_list.remove_child(last)
			last.queue_free()
		else:
			break

func _on_jellyfin_cast_started() -> void:
	if controller and controller.is_webview_open():
		controller.set_webview_open(false)
	_close_jf_keyboard()
	_select_tab(0)

func _build_emby_page(parent: Control) -> Control:
	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 10)
	parent.add_child(page)

	var conn_row := HBoxContainer.new()
	conn_row.add_theme_constant_override("separation", 8)
	page.add_child(conn_row)

	var srv_lbl := Label.new()
	_bind_tr(srv_lbl, "jf_server_lbl")
	srv_lbl.add_theme_font_size_override("font_size", 17)
	conn_row.add_child(srv_lbl)

	_emby_server_input = LineEdit.new()
	_emby_server_input.placeholder_text = "http://192.168.1.100:8096"
	_emby_server_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_emby_server_input.size_flags_stretch_ratio = 2.0
	_emby_server_input.custom_minimum_size = Vector2(220, 44)
	_emby_server_input.focus_entered.connect(func(): _open_emby_keyboard(_emby_server_input, "jf_server_lbl"))
	_emby_server_input.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_open_emby_keyboard(_emby_server_input, "jf_server_lbl")
	)
	conn_row.add_child(_emby_server_input)

	var usr_lbl := Label.new()
	_bind_tr(usr_lbl, "jf_user_lbl")
	usr_lbl.add_theme_font_size_override("font_size", 17)
	conn_row.add_child(usr_lbl)

	_emby_user_input = LineEdit.new()
	_emby_user_input.placeholder_text = "admin"
	_emby_user_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_emby_user_input.size_flags_stretch_ratio = 0.85
	_emby_user_input.custom_minimum_size = Vector2(110, 44)
	_emby_user_input.focus_entered.connect(func(): _open_emby_keyboard(_emby_user_input, "jf_user_lbl"))
	_emby_user_input.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_open_emby_keyboard(_emby_user_input, "jf_user_lbl")
	)
	conn_row.add_child(_emby_user_input)

	var pass_lbl := Label.new()
	_bind_tr(pass_lbl, "jf_pass_lbl")
	pass_lbl.add_theme_font_size_override("font_size", 17)
	conn_row.add_child(pass_lbl)

	_emby_pass_input = LineEdit.new()
	_emby_pass_input.secret = true
	_emby_pass_input.placeholder_text = _tr("smb_optional")
	_emby_pass_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_emby_pass_input.size_flags_stretch_ratio = 0.85
	_emby_pass_input.custom_minimum_size = Vector2(110, 44)
	_emby_pass_input.focus_entered.connect(func(): _open_emby_keyboard(_emby_pass_input, "jf_pass_lbl"))
	_emby_pass_input.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_open_emby_keyboard(_emby_pass_input, "jf_pass_lbl")
	)
	conn_row.add_child(_emby_pass_input)

	_emby_connect_btn = Button.new()
	_emby_connect_btn.text = _tr("jf_connect")
	_emby_connect_btn.focus_mode = Control.FOCUS_NONE
	_emby_connect_btn.custom_minimum_size = Vector2(126, 44)
	_emby_connect_btn.pressed.connect(func():
		_close_emby_keyboard()
		if controller == null:
			return
		if _emby_connected:
			controller.emby_disconnect()
		else:
			var auto_on := _emby_auto_btn.button_pressed if _emby_auto_btn else true
			controller.emby_connect(_emby_server_input.text, _emby_user_input.text, _emby_pass_input.text, auto_on)
	)
	conn_row.add_child(_emby_connect_btn)

	var status_row := HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 10)
	page.add_child(status_row)

	_emby_status_dot = ColorRect.new()
	_emby_status_dot.custom_minimum_size = Vector2(14, 14)
	_emby_status_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_emby_status_dot.color = Color(0.55, 0.62, 0.72, 1.0)
	status_row.add_child(_emby_status_dot)

	_emby_status_label = Label.new()
	_emby_status_label.text = _tr("emby_status_disconnected")
	_emby_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_emby_status_label.clip_text = true
	_emby_status_label.add_theme_font_size_override("font_size", 17)
	_emby_status_label.add_theme_color_override("font_color", Color(0.75, 0.83, 0.94))
	status_row.add_child(_emby_status_label)

	_emby_auto_btn = Button.new()
	_bind_tr(_emby_auto_btn, "jf_auto_connect")
	_emby_auto_btn.toggle_mode = true
	_emby_auto_btn.button_pressed = true
	_emby_auto_btn.focus_mode = Control.FOCUS_NONE
	_emby_auto_btn.custom_minimum_size = Vector2(150, 40)
	_emby_auto_btn.add_theme_font_size_override("font_size", 17)
	_emby_auto_btn.toggled.connect(func(on: bool):
		if controller:
			controller.emby_set_auto_connect(on)
	)
	status_row.add_child(_emby_auto_btn)

	var body_stack := Control.new()
	body_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(body_stack)

	var body_vbox := VBoxContainer.new()
	body_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_vbox.add_theme_constant_override("separation", 10)
	body_stack.add_child(body_vbox)

	var hint_lbl := Label.new()
	_bind_tr(hint_lbl, "emby_hint")
	hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_lbl.add_theme_font_size_override("font_size", 16)
	hint_lbl.add_theme_color_override("font_color", Color(0.62, 0.74, 0.88))
	body_vbox.add_child(hint_lbl)

	var act_panel := PanelContainer.new()
	act_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var act_style := _browser_surface(Color(0.068, 0.095, 0.145), 14)
	act_panel.add_theme_stylebox_override("panel", act_style)
	body_vbox.add_child(act_panel)

	var act_vbox := VBoxContainer.new()
	act_vbox.add_theme_constant_override("separation", 6)
	act_panel.add_child(act_vbox)

	var act_title := Label.new()
	_bind_tr(act_title, "jf_activity_title")
	act_title.add_theme_font_size_override("font_size", 16)
	act_title.add_theme_color_override("font_color", Color(0.48, 0.80, 1.0))
	act_vbox.add_child(act_title)

	_emby_activity_scroll = ScrollContainer.new()
	_emby_activity_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	act_vbox.add_child(_emby_activity_scroll)

	_emby_activity_list = VBoxContainer.new()
	_emby_activity_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_emby_activity_list.add_theme_constant_override("separation", 4)
	_emby_activity_scroll.add_child(_emby_activity_list)

	_emby_activity_empty = Label.new()
	_bind_tr(_emby_activity_empty, "emby_waiting_cast")
	_emby_activity_empty.add_theme_font_size_override("font_size", 16)
	_emby_activity_empty.add_theme_color_override("font_color", Color(0.58, 0.68, 0.80))
	_emby_activity_list.add_child(_emby_activity_empty)

	# Floating soft keyboard overlay for Emby inputs
	_emby_kb_panel = PanelContainer.new()
	_emby_kb_panel.visible = false
	_emby_kb_panel.anchor_left = 0.0
	_emby_kb_panel.anchor_right = 1.0
	_emby_kb_panel.anchor_top = 1.0
	_emby_kb_panel.anchor_bottom = 1.0
	_emby_kb_panel.offset_top = -340.0
	var emby_kb_style := StyleBoxFlat.new()
	emby_kb_style.bg_color = Color(0.07, 0.10, 0.15, 0.98)
	emby_kb_style.corner_radius_top_left = 14
	emby_kb_style.corner_radius_top_right = 14
	emby_kb_style.corner_radius_bottom_left = 14
	emby_kb_style.corner_radius_bottom_right = 14
	emby_kb_style.border_width_top = 2
	emby_kb_style.border_width_bottom = 2
	emby_kb_style.border_width_left = 2
	emby_kb_style.border_width_right = 2
	emby_kb_style.border_color = Color(0.35, 0.72, 1.0, 0.85)
	emby_kb_style.content_margin_left = 12
	emby_kb_style.content_margin_right = 12
	emby_kb_style.content_margin_top = 10
	emby_kb_style.content_margin_bottom = 10
	_emby_kb_panel.add_theme_stylebox_override("panel", emby_kb_style)
	body_stack.add_child(_emby_kb_panel)

	var emby_kb_vbox := VBoxContainer.new()
	emby_kb_vbox.add_theme_constant_override("separation", 6)
	_emby_kb_panel.add_child(emby_kb_vbox)

	var emby_kb_hdr := HBoxContainer.new()
	emby_kb_hdr.add_theme_constant_override("separation", 10)
	emby_kb_vbox.add_child(emby_kb_hdr)

	_emby_kb_title_label = Label.new()
	_emby_kb_title_label.text = _tr("editing_fmt", [_tr("jf_server_lbl").trim_suffix(":")])
	_emby_kb_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_emby_kb_title_label.add_theme_font_size_override("font_size", 16)
	_emby_kb_title_label.add_theme_color_override("font_color", Color(0.55, 0.82, 1.0))
	emby_kb_hdr.add_child(_emby_kb_title_label)

	var close_emby_kb_btn := Button.new()
	_bind_tr(close_emby_kb_btn, "close")
	close_emby_kb_btn.focus_mode = Control.FOCUS_NONE
	close_emby_kb_btn.custom_minimum_size = Vector2(110, 36)
	close_emby_kb_btn.pressed.connect(_close_emby_keyboard)
	emby_kb_hdr.add_child(close_emby_kb_btn)

	var emby_presets := HBoxContainer.new()
	emby_presets.add_theme_constant_override("separation", 8)
	emby_kb_vbox.add_child(emby_presets)

	for prefix in ["http://", "https://", "192.168.", ":8096", ".local"]:
		var pb := Button.new()
		pb.text = prefix
		pb.focus_mode = Control.FOCUS_NONE
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 40)
		pb.pressed.connect(func():
			if _emby_active_input:
				_emby_active_input.grab_focus()
				_emby_active_input.insert_text_at_caret(prefix)
		)
		emby_presets.add_child(pb)

	var emby_rows := [
		["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "_"],
		["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "/", ":"],
		["a", "s", "d", "f", "g", "h", "j", "k", "l", ".", "@", "!"],
		["SHIFT", "z", "x", "c", "v", "b", "n", "m", "#", "$", "⌫"]
	]
	for r in emby_rows:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		emby_kb_vbox.add_child(hbox)
		for key_label in r:
			var kb := Button.new()
			kb.text = key_label
			kb.focus_mode = Control.FOCUS_NONE
			kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kb.custom_minimum_size = Vector2(0, 44)
			if key_label == "SHIFT":
				kb.toggle_mode = true
				kb.toggled.connect(func(on: bool):
					for lb in _emby_kb_letter_btns:
						lb.text = lb.text.to_upper() if on else lb.text.to_lower()
				)
			elif key_label == "⌫":
				kb.pressed.connect(func():
					if _emby_active_input:
						_delete_char_left_of_caret(_emby_active_input)
				)
			else:
				if key_label.length() == 1 and key_label >= "a" and key_label <= "z":
					_emby_kb_letter_btns.append(kb)
				kb.pressed.connect(func():
					if _emby_active_input:
						_emby_active_input.grab_focus()
						_emby_active_input.insert_text_at_caret(kb.text)
				)
			hbox.add_child(kb)

	return page

func _open_emby_keyboard(target: LineEdit, label_key: String) -> void:
	_emby_active_input = target
	_emby_kb_active_key = label_key
	if _emby_kb_title_label:
		_emby_kb_title_label.text = _tr("editing_fmt", [_tr(label_key).trim_suffix(":")])
	if _emby_kb_panel:
		_emby_kb_panel.visible = true

func _close_emby_keyboard() -> void:
	if _emby_kb_panel:
		_emby_kb_panel.visible = false

func _on_emby_state_changed(connected: bool, status_text: String) -> void:
	_emby_connected = connected
	_emby_has_custom_status = true
	if _emby_status_dot:
		_emby_status_dot.color = Color(0.32, 0.92, 0.56, 1.0) if connected else Color(0.92, 0.55, 0.35, 1.0)
	if _emby_status_label:
		_emby_status_label.text = status_text
		_emby_status_label.add_theme_color_override(
			"font_color",
			Color(0.55, 0.95, 0.72) if connected else Color(0.95, 0.72, 0.55)
		)
	if _emby_connect_btn:
		_emby_connect_btn.text = _tr("jf_disconnect") if connected else _tr("jf_connect")

func _on_emby_activity(msg: String) -> void:
	if _emby_activity_list == null:
		return
	if _emby_activity_empty and _emby_activity_empty.visible:
		_emby_activity_empty.visible = false
	var t := Time.get_time_dict_from_system()
	var line := Label.new()
	line.text = "[%02d:%02d:%02d]  %s" % [int(t["hour"]), int(t["minute"]), int(t["second"]), msg]
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size", 16)
	line.add_theme_color_override("font_color", Color(0.84, 0.90, 0.98))
	_emby_activity_list.add_child(line)
	_emby_activity_list.move_child(line, 0)
	while _emby_activity_list.get_child_count() > 25:
		var last := _emby_activity_list.get_child(_emby_activity_list.get_child_count() - 1)
		if last != _emby_activity_empty:
			_emby_activity_list.remove_child(last)
			last.queue_free()
		else:
			break

func _on_emby_cast_started() -> void:
	if controller and controller.is_webview_open():
		controller.set_webview_open(false)
	_close_emby_keyboard()
	_select_tab(0)

func _open_url_keyboard() -> void:
	_close_history_dropdown()
	if _url_kb_panel:
		_url_kb_panel.visible = true

func _close_url_keyboard() -> void:
	if _url_kb_panel:
		_url_kb_panel.visible = false

func _delete_url_char_left_of_caret() -> void:
	_url_input.grab_focus()
	if _url_input.has_selection():
		var from_col := _url_input.get_selection_from_column()
		var to_col := _url_input.get_selection_to_column()
		_url_input.delete_text(from_col, to_col)
		_url_input.deselect()
		_url_input.caret_column = from_col
		return
	var col := _url_input.caret_column
	if col > 0:
		_url_input.delete_text(col - 1, col)
		_url_input.caret_column = col - 1

func _load_url_history() -> void:
	_url_history.clear()
	var cfg := ConfigFile.new()
	if cfg.load(STREAM_HISTORY_PATH) == OK:
		var saved = cfg.get_value("stream", "history", [])
		if saved is Array:
			for entry in saved:
				var s := str(entry).strip_edges()
				if not s.is_empty() and s not in _url_history and not PlayerController.is_sensitive_web_url(s):
					_url_history.append(s)
					if _url_history.size() >= MAX_URL_HISTORY:
						break
			if saved.size() != _url_history.size():
				_save_url_history()

func _save_url_history() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stream", "history", _url_history)
	cfg.save(STREAM_HISTORY_PATH)

func _record_url_history(url: String) -> void:
	var trimmed := url.strip_edges()
	if trimmed.is_empty() or PlayerController.is_sensitive_web_url(trimmed):
		return
	var existing_idx := _url_history.find(trimmed)
	if existing_idx != -1:
		_url_history.remove_at(existing_idx)
	_url_history.push_front(trimmed)
	if _url_history.size() > MAX_URL_HISTORY:
		_url_history.resize(MAX_URL_HISTORY)
	_save_url_history()
	_refresh_history_ui()

func _close_history_dropdown() -> void:
	if _history_panel:
		_history_panel.visible = false
	if _history_btn:
		_history_btn.set_pressed_no_signal(false)

func _refresh_history_ui() -> void:
	if _history_btn:
		_history_btn.text = _tr("stream_history_btn", [_url_history.size()])
	if _history_list == null:
		return
	for child in _history_list.get_children():
		child.queue_free()

	if _url_history.is_empty():
		var empty := Label.new()
		empty.text = _tr("stream_no_history")
		empty.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
		_history_list.add_child(empty)
		return

	for url in _url_history:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_history_list.add_child(row)

		var pick_btn := Button.new()
		pick_btn.text = url
		pick_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick_btn.clip_text = true
		pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_btn.custom_minimum_size = Vector2(0, 44)
		pick_btn.pressed.connect(func():
			_url_input.text = url
			_close_history_dropdown()
		)
		row.add_child(pick_btn)

		var play_btn := Button.new()
		play_btn.text = _tr("stream_play")
		play_btn.custom_minimum_size = Vector2(90, 44)
		play_btn.pressed.connect(func():
			_url_input.text = url
			_record_url_history(url)
			_close_history_dropdown()
			_close_url_keyboard()
			if controller:
				controller.load_video(url, url.get_file())
				_select_tab(0)
		)
		row.add_child(play_btn)

func _select_tab(index: int) -> void:
	if _pages.size() > 1 and _pages[1].visible and _net_active_sub == 0 and index != 1:
		_record_current_smb_scroll(true)
	if _pages.size() > 2 and _pages[2].visible and index != 2:
		_record_current_win_local_scroll(true)
	_close_history_dropdown()
	_close_url_keyboard()
	_close_smb_keyboard()
	_close_smb_add_dialog()
	_close_jf_keyboard()
	_close_emby_keyboard()
	_close_subtitle_picker()
	_close_subtitle_color_picker()
	_close_privacy_claim()
	_close_search_overlay()
	_close_confirm_delete()
	for i in range(_pages.size()):
		var is_active := (i == index)
		_pages[i].visible = is_active
		_tab_bar_btns[i].button_pressed = is_active
		_tab_bar_btns[i].z_index = 2 if is_active else 0
	if index == 1 and _net_active_sub == 0:
		_restore_smb_on_enter()
	elif index == 1 and _net_active_sub == 1:
		_enter_dlna_panel()
	elif index == 2:
		_restore_win_local_on_enter()

func handle_stick_scroll(hover_pos: Vector2, hovering_ui: bool, scroll_delta_px: float) -> void:
	if _webview_root and _webview_root.visible:
		if controller:
			var surf_sz := controller.get_webview_surface_size()
			var area_sz := _web_touch_area.size if _web_touch_area else Vector2(1280.0, 684.0)
			var sx := float(surf_sz.x) / maxf(1.0, area_sz.x)
			var sy := float(surf_sz.y) / maxf(1.0, area_sz.y)
			var wx := clampf(hover_pos.x * sx, 0.0, float(surf_sz.x)) if hovering_ui else float(surf_sz.x) * 0.5
			var wy := clampf((hover_pos.y - 76.0) * sy, 0.0, float(surf_sz.y)) if hovering_ui else float(surf_sz.y) * 0.5
			controller.webview_scroll(scroll_delta_px, wx, wy)
		return
	var target: ScrollContainer = null
	if _search_panel and _search_panel.visible and _search_results_scroll:
		target = _search_results_scroll
	elif _sub_picker_panel and _sub_picker_panel.visible and _sub_picker_scroll:
		target = _sub_picker_scroll
	elif _privacy_panel and _privacy_panel.visible and _privacy_scroll:
		target = _privacy_scroll
	elif hovering_ui:
		for sc in [_smb_file_scroll, _smb_prev_scroll, _dlna_file_scroll, _dlna_server_scroll, _jf_activity_scroll, _emby_activity_scroll, _lib_scroll, _win_drive_scroll, _help_scroll]:
			if sc and sc.is_visible_in_tree() and sc.get_global_rect().has_point(hover_pos):
				target = sc
				break
	if target == null:
		if _smb_file_scroll and _smb_file_scroll.is_visible_in_tree():
			target = _smb_file_scroll
		elif _dlna_file_scroll and _dlna_file_scroll.is_visible_in_tree():
			target = _dlna_file_scroll
		elif _dlna_server_scroll and _dlna_server_scroll.is_visible_in_tree():
			target = _dlna_server_scroll
		elif _jf_activity_scroll and _jf_activity_scroll.is_visible_in_tree():
			target = _jf_activity_scroll
		elif _emby_activity_scroll and _emby_activity_scroll.is_visible_in_tree():
			target = _emby_activity_scroll
		elif _lib_scroll and _lib_scroll.is_visible_in_tree():
			target = _lib_scroll
		elif _win_drive_scroll and _win_drive_scroll.is_visible_in_tree():
			target = _win_drive_scroll
		elif _smb_prev_scroll and _smb_prev_scroll.is_visible_in_tree():
			target = _smb_prev_scroll
		elif _help_scroll and _help_scroll.is_visible_in_tree():
			target = _help_scroll
	if target == null:
		return

	if _stick_scroll_accum != 0.0 and signf(_stick_scroll_accum) != signf(scroll_delta_px):
		_stick_scroll_accum = 0.0
	_stick_scroll_accum += scroll_delta_px
	var step := int(_stick_scroll_accum)
	if step == 0:
		return
	_stick_scroll_accum -= float(step)
	var vbar := target.get_v_scroll_bar()
	var max_val := maxi(0, int(ceil(vbar.max_value - vbar.page))) if vbar else 100000
	target.scroll_vertical = clampi(target.scroll_vertical + step, 0, max_val)

func update_timeline(pos_ms: int, dur_ms: int, playing: bool) -> void:
	_duration_ms = dur_ms
	_is_playing_state = playing
	if not _seeking_by_user:
		_timeline.value = clampf((float(pos_ms) / float(dur_ms)) * 1000.0, 0.0, 1000.0) if dur_ms > 0 else 0.0
	_time_label.text = "%s / %s" % [_format_ms(pos_ms), _format_ms(dur_ms)]
	_play_btn.text = _tr("pause") if playing else _tr("play")

func _format_ms(ms: int) -> String:
	var total_sec := int(maxi(ms, 0) / 1000)
	var hrs := total_sec / 3600
	var mins := (total_sec % 3600) / 60
	var secs := total_sec % 60
	if hrs > 0:
		return "%d:%02d:%02d" % [hrs, mins, secs]
	return "%02d:%02d" % [mins, secs]

func _refresh_media_badge() -> void:
	var parts: Array[String] = []
	if _video_w > 0 and _video_h > 0:
		parts.append("%d×%d" % [_video_w, _video_h])
	if not _video_codec.is_empty():
		parts.append(_video_codec)
	if not _audio_codec.is_empty():
		parts.append(_audio_codec)
	_res_label.text = "  •  ".join(parts) if not parts.is_empty() else _tr("ready")

func _refresh_close_video_btn() -> void:
	if _close_video_btn == null:
		return
	var has_vid := controller._has_video_loaded if controller != null else _has_loaded_title
	_close_video_btn.disabled = not has_vid
	_close_video_btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if has_vid else Color(0.55, 0.58, 0.64, 0.58)

func _on_video_info_updated(title: String, w: int, h: int) -> void:
	_has_loaded_title = not title.is_empty()
	_title_label.text = title
	_video_w = w
	_video_h = h
	_refresh_media_badge()
	_refresh_close_video_btn()

func _on_codec_info_updated(v_codec: String, a_codec: String) -> void:
	_video_codec = v_codec
	_audio_codec = a_codec
	_refresh_media_badge()

func _on_video_closed() -> void:
	_has_loaded_title = false
	_title_label.text = _tr("no_video")
	_video_w = 0
	_video_h = 0
	_video_codec = ""
	_audio_codec = ""
	_last_state = "idle"
	_refresh_media_badge()
	_refresh_close_video_btn()
	if _alpha_pack_btn:
		_alpha_pack_btn.set_pressed_no_signal(false)
	update_timeline(0, 0, false)

func _on_state_updated(state: String, playing: bool) -> void:
	_last_state = state
	_is_playing_state = playing
	_play_btn.text = _tr("pause") if playing else _tr("play")
	if state == "buffering":
		_res_label.text = _tr("buffering")
	elif state == "ready":
		_refresh_media_badge()

func _on_status_message(msg: String) -> void:
	_has_custom_status = true
	_status_label.text = msg

func _on_environment_changed(passthrough_on: bool) -> void:
	_passthrough_btn.set_pressed_no_signal(passthrough_on)
	_passthrough_btn.text = _tr("passthrough_on") if passthrough_on else _tr("passthrough_off")
	if _boundary_btn:
		_boundary_btn.disabled = not passthrough_on
		_boundary_btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if passthrough_on else Color(0.55, 0.58, 0.64, 0.58)
		if not passthrough_on:
			_boundary_btn.set_pressed_no_signal(true)
			_boundary_btn.text = _tr("boundary_on")
			_close_boundary_warning()

func _on_boundary_btn_pressed() -> void:
	if controller == null or not controller.passthrough_enabled:
		return
	if controller.boundary_visible:
		# Keep button visually ON until the user explicitly confirms the safety warning.
		if _boundary_btn:
			_boundary_btn.set_pressed_no_signal(true)
			_boundary_btn.text = _tr("boundary_on")
		_open_boundary_warning()
	else:
		controller.set_boundary_visible(true)

func _open_boundary_warning() -> void:
	if _boundary_warn_panel:
		_boundary_warn_panel.visible = true

func _close_boundary_warning() -> void:
	if _boundary_warn_panel:
		_boundary_warn_panel.visible = false

func _confirm_boundary_off() -> void:
	_close_boundary_warning()
	if controller and controller.passthrough_enabled:
		controller.set_boundary_visible(false)

func _on_boundary_changed(boundary_on: bool, can_toggle: bool) -> void:
	if _boundary_btn == null:
		return
	_boundary_btn.disabled = not can_toggle
	_boundary_btn.modulate = Color(1.0, 1.0, 1.0, 1.0) if can_toggle else Color(0.55, 0.58, 0.64, 0.58)
	_boundary_btn.set_pressed_no_signal(boundary_on)
	_boundary_btn.text = _tr("boundary_on") if boundary_on else _tr("boundary_off")

func _on_hand_tracking_changed(enabled: bool) -> void:
	if _hand_tracking_btn:
		_hand_tracking_btn.set_pressed_no_signal(enabled)
		_hand_tracking_btn.text = _tr("hand_tracking_on") if enabled else _tr("hand_tracking_off")

func _on_settings_changed(proj: int, sub_mode: int, stereo: int, swap: bool) -> void:
	_last_proj = proj
	_last_sub_mode = sub_mode
	_last_stereo = stereo
	_last_swap = swap
	for i in range(_proj_btns.size()):
		_proj_btns[i].set_pressed_no_signal(i == proj)

	match proj:
		PlayerController.ProjectionMode.FLAT:
			_sub_mode_btns[0].text = _tr("mode_flat")
			_sub_mode_btns[0].visible = true
			_sub_mode_btns[0].disabled = false
			_sub_mode_btns[0].set_pressed_no_signal(sub_mode == PlayerController.FlatSubMode.FLAT)
			_sub_mode_btns[1].text = _tr("mode_curve")
			_sub_mode_btns[1].visible = true
			_sub_mode_btns[1].disabled = false
			_sub_mode_btns[1].set_pressed_no_signal(sub_mode == PlayerController.FlatSubMode.CURVE)
		PlayerController.ProjectionMode.VR180:
			_sub_mode_btns[0].text = _tr("mode_equirect")
			_sub_mode_btns[0].visible = true
			_sub_mode_btns[0].disabled = false
			_sub_mode_btns[0].set_pressed_no_signal(sub_mode == PlayerController.VR180SubMode.EQUIRECT)
			_sub_mode_btns[1].text = _tr("mode_fisheye")
			_sub_mode_btns[1].visible = true
			_sub_mode_btns[1].disabled = false
			_sub_mode_btns[1].set_pressed_no_signal(sub_mode == PlayerController.VR180SubMode.FISHEYE)
		PlayerController.ProjectionMode.VR360:
			_sub_mode_btns[0].text = _tr("mode_equirect")
			_sub_mode_btns[0].visible = true
			_sub_mode_btns[0].disabled = true
			_sub_mode_btns[0].set_pressed_no_signal(true)
			_sub_mode_btns[1].visible = false

	# VR360 has just one mode, so both ends should be rounded.
	_sub_mode_btns[0].theme_type_variation = &"PlayerLeft" if _sub_mode_btns[1].visible else &""

	for i in range(_stereo_btns.size()):
		_stereo_btns[i].set_pressed_no_signal(i == stereo)
	_swap_btn.set_pressed_no_signal(swap)
	if _alpha_pack_btn:
		_alpha_pack_btn.visible = (
			OS.get_name() != "Windows"
			and proj == PlayerController.ProjectionMode.VR180
			and sub_mode == PlayerController.VR180SubMode.FISHEYE
		)
		if controller:
			_alpha_pack_btn.set_pressed_no_signal(controller.alpha_pack_enabled)

	# Grey out and disable Flat Only (Full/Half, Size) in VR180 / VR360 modes.
	# Distance stays enabled in both Flat mode (screen distance) and Alpha-Pack mode (6DoF sphere radius).
	var is_flat := (proj == PlayerController.ProjectionMode.FLAT)
	var is_alpha_pack := controller != null and controller.is_alpha_pack_active()
	var is_half := controller != null and controller.flat_half_mode
	var row_tint := Color.WHITE if is_flat else Color(0.5, 0.54, 0.62, 0.55)
	var dist_enabled := is_flat or is_alpha_pack
	var dist_tint := Color.WHITE if dist_enabled else Color(0.5, 0.54, 0.62, 0.55)
	if _flat_only_label:
		_flat_only_label.modulate = row_tint
	if _flat_full_btn:
		_flat_full_btn.disabled = not is_flat
		_flat_full_btn.set_pressed_no_signal(not is_half)
		_flat_full_btn.modulate = row_tint
	if _flat_half_btn:
		_flat_half_btn.disabled = not is_flat
		_flat_half_btn.set_pressed_no_signal(is_half)
		_flat_half_btn.modulate = row_tint
	if _size_slider:
		_size_slider.editable = is_flat
		_size_slider.modulate = row_tint
	if _dist_slider:
		if is_alpha_pack:
			_dist_slider.min_value = 0.6
			_dist_slider.max_value = 1.5
			_dist_slider.step = 0.05
			_dist_slider.set_value_no_signal(controller.alpha_pack_distance)
			_update_dist_val_label(controller.alpha_pack_distance)
		else:
			_dist_slider.min_value = 1.6
			_dist_slider.max_value = 7.5
			_dist_slider.step = 0.1
			var sd := controller.screen_distance if controller else 3.2
			_dist_slider.set_value_no_signal(sd)
			_update_dist_val_label(sd)
		_dist_slider.editable = dist_enabled
		_dist_slider.modulate = dist_tint
	if _size_label:
		_size_label.modulate = row_tint
	if _dist_label:
		_dist_label.modulate = dist_tint
	if _dist_val_label:
		_dist_val_label.modulate = dist_tint
	if _pos_y_slider:
		_pos_y_slider.editable = is_flat
		_pos_y_slider.modulate = row_tint
	if _pos_y_label:
		_pos_y_label.modulate = row_tint
	if _pos_y_val_label:
		_pos_y_val_label.modulate = row_tint

func _update_dist_val_label(val: float) -> void:
	if _dist_val_label:
		if controller and controller.is_alpha_pack_active():
			_dist_val_label.text = "%.2fm" % val
		else:
			_dist_val_label.text = "%.1fm" % val

func _update_screen_pos_y_label(angle_deg: float) -> void:
	if _pos_y_val_label:
		var deg_i := int(round(angle_deg))
		_pos_y_val_label.text = "+%d°" % deg_i if deg_i > 0 else "%d°" % deg_i

func _on_media_list_received(items: Array) -> void:
	if _is_windows_local_browser:
		return
	for child in _file_list.get_children():
		child.queue_free()

	if items.is_empty():
		var empty := Label.new()
		empty.text = _tr("local_empty_none")
		empty.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
		_file_list.add_child(empty)
		return

	var by_folder: Dictionary = {}
	for item in items:
		if not (item is Dictionary):
			continue
		var d: Dictionary = item
		var vname: String = str(d.get("name", "Video"))
		var vpath: String = str(d.get("path", ""))
		var vfile_path: String = str(d.get("file_path", ""))
		var folder: String = str(d.get("folder", ""))
		var fkey := folder.to_lower()
		if not by_folder.has(fkey):
			var arr: Array[Dictionary] = []
			by_folder[fkey] = arr
		var folder_arr: Array[Dictionary] = by_folder[fkey]
		var folder_idx := folder_arr.size()
		folder_arr.append({
			"source": "local",
			"uri": vpath,
			"name": vname,
			"file_path": vfile_path,
			"folder": folder,
		})
		var is_img := bool(d.get("is_image", false)) or PlayerController.is_image_path(vname)
		var size_bytes: int = int(d.get("size", 0))
		var dur_ms: int = int(d.get("duration_ms", 0))
		var size_str := ("%.0f KB" % (float(size_bytes) / 1024.0)) if size_bytes < 1048576 else ("%.1f MB" % (float(size_bytes) / 1048576.0))

		var row_btn := Button.new()
		row_btn.theme_type_variation = &"BrowserRow"
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.custom_minimum_size = Vector2(0, 56)
		var meta := size_str
		if is_img:
			meta += "  •  " + vname.get_extension().to_upper()
		elif dur_ms > 0:
			meta += "  •  " + _format_ms(dur_ms)
		if not folder.is_empty():
			meta += "  •  " + folder
		row_btn.text = "%s  %s\n%s" % ["🖼️" if is_img else "🎬", vname, meta]
		if not is_img:
			var target_p := vfile_path if not vfile_path.is_empty() else vpath
			row_btn.set_meta("media_key", "local:" + target_p.strip_edges())
			row_btn.set_meta("has_sub_badge", false)
			_apply_last_played_highlight(row_btn)
		row_btn.pressed.connect(func():
			if controller:
				controller.set_folder_playlist(folder_arr, folder_idx)
				controller.load_local_video(vpath, vname, vfile_path, folder)
				_select_tab(0)
		)
		_file_list.add_child(row_btn)

# --- IN-VR WEBVIEW OVERLAY ---
func _build_webview_overlay() -> void:
	_webview_root = Control.new()
	_webview_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_webview_root.visible = false
	add_child(_webview_root)

	# Top address bar & controls (76 px high; webpage renders in the transparent 1280x684 area below)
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
	_webview_root.add_child(top_bar)

	var bar_hbox := HBoxContainer.new()
	bar_hbox.add_theme_constant_override("separation", 8)
	top_bar.add_child(bar_hbox)

	var back_btn := Button.new()
	back_btn.text = "←"
	back_btn.custom_minimum_size = Vector2(52, 50)
	back_btn.pressed.connect(func(): if controller: controller.webview_go_back())
	bar_hbox.add_child(back_btn)

	var fwd_btn := Button.new()
	fwd_btn.text = "→"
	fwd_btn.custom_minimum_size = Vector2(52, 50)
	fwd_btn.pressed.connect(func(): if controller: controller.webview_go_forward())
	bar_hbox.add_child(fwd_btn)

	var reload_btn := Button.new()
	reload_btn.text = "↻"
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
			_refresh_web_history_ui()
		if _web_history_panel:
			_web_history_panel.visible = open
	)
	addr_group.add_child(_web_history_btn)

	var go_btn := Button.new()
	_bind_tr(go_btn, "web_go")
	go_btn.custom_minimum_size = Vector2(76, 50)
	go_btn.pressed.connect(_submit_web_url)
	bar_hbox.add_child(go_btn)

	_web_kb_toggle_btn = Button.new()
	_web_kb_toggle_btn.tooltip_text = "Soft Keyboard"
	_web_kb_toggle_btn.toggle_mode = true
	_web_kb_toggle_btn.focus_mode = Control.FOCUS_NONE
	_web_kb_toggle_btn.custom_minimum_size = Vector2(56, 50)
	_web_kb_toggle_btn.icon = _make_keyboard_icon()
	_web_kb_toggle_btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_web_kb_toggle_btn.toggled.connect(func(on: bool):
		if on:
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
	_web_curve_btn.custom_minimum_size = Vector2(86, 50)
	_web_curve_btn.toggled.connect(func(curved: bool):
		_web_curve_btn.text = _tr("mode_curve") if curved else _tr("mode_flat")
		if controller:
			controller.set_webview_curved(curved)
	)
	bar_hbox.add_child(_web_curve_btn)

	var close_web_btn := Button.new()
	close_web_btn.text = "X"
	close_web_btn.custom_minimum_size = Vector2(56, 50)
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
	close_web_btn.pressed.connect(_close_webview)
	bar_hbox.add_child(close_web_btn)

	# Transparent webpage touch/pointer surface below the 76 px address bar (exact 1280x684 match to WebViewQuad)
	_web_touch_area = Control.new()
	_web_touch_area.anchor_left = 0.0
	_web_touch_area.anchor_right = 1.0
	_web_touch_area.anchor_top = 0.0
	_web_touch_area.anchor_bottom = 1.0
	_web_touch_area.offset_top = 76.0
	_web_touch_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_web_touch_area.gui_input.connect(_on_web_touch_input)
	_webview_root.add_child(_web_touch_area)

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

	# Visual resize border frame + corner grip accents (mouse_filter = IGNORE so touches pass through)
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

	if OS.get_name() != "Android" and OS.get_name() != "Windows":
		var preview_bg := ColorRect.new()
		preview_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		preview_bg.color = Color(0.94, 0.96, 0.99, 0.92)
		preview_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_web_touch_area.add_child(preview_bg)
		var preview_lbl := Label.new()
		preview_lbl.set_anchors_preset(Control.PRESET_CENTER)
		preview_lbl.text = "Android WebView renders live pages here on Meta Quest 3."
		preview_lbl.add_theme_color_override("font_color", Color(0.20, 0.24, 0.32))
		_web_touch_area.add_child(preview_lbl)

	# Dropdown overlay for the last 5 WebView URLs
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
	_webview_root.add_child(_web_history_panel)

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

	# Floating soft keyboard for WebView (supports both Address Bar and in-page WebView inputs)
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
	_webview_root.add_child(_web_kb_panel)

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

	# Quick URL & symbol helper buttons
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

func _make_rect_grabber_icon(w: int, h: int, fill: Color, border: Color) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(fill)
	var bw := 2
	for x in range(w):
		for y in range(bw):
			img.set_pixel(x, y, border)
			img.set_pixel(x, h - 1 - y, border)
	for y in range(h):
		for x in range(bw):
			img.set_pixel(x, y, border)
			img.set_pixel(w - 1 - x, y, border)
	# Subtle center grip line for precision time indication
	var cx := w / 2
	var grip_col := Color(border.r * 0.7, border.g * 0.7, border.b * 0.7, 0.85)
	for y in range(8, h - 8):
		img.set_pixel(cx - 1, y, grip_col)
		img.set_pixel(cx, y, grip_col)
	return ImageTexture.create_from_image(img)

func _make_battery_icon(pct: int, charging: bool, fill_col: Color) -> ImageTexture:
	var w := 28
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var frame := Color(0.84, 0.90, 0.98, 0.95)
	# Outer battery body: x in 0..23, y in 1..14 (2px border)
	for x in range(0, 24):
		img.set_pixel(x, 1, frame)
		img.set_pixel(x, 2, frame)
		img.set_pixel(x, h - 2, frame)
		img.set_pixel(x, h - 3, frame)
	for y in range(1, h - 1):
		img.set_pixel(0, y, frame)
		img.set_pixel(1, y, frame)
		img.set_pixel(22, y, frame)
		img.set_pixel(23, y, frame)
	# Battery terminal nub on right: x in 24..26, y in 5..10
	for x in range(24, 27):
		for y in range(5, 11):
			img.set_pixel(x, y, frame)
	# Fill bar inside: x in 4..19 (16px wide), y in 4..11 (8px tall)
	var clamped_pct := clampi(pct, 0, 100) if pct >= 0 else 0
	var fill_w := int(round(16.0 * (float(clamped_pct) / 100.0)))
	if pct > 0 and fill_w < 1:
		fill_w = 1
	var bar_col := Color(0.42, 0.88, 1.0, 1.0) if charging else fill_col
	for x in range(4, 4 + fill_w):
		for y in range(4, h - 4):
			img.set_pixel(x, y, bar_col)
	return ImageTexture.create_from_image(img)

func _make_globe_icon() -> ImageTexture:
	var s := 26
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := (s - 1) * 0.5
	var cy := (s - 1) * 0.5
	var r := 10.5
	var col := Color(0.55, 0.85, 1.0, 1.0)
	for y in range(s):
		for x in range(s):
			var dx := float(x) - cx
			var dy := float(y) - cy
			var dist := sqrt(dx * dx + dy * dy)
			var alpha := 0.0
			# Outer circle ring
			var ring_d := absf(dist - r)
			if ring_d < 1.35:
				alpha = maxf(alpha, clampf(1.35 - ring_d, 0.0, 1.0))
			if dist <= r + 0.4:
				# Center vertical axis & equator
				var v_d := absf(dx)
				if v_d < 1.0:
					alpha = maxf(alpha, clampf(1.0 - v_d, 0.0, 1.0))
				var h_d := absf(dy)
				if h_d < 1.0:
					alpha = maxf(alpha, clampf(1.0 - h_d, 0.0, 1.0))
				# Inner vertical meridian ellipse (rx = r * 0.48, ry = r)
				var rx := r * 0.48
				var e_val := sqrt((dx / rx) * (dx / rx) + (dy / r) * (dy / r))
				var e_d := absf(e_val - 1.0) * rx
				if e_d < 1.05:
					alpha = maxf(alpha, clampf(1.05 - e_d, 0.0, 1.0))
				# Upper and lower latitude lines (y = +- r * 0.52)
				var lat_d := absf(absf(dy) - r * 0.52)
				if lat_d < 1.0:
					alpha = maxf(alpha, clampf(1.0 - lat_d, 0.0, 1.0))
			if alpha > 0.01:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * alpha))
	return ImageTexture.create_from_image(img)

func _make_keyboard_icon() -> ImageTexture:
	var w := 30
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fg := Color(0.92, 0.96, 1.0, 1.0)
	# Outer frame (2px border)
	for x in range(1, w - 1):
		img.set_pixel(x, 1, fg)
		img.set_pixel(x, 2, fg)
		img.set_pixel(x, h - 2, fg)
		img.set_pixel(x, h - 3, fg)
	for y in range(1, h - 1):
		img.set_pixel(1, y, fg)
		img.set_pixel(2, y, fg)
		img.set_pixel(w - 2, y, fg)
		img.set_pixel(w - 3, y, fg)
	# Two rows of key blocks
	for row_y in [5, 9]:
		for kx in range(5, w - 5, 4):
			for dx in range(2):
				for dy in range(2):
					img.set_pixel(kx + dx, row_y + dy, fg)
	# Spacebar row
	for x in range(8, w - 8):
		img.set_pixel(x, 13, fg)
		img.set_pixel(x, 14, fg)
	return ImageTexture.create_from_image(img)

func _make_subtitle_badge_icon() -> ImageTexture:
	if _sub_badge_icon != null:
		return _sub_badge_icon
	var w := 28
	var h := 20
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fill := Color(0.12, 0.28, 0.42, 0.96)
	var border := Color(0.45, 0.86, 1.0, 1.0)
	var fg := Color(0.96, 0.99, 1.0, 1.0)
	for y in range(h):
		for x in range(w):
			var corner := (x == 0 or x == w - 1) and (y == 0 or y == h - 1)
			if corner:
				continue
			var edge := (x == 0 or x == w - 1 or y == 0 or y == h - 1)
			img.set_pixel(x, y, border if edge else fill)
	# Two crisp "C" glyphs ("CC") centered inside the badge (2px strokes).
	for cx_off in [6, 16]:
		for x in range(cx_off + 1, cx_off + 6):
			img.set_pixel(x, 5, fg)
			img.set_pixel(x, 6, fg)
			img.set_pixel(x, 13, fg)
			img.set_pixel(x, 14, fg)
		for y in range(6, 14):
			img.set_pixel(cx_off, y, fg)
			img.set_pixel(cx_off + 1, y, fg)
	_sub_badge_icon = ImageTexture.create_from_image(img)
	return _sub_badge_icon

func _attach_subtitle_badge(btn: Button) -> void:
	btn.theme_type_variation = &"BrowserCaptionRow"
	var badge := TextureRect.new()
	badge.name = "SubtitleBadge"
	badge.texture = _make_subtitle_badge_icon()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.expand_mode = TextureRect.EXPAND_KEEP_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	badge.anchor_left = 1.0
	badge.anchor_right = 1.0
	badge.anchor_top = 0.5
	badge.anchor_bottom = 0.5
	badge.offset_left = -40.0
	badge.offset_right = -12.0
	badge.offset_top = -10.0
	badge.offset_bottom = 10.0
	btn.add_child(badge)

func _get_last_played_row_styles(with_sub_margin: bool) -> Dictionary:
	var styles: Dictionary = {}
	if theme == null:
		return styles
	for st_name in ["normal", "hover", "pressed", "focus"]:
		var base := theme.get_stylebox(st_name, "Button")
		if base is StyleBoxFlat:
			var sb := base.duplicate() as StyleBoxFlat
			if st_name == "normal":
				sb.bg_color = Color(0.14, 0.34, 0.56, 0.98)
				sb.border_color = Color(0.42, 0.86, 1.0, 1.0)
			elif st_name == "hover" or st_name == "focus":
				sb.bg_color = Color(0.20, 0.44, 0.68, 1.0)
				sb.border_color = Color(0.58, 0.94, 1.0, 1.0)
			else:
				sb.bg_color = Color(0.18, 0.52, 0.82, 1.0)
				sb.border_color = Color(0.68, 0.96, 1.0, 1.0)
			sb.border_width_left = 5
			sb.border_width_top = 2
			sb.border_width_right = 2
			sb.border_width_bottom = 2
			if with_sub_margin:
				sb.content_margin_right = 50.0
			styles[st_name] = sb
	return styles

func _apply_last_played_highlight(btn: Button) -> void:
	if btn == null or not btn.has_meta("media_key"):
		return
	var row_key := str(btn.get_meta("media_key", "")).strip_edges()
	var last_key := controller.get_last_played_media_key() if controller != null else ""
	var is_last := (not row_key.is_empty()) and (not last_key.is_empty()) and (row_key == last_key)
	var has_sub := bool(btn.get_meta("has_sub_badge", false))
	btn.set_meta("is_last_played_highlighted", is_last)
	var prog_bg := btn.get_node_or_null("ResumeProgressBg") as ColorRect
	if is_last:
		var hl_styles := _get_last_played_row_styles(has_sub)
		for st_name in hl_styles.keys():
			btn.add_theme_stylebox_override(st_name, hl_styles[st_name])
		btn.add_theme_color_override("font_color", Color(0.90, 0.98, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
		var ratio := controller.get_last_played_progress() if controller != null else 0.0
		if ratio > 0.005:
			if prog_bg == null:
				prog_bg = ColorRect.new()
				prog_bg.name = "ResumeProgressBg"
				prog_bg.color = Color(0.05, 0.08, 0.14, 0.72)
				prog_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
				prog_bg.anchor_left = 0.0
				prog_bg.anchor_right = 1.0
				prog_bg.anchor_top = 1.0
				prog_bg.anchor_bottom = 1.0
				prog_bg.offset_left = 14.0
				prog_bg.offset_right = -14.0
				prog_bg.offset_top = -6.0
				prog_bg.offset_bottom = -4.0
				btn.add_child(prog_bg)
				var fill := ColorRect.new()
				fill.name = "ResumeProgressFill"
				fill.color = Color(0.96, 0.22, 0.24, 0.98)
				fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
				fill.anchor_left = 0.0
				fill.anchor_top = 0.0
				fill.anchor_bottom = 1.0
				prog_bg.add_child(fill)
			prog_bg.visible = true
			var fill_bar := prog_bg.get_node_or_null("ResumeProgressFill") as ColorRect
			if fill_bar:
				fill_bar.anchor_right = clampf(ratio, 0.02, 1.0)
				fill_bar.offset_right = 0.0
		elif prog_bg != null:
			prog_bg.visible = false
	else:
		btn.remove_theme_color_override("font_color")
		btn.remove_theme_color_override("font_hover_color")
		if prog_bg != null:
			prog_bg.visible = false
		for st_name in ["normal", "hover", "pressed", "focus"]:
			btn.remove_theme_stylebox_override(st_name)

func _refresh_all_last_played_highlights() -> void:
	for container in [_file_list, _smb_file_list, _dlna_file_list]:
		if container == null:
			continue
		for child in container.get_children():
			if child is Button and child.has_meta("media_key"):
				if not bool(child.get_meta("is_search_highlighted", false)):
					_apply_last_played_highlight(child as Button)
			elif child is HBoxContainer:
				for sub in child.get_children():
					if sub is Button and sub.has_meta("media_key"):
						if not bool(sub.get_meta("is_search_highlighted", false)):
							_apply_last_played_highlight(sub as Button)

func _make_hide_ui_icon() -> ImageTexture:
	var s := 28
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := (s - 1) * 0.5
	var cy := (s - 1) * 0.5
	var eye_col := Color(0.66, 0.88, 1.0, 0.96)
	var slash_col := Color(0.96, 0.98, 1.0, 1.0)
	for y in range(s):
		for x in range(s):
			var dx := float(x) - cx
			var dy := float(y) - cy
			var slash_d := absf(dx - dy) * 0.7071
			var in_slash_box := absf(dx) <= 9.5 and absf(dy) <= 9.5
			var slash_a := clampf(1.65 - slash_d, 0.0, 1.0) if in_slash_box else 0.0
			# Small cutout gap on upper-right side of slash for crisp separation
			var gap := (dx - dy) > 0.8 and (dx - dy) < 3.4 and in_slash_box
			var eye_a := 0.0
			if not gap:
				# Almond eye outline: y = +/- 6.8 * (1 - (dx/11.5)^2) for |dx| <= 11.5
				var nx := dx / 11.5
				if absf(nx) <= 1.02:
					var curve_y := 6.8 * maxf(0.0, 1.0 - nx * nx)
					var d_arc := minf(absf(dy - curve_y), absf(dy + curve_y))
					eye_a = maxf(eye_a, clampf(1.55 - d_arc, 0.0, 1.0))
				# Pupil circle
				var p_dist := sqrt(dx * dx + dy * dy)
				eye_a = maxf(eye_a, clampf(3.3 - p_dist, 0.0, 1.0))
			if slash_a > 0.01:
				img.set_pixel(x, y, Color(slash_col.r, slash_col.g, slash_col.b, slash_col.a * slash_a))
			elif eye_a > 0.01:
				img.set_pixel(x, y, Color(eye_col.r, eye_col.g, eye_col.b, eye_col.a * eye_a))
	return ImageTexture.create_from_image(img)

func _make_close_media_icon() -> ImageTexture:
	var s := 28
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := (s - 1) * 0.5
	var cy := (s - 1) * 0.5
	var r := 11.6
	var ring_col := Color(0.95, 0.58, 0.60, 0.95)
	var x_col := Color(1.0, 0.92, 0.93, 1.0)
	for y in range(s):
		for x in range(s):
			var dx := float(x) - cx
			var dy := float(y) - cy
			var dist := sqrt(dx * dx + dy * dy)
			var ring_a := clampf(1.55 - absf(dist - r), 0.0, 1.0)
			var x_a := 0.0
			if absf(dx) <= 6.2 and absf(dy) <= 6.2:
				var d1 := absf(dx - dy) * 0.7071
				var d2 := absf(dx + dy) * 0.7071
				x_a = clampf(1.75 - minf(d1, d2), 0.0, 1.0)
			if x_a > 0.01:
				img.set_pixel(x, y, Color(x_col.r, x_col.g, x_col.b, x_col.a * x_a))
			elif ring_a > 0.01:
				img.set_pixel(x, y, Color(ring_col.r, ring_col.g, ring_col.b, ring_col.a * ring_a))
	return ImageTexture.create_from_image(img)

func _make_recenter_icon() -> ImageTexture:
	var s := 28
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := (s - 1) * 0.5
	var cy := (s - 1) * 0.5
	var r := 8.5
	var col := Color(0.55, 0.88, 1.0, 1.0)
	for y in range(s):
		for x in range(s):
			var dx := float(x) - cx
			var dy := float(y) - cy
			var dist := sqrt(dx * dx + dy * dy)
			var a := 0.0
			# Target ring
			a = maxf(a, clampf(1.55 - absf(dist - r), 0.0, 1.0))
			# Center dot
			a = maxf(a, clampf(2.9 - dist, 0.0, 1.0))
			# 4 cardinal crosshair ticks (from r-1.6 to r+4.0)
			if absf(dx) < 1.45 and absf(dy) >= r - 1.6 and absf(dy) <= r + 4.0:
				a = maxf(a, clampf(1.45 - absf(dx), 0.0, 1.0))
			if absf(dy) < 1.45 and absf(dx) >= r - 1.6 and absf(dx) <= r + 4.0:
				a = maxf(a, clampf(1.45 - absf(dy), 0.0, 1.0))
			if a > 0.01:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * a))
	return ImageTexture.create_from_image(img)

func _make_usb_icon() -> ImageTexture:
	# Crisp 18x18 USB trident icon
	var sz := 18
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var col := Color(0.86, 0.94, 1.0, 1.0)
	var accent := Color(0.36, 0.88, 1.0, 1.0)
	# Vertical stem (x=8..9, y=3..14)
	for y in range(3, 14):
		img.set_pixel(8, y, col)
		img.set_pixel(9, y, col)
	# Top arrowhead triangle
	img.set_pixel(8, 1, accent); img.set_pixel(9, 1, accent)
	for x in range(7, 11): img.set_pixel(x, 2, accent)
	for x in range(6, 12): img.set_pixel(x, 3, accent)
	# Bottom circle (plug base)
	for y in range(13, 17):
		for x in range(7, 11):
			img.set_pixel(x, y, col)
	# Left branch to circle (x=3..8, y=6..10)
	img.set_pixel(7, 10, col); img.set_pixel(6, 9, col); img.set_pixel(5, 8, col); img.set_pixel(4, 7, col)
	for y in range(5, 8):
		for x in range(2, 5):
			img.set_pixel(x, y, accent)
	# Right branch to square (x=9..14, y=5..9)
	img.set_pixel(10, 9, col); img.set_pixel(11, 8, col); img.set_pixel(12, 7, col); img.set_pixel(13, 6, col)
	for y in range(4, 7):
		for x in range(13, 16):
			img.set_pixel(x, y, accent)
	return ImageTexture.create_from_image(img)

func _make_hdd_icon() -> ImageTexture:
	var w := 20
	var h := 16
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var border := Color(0.84, 0.91, 1.0, 1.0)
	var body_top := Color(0.28, 0.38, 0.52, 1.0)
	var body_front := Color(0.14, 0.20, 0.30, 1.0)
	var led := Color(0.34, 0.92, 0.70, 1.0)
	# Rounded hard disk enclosure (x: 1..18, y: 2..13)
	for y in range(2, 14):
		for x in range(1, 19):
			var corner := (x == 1 or x == 18) and (y == 2 or y == 13)
			if corner:
				continue
			var edge := (x == 1 or x == 18 or y == 2 or y == 13)
			if edge:
				img.set_pixel(x, y, border)
			elif y == 8:
				img.set_pixel(x, y, border)
			elif y < 8:
				img.set_pixel(x, y, body_top)
			else:
				img.set_pixel(x, y, body_front)
	# Drive bezel slot on the left & green-cyan status LED on the right
	for x in range(4, 10):
		img.set_pixel(x, 10, border)
		img.set_pixel(x, 11, border)
	for x in range(14, 16):
		img.set_pixel(x, 10, led)
		img.set_pixel(x, 11, led)
	return ImageTexture.create_from_image(img)

func _make_folder_up_icon() -> ImageTexture:
	var s := 20
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fg := Color(0.88, 0.95, 1.0, 1.0)
	# Crisp "up one level" bent arrow (pointing up at x=8 with bottom-right tail).
	for row in range(6):
		var y := 2 + row
		for x in range(8 - row, 9 + row):
			img.set_pixel(x, y, fg)
	for y in range(8, 17):
		for x in range(7, 10):
			img.set_pixel(x, y, fg)
	for y in range(14, 17):
		for x in range(7, 18):
			img.set_pixel(x, y, fg)
	# Soften bottom-left elbow corner by 1px for a clean rounded turn.
	img.set_pixel(7, 16, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)

func _make_search_icon() -> ImageTexture:
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fg := Color(0.86, 0.95, 1.0, 1.0)
	var cx := 7.0
	var cy := 7.0
	var r := 5.0
	for y in range(s):
		for x in range(s):
			var dx := float(x) - cx
			var dy := float(y) - cy
			var dist := sqrt(dx * dx + dy * dy)
			var a := clampf(1.35 - absf(dist - r), 0.0, 1.0)
			if x >= 10 and y >= 10 and x <= 16 and y <= 16:
				var hd := absf(float(x - y)) * 0.7071
				a = maxf(a, clampf(1.5 - hd, 0.0, 1.0))
			if a > 0.01:
				img.set_pixel(x, y, Color(fg.r, fg.g, fg.b, fg.a * a))
	return ImageTexture.create_from_image(img)

func _make_modify_icon() -> ImageTexture:
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fg := Color(0.92, 0.96, 1.0, 1.0)
	# Crisp diagonal pencil from bottom-left (2,15) to top-right (15,2)
	for i in range(4, 15):
		var px := i
		var py := 17 - i
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if abs(dx) + abs(dy) <= 1:
					var xx := px + dx
					var yy := py + dy
					if xx >= 0 and xx < s and yy >= 0 and yy < s:
						img.set_pixel(xx, yy, fg)
	# Pencil tip triangle at bottom-left
	img.set_pixel(2, 15, fg)
	img.set_pixel(3, 15, fg)
	img.set_pixel(2, 14, fg)
	img.set_pixel(3, 14, fg)
	return ImageTexture.create_from_image(img)

func _make_sort_icon() -> ImageTexture:
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fg := Color(0.88, 0.95, 1.0, 1.0)
	# Left up-arrow (x center = 5)
	for row in range(4):
		var y := 2 + row
		for x in range(5 - row, 6 + row):
			img.set_pixel(x, y, fg)
	for y in range(6, 16):
		img.set_pixel(5, y, fg)
		img.set_pixel(6, y, fg)
	# Right down-arrow (x center = 12)
	for y in range(2, 12):
		img.set_pixel(11, y, fg)
		img.set_pixel(12, y, fg)
	for row in range(4):
		var y := 15 - row
		for x in range(12 - row, 13 + row):
			img.set_pixel(x, y, fg)
	return ImageTexture.create_from_image(img)

func _make_images_icon() -> ImageTexture:
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var frame := Color(0.90, 0.96, 1.0, 1.0)
	var mtn := Color(0.68, 0.90, 1.0, 0.96)
	var sun := Color(1.0, 0.92, 0.56, 1.0)
	# Rounded outer photo frame (x: 1..16, y: 2..15)
	for y in range(2, 16):
		for x in range(1, 17):
			var corner := (x == 1 or x == 16) and (y == 2 or y == 15)
			if corner:
				continue
			if x == 1 or x == 16 or y == 2 or y == 15:
				img.set_pixel(x, y, frame)
	# Sun dot near top-left inside frame (x: 4..5, y: 5..6)
	for y in range(5, 7):
		for x in range(4, 6):
			img.set_pixel(x, y, sun)
	# Mountain peaks rising from bottom edge y=14
	for x in range(3, 15):
		var h1 := maxi(0, 5 - abs(x - 7))
		var h2 := maxi(0, 4 - abs(x - 12))
		var peak_h := maxi(h1, h2)
		for dy in range(peak_h):
			img.set_pixel(x, 14 - dy, mtn)
	return ImageTexture.create_from_image(img)

func _make_plus_icon() -> ImageTexture:
	var s := 18
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fg := Color(0.88, 0.96, 1.0, 1.0)
	for y in range(3, 15):
		img.set_pixel(8, y, fg)
		img.set_pixel(9, y, fg)
	for x in range(3, 15):
		img.set_pixel(x, 8, fg)
		img.set_pixel(x, 9, fg)
	return ImageTexture.create_from_image(img)

func _load_web_url_history() -> void:
	_web_url_history.clear()
	var cfg := ConfigFile.new()
	if cfg.load(WEBVIEW_HISTORY_PATH) == OK:
		var saved = cfg.get_value("webview", "history", [])
		if saved is Array:
			for entry in saved:
				var s := str(entry).strip_edges()
				if not s.is_empty() and s != "about:blank" and s not in _web_url_history:
					_web_url_history.append(s)
					if _web_url_history.size() >= MAX_WEB_URL_HISTORY:
						break

func _save_web_url_history() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("webview", "history", _web_url_history)
	cfg.save(WEBVIEW_HISTORY_PATH)

func _record_web_url_history(url: String) -> void:
	var trimmed := url.strip_edges()
	if trimmed.is_empty() or trimmed == "about:blank":
		return
	var norm_new := trimmed.trim_suffix("/")
	for i in range(_web_url_history.size() - 1, -1, -1):
		if _web_url_history[i].trim_suffix("/") == norm_new:
			_web_url_history.remove_at(i)
	_web_url_history.push_front(trimmed)
	if _web_url_history.size() > MAX_WEB_URL_HISTORY:
		_web_url_history.resize(MAX_WEB_URL_HISTORY)
	_save_web_url_history()
	_refresh_web_history_ui()

func _close_web_history_dropdown() -> void:
	if _web_history_panel:
		_web_history_panel.visible = false
	if _web_history_btn:
		_web_history_btn.set_pressed_no_signal(false)

func _refresh_web_history_ui() -> void:
	if _web_history_list == null:
		return
	for child in _web_history_list.get_children():
		_web_history_list.remove_child(child)
		child.queue_free()
	if _web_url_history.is_empty():
		var empty := Label.new()
		empty.text = _tr("web_no_history")
		empty.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
		_web_history_list.add_child(empty)
		return
	for url in _web_url_history:
		var pick_btn := Button.new()
		pick_btn.text = url
		pick_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick_btn.clip_text = true
		pick_btn.focus_mode = Control.FOCUS_NONE
		pick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_btn.custom_minimum_size = Vector2(0, 44)
		pick_btn.pressed.connect(func():
			_web_url_input.text = url
			_close_web_history_dropdown()
			_close_web_keyboard()
			if controller:
				controller.webview_load_url(url)
		)
		_web_history_list.add_child(pick_btn)

func _get_user_guide_url() -> String:
	const BASE := "https://github.com/philpw99/PW-VR-Player/blob/main/docs/"
	if OS.get_name() == "Windows":
		return BASE + ("USER_GUIDE_WINDOWS_CN.md" if _lang == "zh" else "USER_GUIDE_WINDOWS.md")
	return BASE + ("USER_GUIDE_QUEST3_CN.md" if _lang == "zh" else "USER_GUIDE_QUEST3.md")

func _build_help_page(parent: Control) -> Control:
	var help_root := Control.new()
	help_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(help_root)

	var page := VBoxContainer.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 10)
	help_root.add_child(page)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	page.add_child(btn_row)

	var guide_btn := Button.new()
	_bind_tr(guide_btn, "help_user_guide")
	guide_btn.custom_minimum_size = Vector2(210, 46)
	guide_btn.add_theme_font_size_override("font_size", 20)
	guide_btn.pressed.connect(func(): _open_webview_url(_get_user_guide_url()))
	btn_row.add_child(guide_btn)

	_help_btn_map_btn = Button.new()
	_bind_tr(_help_btn_map_btn, "help_button_map")
	_help_btn_map_btn.toggle_mode = true
	_help_btn_map_btn.custom_minimum_size = Vector2(210, 46)
	_help_btn_map_btn.add_theme_font_size_override("font_size", 20)
	_help_btn_map_btn.pressed.connect(func(): _set_help_view(1))
	btn_row.add_child(_help_btn_map_btn)

	_help_key_map_btn = Button.new()
	_bind_tr(_help_key_map_btn, "help_key_map")
	_help_key_map_btn.toggle_mode = true
	_help_key_map_btn.custom_minimum_size = Vector2(210, 46)
	_help_key_map_btn.add_theme_font_size_override("font_size", 20)
	_help_key_map_btn.pressed.connect(func(): _set_help_view(2))
	btn_row.add_child(_help_key_map_btn)

	var btn_row2 := HBoxContainer.new()
	btn_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row2.add_theme_constant_override("separation", 14)
	page.add_child(btn_row2)

	var changelog_btn := Button.new()
	_bind_tr(changelog_btn, "help_changelog")
	changelog_btn.custom_minimum_size = Vector2(210, 44)
	changelog_btn.add_theme_font_size_override("font_size", 19)
	changelog_btn.pressed.connect(_open_changelog_popup)
	btn_row2.add_child(changelog_btn)

	var privacy_btn := Button.new()
	_bind_tr(privacy_btn, "help_privacy_claim")
	privacy_btn.custom_minimum_size = Vector2(210, 44)
	privacy_btn.add_theme_font_size_override("font_size", 19)
	privacy_btn.pressed.connect(_open_privacy_claim)
	btn_row2.add_child(privacy_btn)

	_help_card_panel = PanelContainer.new()
	_help_card_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card_style := StyleBoxFlat.new()
	card_style.bg_color = Color(0.07, 0.10, 0.15, 0.96)
	card_style.corner_radius_top_left = 12
	card_style.corner_radius_top_right = 12
	card_style.corner_radius_bottom_left = 12
	card_style.corner_radius_bottom_right = 12
	card_style.border_width_top = 1
	card_style.border_width_bottom = 1
	card_style.border_width_left = 1
	card_style.border_width_right = 1
	card_style.border_color = Color(0.28, 0.45, 0.68, 0.65)
	card_style.content_margin_left = 18
	card_style.content_margin_right = 18
	card_style.content_margin_top = 12
	card_style.content_margin_bottom = 12
	_help_card_panel.add_theme_stylebox_override("panel", card_style)
	page.add_child(_help_card_panel)

	var card_vbox := VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 10)
	_help_card_panel.add_child(card_vbox)

	_help_card_title = Label.new()
	_help_card_title.add_theme_font_size_override("font_size", 20)
	_help_card_title.add_theme_color_override("font_color", Color(0.45, 0.82, 1.0))
	card_vbox.add_child(_help_card_title)

	_help_scroll = ScrollContainer.new()
	_help_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_vbox.add_child(_help_scroll)

	var scroll_stack := VBoxContainer.new()
	scroll_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_help_scroll.add_child(scroll_stack)

	_help_btn_map_box = _build_help_map_rows([
		["bmap_trigger_k", "bmap_trigger_v"],
		["bmap_ax_k", "bmap_ax_v"],
		["bmap_by_k", "bmap_by_v"],
		["bmap_grip_k", "bmap_grip_v"],
		["bmap_stick_lr_k", "bmap_stick_lr_v"],
		["bmap_stick_ud_k", "bmap_stick_ud_v"],
		["bmap_lpinch_k", "bmap_lpinch_v"],
		["bmap_bpinch_k", "bmap_bpinch_v"],
	])
	scroll_stack.add_child(_help_btn_map_box)

	_help_key_map_box = _build_help_map_rows([
		["kmap_space_k", "kmap_space_v"],
		["kmap_lr_k", "kmap_lr_v"],
		["kmap_ctrl_lr_k", "kmap_ctrl_lr_v"],
		["kmap_ctrl_ud_k", "kmap_ctrl_ud_v"],
		["kmap_prev_k", "kmap_prev_v"],
		["kmap_next_k", "kmap_next_v"],
		["kmap_ud_k", "kmap_ud_v"],
		["kmap_home_k", "kmap_home_v"],
		["kmap_esc_k", "kmap_esc_v"],
		["kmap_enter_k", "kmap_enter_v"],
		["kmap_f1_k", "kmap_f1_v"],
		["kmap_r_k", "kmap_r_v"],
		["kmap_h_k", "kmap_h_v"],
		["kmap_p_k", "kmap_p_v"],
	])
	scroll_stack.add_child(_help_key_map_box)

	# Small floating popup window for Privacy Claim
	_privacy_panel = PanelContainer.new()
	_privacy_panel.visible = false
	_privacy_panel.anchor_left = 0.12
	_privacy_panel.anchor_right = 0.88
	_privacy_panel.anchor_top = 0.06
	_privacy_panel.anchor_bottom = 0.94
	var pp_style := StyleBoxFlat.new()
	pp_style.bg_color = Color(0.065, 0.095, 0.15, 0.98)
	pp_style.corner_radius_top_left = 14
	pp_style.corner_radius_top_right = 14
	pp_style.corner_radius_bottom_left = 14
	pp_style.corner_radius_bottom_right = 14
	pp_style.border_width_top = 2
	pp_style.border_width_bottom = 2
	pp_style.border_width_left = 2
	pp_style.border_width_right = 2
	pp_style.border_color = Color(0.35, 0.72, 1.0, 0.88)
	pp_style.content_margin_left = 20
	pp_style.content_margin_right = 20
	pp_style.content_margin_top = 14
	pp_style.content_margin_bottom = 16
	_privacy_panel.add_theme_stylebox_override("panel", pp_style)
	help_root.add_child(_privacy_panel)

	var pp_vbox := VBoxContainer.new()
	pp_vbox.add_theme_constant_override("separation", 12)
	_privacy_panel.add_child(pp_vbox)

	var pp_hdr := HBoxContainer.new()
	pp_hdr.add_theme_constant_override("separation", 10)
	pp_vbox.add_child(pp_hdr)

	_privacy_title_label = Label.new()
	_privacy_title_label.text = _tr("help_privacy_title")
	_privacy_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_privacy_title_label.add_theme_font_size_override("font_size", 20)
	_privacy_title_label.add_theme_color_override("font_color", Color(0.45, 0.82, 1.0))
	pp_hdr.add_child(_privacy_title_label)

	var pp_close := Button.new()
	_bind_tr(pp_close, "close")
	pp_close.custom_minimum_size = Vector2(104, 38)
	pp_close.pressed.connect(_close_privacy_claim)
	pp_hdr.add_child(pp_close)

	_privacy_scroll = ScrollContainer.new()
	_privacy_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_privacy_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pp_vbox.add_child(_privacy_scroll)

	_privacy_body_label = Label.new()
	_privacy_body_label.text = _tr("help_privacy_body")
	_privacy_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_privacy_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_privacy_body_label.add_theme_font_size_override("font_size", 17)
	_privacy_body_label.add_theme_color_override("font_color", Color(0.86, 0.91, 0.98))
	_privacy_scroll.add_child(_privacy_body_label)

	_set_help_view(2 if OS.get_name() == "Windows" else 1)
	return help_root

func _open_changelog_popup() -> void:
	_privacy_popup_mode = "changelog"
	if _privacy_title_label:
		_privacy_title_label.text = _tr("help_changelog_title")
	if _privacy_body_label:
		var txt := FileAccess.get_file_as_string("res://Changelog.txt").strip_edges()
		_privacy_body_label.text = txt if not txt.is_empty() else "Changelog.txt not found."
	if _privacy_panel:
		_privacy_panel.visible = true
	if _privacy_scroll:
		_privacy_scroll.scroll_vertical = 0

func _open_privacy_claim() -> void:
	_privacy_popup_mode = "privacy"
	if _privacy_title_label:
		_privacy_title_label.text = _tr("help_privacy_title")
	if _privacy_body_label:
		_privacy_body_label.text = _tr("help_privacy_body")
	if _privacy_panel:
		_privacy_panel.visible = true
	if _privacy_scroll:
		_privacy_scroll.scroll_vertical = 0

func _close_privacy_claim() -> void:
	_privacy_popup_mode = ""
	if _privacy_panel:
		_privacy_panel.visible = false

func _build_help_map_rows(pairs: Array) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 7)

	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(0.14, 0.20, 0.30, 0.96)
	pill_style.corner_radius_top_left = 8
	pill_style.corner_radius_top_right = 8
	pill_style.corner_radius_bottom_left = 8
	pill_style.corner_radius_bottom_right = 8
	pill_style.border_width_top = 1
	pill_style.border_width_bottom = 1
	pill_style.border_width_left = 1
	pill_style.border_width_right = 1
	pill_style.border_color = Color(0.34, 0.62, 0.88, 0.72)
	pill_style.content_margin_left = 12
	pill_style.content_margin_right = 12
	pill_style.content_margin_top = 5
	pill_style.content_margin_bottom = 5

	for pair in pairs:
		var row := HBoxContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_theme_constant_override("separation", 16)
		box.add_child(row)

		var pill := PanelContainer.new()
		pill.custom_minimum_size = Vector2(236, 34)
		pill.add_theme_stylebox_override("panel", pill_style)
		row.add_child(pill)

		var k_lbl := Label.new()
		_bind_tr(k_lbl, str(pair[0]))
		k_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		k_lbl.add_theme_font_size_override("font_size", 17)
		k_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0))
		pill.add_child(k_lbl)

		var v_lbl := Label.new()
		_bind_tr(v_lbl, str(pair[1]))
		v_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v_lbl.add_theme_font_size_override("font_size", 17)
		v_lbl.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96))
		row.add_child(v_lbl)

	return box

func _set_help_view(view_id: int) -> void:
	_help_active_view = view_id
	if _help_btn_map_btn:
		_help_btn_map_btn.set_pressed_no_signal(view_id == 1)
	if _help_key_map_btn:
		_help_key_map_btn.set_pressed_no_signal(view_id == 2)
	if _help_btn_map_box:
		_help_btn_map_box.visible = (view_id == 1)
	if _help_key_map_box:
		_help_key_map_box.visible = (view_id == 2)
	if _help_card_title:
		_help_card_title.text = _tr("help_btn_map_title") if view_id == 1 else _tr("help_key_map_title")
	if _help_scroll:
		_help_scroll.scroll_vertical = 0

func _open_webview_url(url: String) -> void:
	_open_webview()
	if controller:
		controller.webview_load_url(url)

func _open_webview() -> void:
	_close_history_dropdown()
	_close_url_keyboard()
	_close_smb_keyboard()
	_close_smb_add_dialog()
	_close_jf_keyboard()
	_close_emby_keyboard()
	_close_subtitle_picker()
	_close_subtitle_color_picker()
	_close_privacy_claim()
	_close_search_overlay()
	_close_confirm_delete()
	if controller:
		controller.set_webview_open(true)

func _close_webview() -> void:
	if controller:
		controller.set_webview_open(false)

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
	_close_web_history_dropdown()
	_set_web_kb_target(target)
	if _web_kb_panel:
		_web_kb_panel.visible = true
	if _web_kb_toggle_btn:
		_web_kb_toggle_btn.set_pressed_no_signal(true)

func _close_web_keyboard() -> void:
	if _web_kb_panel:
		_web_kb_panel.visible = false
	if _web_kb_toggle_btn:
		_web_kb_toggle_btn.set_pressed_no_signal(false)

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
			_delete_char_left_of_caret(_web_url_input)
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
	_close_web_history_dropdown()
	_close_web_keyboard()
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

func _on_webview_video_link_clicked(url: String) -> void:
	var trimmed := url.strip_edges()
	if trimmed.is_empty():
		return
	if _url_input and not PlayerController.is_sensitive_web_url(trimmed):
		_url_input.text = trimmed
	_record_url_history(trimmed)
	_close_webview()
	_select_tab(0)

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
				if _web_kb_panel and _web_kb_panel.visible and _web_kb_target == WebKbTarget.ADDRESS_BAR:
					_close_web_keyboard()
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

func _tr(key: String, args: Array = []) -> String:
	return I18nScript.t(_lang, key, args)

func _bind_tr(ctrl: Control, key: String) -> void:
	_i18n_bindings.append({ "node": ctrl, "key": key })
	if ctrl is Label:
		(ctrl as Label).text = _tr(key)
	elif ctrl is Button:
		(ctrl as Button).text = _tr(key)

func set_language(lang: String) -> void:
	_lang = I18nScript.normalize_lang(lang)
	if _lang_dropdown:
		var idx := I18nScript.lang_to_index(_lang)
		if _lang_dropdown.selected != idx:
			_lang_dropdown.select(idx)
	_apply_language()

func _apply_language() -> void:
	for entry in _i18n_bindings:
		var node: Variant = entry.get("node")
		if not is_instance_valid(node):
			continue
		var key: String = str(entry.get("key", ""))
		if node is Label:
			(node as Label).text = _tr(key)
		elif node is Button:
			(node as Button).text = _tr(key)

	if _passthrough_btn:
		_passthrough_btn.text = _tr("passthrough_on") if _passthrough_btn.button_pressed else _tr("passthrough_off")
	if _boundary_btn:
		_boundary_btn.text = _tr("boundary_on") if _boundary_btn.button_pressed else _tr("boundary_off")
	if _hand_tracking_btn:
		_hand_tracking_btn.text = _tr("hand_tracking_on") if _hand_tracking_btn.button_pressed else _tr("hand_tracking_off")
	if _play_btn:
		_play_btn.text = _tr("pause") if _is_playing_state else _tr("play")
	if _loop_btn:
		_loop_btn.text = _tr("loop_on") if _loop_btn.button_pressed else _tr("loop_off")
	if _sub_enable_btn:
		_sub_enable_btn.text = _tr("sub_on") if _sub_enable_btn.button_pressed else _tr("sub_off")
	if _sub_track_btn:
		_sub_track_btn.text = _tr("sub_track_n", [_embedded_sub_tracks.size()]) if _embedded_sub_tracks.size() > 1 else _tr("sub_track")
	if _sub_color_btn:
		var color_order := PlayerController.SUBTITLE_COLOR_ORDER
		for idx in range(mini(_sub_color_btn.item_count, color_order.size())):
			_sub_color_btn.set_item_text(idx, _tr("color_" + color_order[idx]))
	if not _has_loaded_title and _title_label:
		_title_label.text = _tr("no_video")
	if _last_state == "buffering" and _res_label:
		_res_label.text = _tr("buffering")
	else:
		_refresh_media_badge()
	if not _has_custom_status and _status_label:
		_status_label.text = _tr("footer_tip")
	if _smb_pass_input:
		_smb_pass_input.placeholder_text = _tr("smb_optional")
	if _smb_kb_title_label:
		_smb_kb_title_label.text = _tr("editing_fmt", [_tr(_smb_kb_active_key).trim_suffix(":")])
	if _smb_servers.is_empty():
		_refresh_smb_prev_list()
	if _jf_pass_input:
		_jf_pass_input.placeholder_text = _tr("smb_optional")
	if _jf_kb_title_label:
		_jf_kb_title_label.text = _tr("editing_fmt", [_tr(_jf_kb_active_key).trim_suffix(":")])
	if _jf_connect_btn:
		_jf_connect_btn.text = _tr("jf_disconnect") if _jf_connected else _tr("jf_connect")
	if not _jf_has_custom_status and _jf_status_label:
		_jf_status_label.text = _tr("jf_status_disconnected")
	if _emby_pass_input:
		_emby_pass_input.placeholder_text = _tr("smb_optional")
	if _emby_kb_title_label:
		_emby_kb_title_label.text = _tr("editing_fmt", [_tr(_emby_kb_active_key).trim_suffix(":")])
	if _emby_connect_btn:
		_emby_connect_btn.text = _tr("jf_disconnect") if _emby_connected else _tr("jf_connect")
	if not _emby_has_custom_status and _emby_status_label:
		_emby_status_label.text = _tr("emby_status_disconnected")
	if _dlna_scan_btn:
		_dlna_scan_btn.text = _tr("dlna_scanning") if _dlna_scanning else _tr("dlna_scan")
	if _dlna_servers.is_empty():
		_refresh_dlna_server_list()
	if _web_kb_action_btn:
		_web_kb_action_btn.text = _tr("web_go") if _web_kb_target == WebKbTarget.ADDRESS_BAR else _tr("web_enter")
	if _web_curve_btn:
		_web_curve_btn.text = _tr("mode_curve") if _web_curve_btn.button_pressed else _tr("mode_flat")
	if _help_card_title and _help_active_view > 0:
		_help_card_title.text = _tr("help_btn_map_title") if _help_active_view == 1 else _tr("help_key_map_title")
	if _privacy_panel and _privacy_panel.visible:
		if _privacy_popup_mode == "changelog":
			if _privacy_title_label:
				_privacy_title_label.text = _tr("help_changelog_title")
		elif _privacy_popup_mode == "privacy":
			if _privacy_title_label:
				_privacy_title_label.text = _tr("help_privacy_title")
			if _privacy_body_label:
				_privacy_body_label.text = _tr("help_privacy_body")

	_on_settings_changed(_last_proj, _last_sub_mode, _last_stereo, _last_swap)
	_refresh_battery_label()
	_refresh_close_video_btn()
	_refresh_history_ui()
	_refresh_web_history_ui()
	if _search_input:
		_search_input.placeholder_text = _tr("fm_search_ph")
	_refresh_sort_menu_buttons()
	_refresh_modify_ui("local")
	_refresh_modify_ui("smb")

# ==============================================================================
# FILE LIST TOOLBAR: SEARCH, SORT, MODIFY (DELETE / COPY / MOVE) & OVERLAYS
# ==============================================================================

func _make_sort_menu_btn() -> MenuButton:
	var mb := MenuButton.new()
	mb.text = _tr("fm_sort")
	mb.icon = _make_sort_icon()
	mb.flat = false
	mb.switch_on_hover = false
	mb.focus_mode = Control.FOCUS_NONE
	mb.add_theme_constant_override("h_separation", 6)
	mb.add_theme_font_size_override("font_size", 16)
	mb.custom_minimum_size = Vector2(88, 38)
	var popup := mb.get_popup()
	popup.add_theme_font_size_override("font_size", 17)
	popup.id_pressed.connect(_on_file_sort_selected)
	_sort_menu_btns.append(mb)
	_populate_sort_popup(mb)
	return mb

func _populate_sort_popup(mb: MenuButton) -> void:
	if not is_instance_valid(mb):
		return
	mb.text = _tr("fm_sort")
	var popup := mb.get_popup()
	popup.clear()
	for i in range(FILE_SORT_MODES.size()):
		var mode: String = FILE_SORT_MODES[i]
		popup.add_radio_check_item(_tr("fm_sort_" + mode), i)
		popup.set_item_checked(i, mode == _file_sort_mode)

func _refresh_sort_menu_buttons() -> void:
	for mb in _sort_menu_btns:
		if is_instance_valid(mb):
			_populate_sort_popup(mb)

func _on_file_sort_selected(id: int) -> void:
	if id < 0 or id >= FILE_SORT_MODES.size():
		return
	var mode: String = FILE_SORT_MODES[id]
	if _file_sort_mode == mode:
		return
	_file_sort_mode = mode
	_refresh_sort_menu_buttons()
	if controller:
		controller.set_file_sort_mode(mode)
	if _win_local_has_items:
		_render_win_local_file_list(_win_local_last_items, 0)
	if _smb_has_items:
		_render_smb_file_list(_smb_last_items, 0)
	if _dlna_has_items:
		_render_dlna_file_list(_dlna_last_items, 0)

func _sort_file_list_items(items: Array) -> Array:
	var dirs: Array = []
	var files: Array = []
	for item in items:
		if not (item is Dictionary):
			continue
		if bool(item.get("is_dir", false)):
			dirs.append(item)
		else:
			files.append(item)

	var mode := _file_sort_mode
	var cmp_dirs := func(a: Dictionary, b: Dictionary) -> bool:
		var na := str(a.get("name", "")).to_lower()
		var nb := str(b.get("name", "")).to_lower()
		if mode == "name_desc":
			return na > nb
		if mode == "date_desc":
			var ma := int(a.get("mtime", 0))
			var mb := int(b.get("mtime", 0))
			return (ma > mb) if ma != mb else (na < nb)
		if mode == "date_asc":
			var ma := int(a.get("mtime", 0))
			var mb := int(b.get("mtime", 0))
			return (ma < mb) if ma != mb else (na < nb)
		return na < nb

	var cmp_files := func(a: Dictionary, b: Dictionary) -> bool:
		var na := str(a.get("name", "")).to_lower()
		var nb := str(b.get("name", "")).to_lower()
		if mode == "name_desc":
			return na > nb
		if mode == "date_desc":
			var ma := int(a.get("mtime", 0))
			var mb := int(b.get("mtime", 0))
			return (ma > mb) if ma != mb else (na < nb)
		if mode == "date_asc":
			var ma := int(a.get("mtime", 0))
			var mb := int(b.get("mtime", 0))
			return (ma < mb) if ma != mb else (na < nb)
		if mode == "size_desc":
			var sa := int(a.get("size", 0))
			var sb := int(b.get("size", 0))
			return (sa > sb) if sa != sb else (na < nb)
		if mode == "size_asc":
			var sa := int(a.get("size", 0))
			var sb := int(b.get("size", 0))
			return (sa < sb) if sa != sb else (na < nb)
		return na < nb

	dirs.sort_custom(cmp_dirs)
	files.sort_custom(cmp_files)
	var combined: Array = []
	combined.append_array(dirs)
	combined.append_array(files)
	return combined

func _format_file_size(size_bytes: int) -> String:
	if size_bytes >= 1073741824:
		return "%.2f GB" % (float(size_bytes) / 1073741824.0)
	if size_bytes >= 1048576:
		return "%.1f MB" % (float(size_bytes) / 1048576.0)
	if size_bytes >= 1024:
		return "%.0f KB" % (float(size_bytes) / 1024.0)
	return "%d B" % maxi(0, size_bytes)

func _norm_match_key(raw: String) -> String:
	var s := raw.strip_edges().replace("\\", "/")
	while s.length() > 3 and s.ends_with("/"):
		s = s.left(s.length() - 1)
	return s.to_lower()

func _clear_search_highlight() -> void:
	_search_highlight_source = ""
	_search_highlight_key = ""
	_search_scroll_target = null
	_search_scroll_container = null
	_search_scroll_frames = 0

func _schedule_search_scroll(sc: ScrollContainer, target_ctrl: Control) -> void:
	_search_scroll_container = sc
	_search_scroll_target = target_ctrl
	_search_scroll_frames = 4

func _get_search_match_row_styles(with_sub_margin: bool) -> Dictionary:
	var styles: Dictionary = {}
	if theme == null:
		return styles
	for st_name in ["normal", "hover", "pressed", "focus"]:
		var base := theme.get_stylebox(st_name, "Button")
		if base is StyleBoxFlat:
			var sb := base.duplicate() as StyleBoxFlat
			if st_name == "normal":
				sb.bg_color = Color(0.42, 0.30, 0.08, 0.98)
				sb.border_color = Color(1.0, 0.82, 0.28, 1.0)
			elif st_name == "hover" or st_name == "focus":
				sb.bg_color = Color(0.52, 0.38, 0.12, 1.0)
				sb.border_color = Color(1.0, 0.90, 0.45, 1.0)
			else:
				sb.bg_color = Color(0.48, 0.34, 0.10, 1.0)
				sb.border_color = Color(1.0, 0.92, 0.55, 1.0)
			sb.border_width_left = 5
			sb.border_width_top = 2
			sb.border_width_right = 2
			sb.border_width_bottom = 2
			if with_sub_margin:
				sb.content_margin_right = 50.0
			styles[st_name] = sb
	return styles

func _apply_search_match_highlight(btn: Button, source: String, candidates: Array) -> bool:
	if btn == null or _search_highlight_source != source or _search_highlight_key.is_empty():
		return false
	var matched := false
	for cand in candidates:
		var ck := _norm_match_key(str(cand))
		if not ck.is_empty() and ck == _search_highlight_key:
			matched = true
			break
	if not matched:
		return false
	var has_sub := bool(btn.get_meta("has_sub_badge", false))
	var styles := _get_search_match_row_styles(has_sub)
	for st_name in styles.keys():
		btn.add_theme_stylebox_override(st_name, styles[st_name])
	btn.add_theme_color_override("font_color", Color(1.0, 0.97, 0.84))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 0.92))
	btn.set_meta("is_search_highlighted", true)
	return true

func _build_modify_action_bar(source: String) -> PanelContainer:
	var bar := PanelContainer.new()
	bar.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.14, 0.22, 0.96)
	st.corner_radius_top_left = 8
	st.corner_radius_top_right = 8
	st.corner_radius_bottom_left = 8
	st.corner_radius_bottom_right = 8
	st.border_width_top = 1
	st.border_width_bottom = 1
	st.border_width_left = 1
	st.border_width_right = 1
	st.border_color = Color(0.35, 0.72, 1.0, 0.82)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	bar.add_theme_stylebox_override("panel", st)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 8)
	bar.add_child(hbox)

	var sel_all_btn := Button.new()
	sel_all_btn.text = _tr("fm_select_all")
	sel_all_btn.focus_mode = Control.FOCUS_NONE
	sel_all_btn.add_theme_font_size_override("font_size", 15)
	sel_all_btn.custom_minimum_size = Vector2(108, 36)
	sel_all_btn.pressed.connect(func(): _toggle_select_all(source))
	hbox.add_child(sel_all_btn)

	var sel_lbl := Label.new()
	sel_lbl.text = _tr("fm_selected_n", [0])
	sel_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel_lbl.clip_text = true
	sel_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sel_lbl.add_theme_font_size_override("font_size", 15)
	sel_lbl.add_theme_color_override("font_color", Color(0.76, 0.88, 1.0))
	hbox.add_child(sel_lbl)

	var copy_btn := Button.new()
	_bind_tr(copy_btn, "fm_copy")
	copy_btn.focus_mode = Control.FOCUS_NONE
	copy_btn.add_theme_font_size_override("font_size", 15)
	copy_btn.custom_minimum_size = Vector2(88, 36)
	copy_btn.disabled = true
	copy_btn.pressed.connect(func(): _start_clipboard_op(source, "copy"))
	hbox.add_child(copy_btn)

	var move_btn := Button.new()
	_bind_tr(move_btn, "fm_move")
	move_btn.focus_mode = Control.FOCUS_NONE
	move_btn.add_theme_font_size_override("font_size", 15)
	move_btn.custom_minimum_size = Vector2(88, 36)
	move_btn.disabled = true
	move_btn.pressed.connect(func(): _start_clipboard_op(source, "move"))
	hbox.add_child(move_btn)

	var del_btn := Button.new()
	_bind_tr(del_btn, "fm_delete")
	del_btn.focus_mode = Control.FOCUS_NONE
	del_btn.add_theme_font_size_override("font_size", 15)
	del_btn.custom_minimum_size = Vector2(92, 36)
	del_btn.disabled = true
	_style_danger_button(del_btn)
	del_btn.pressed.connect(func(): _open_confirm_delete(source))
	hbox.add_child(del_btn)

	var done_btn := Button.new()
	_bind_tr(done_btn, "fm_done")
	done_btn.focus_mode = Control.FOCUS_NONE
	done_btn.add_theme_font_size_override("font_size", 15)
	done_btn.custom_minimum_size = Vector2(80, 36)
	done_btn.pressed.connect(func(): _set_modify_mode(source, false))
	hbox.add_child(done_btn)

	if source == "local":
		_local_modify_bar = bar
		_local_sel_all_btn = sel_all_btn
		_local_sel_lbl = sel_lbl
		_local_copy_btn = copy_btn
		_local_move_btn = move_btn
		_local_del_btn = del_btn
	else:
		_smb_modify_bar = bar
		_smb_sel_all_btn = sel_all_btn
		_smb_sel_lbl = sel_lbl
		_smb_copy_btn = copy_btn
		_smb_move_btn = move_btn
		_smb_del_btn = del_btn
	return bar

func _build_clipboard_bar(source: String) -> PanelContainer:
	var bar := PanelContainer.new()
	bar.visible = false
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.10, 0.21, 0.28, 0.98)
	st.corner_radius_top_left = 8
	st.corner_radius_top_right = 8
	st.corner_radius_bottom_left = 8
	st.corner_radius_bottom_right = 8
	st.border_width_top = 1
	st.border_width_bottom = 1
	st.border_width_left = 1
	st.border_width_right = 1
	st.border_color = Color(0.38, 0.86, 1.0, 0.92)
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 5
	st.content_margin_bottom = 5
	bar.add_theme_stylebox_override("panel", st)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	bar.add_child(hbox)

	var clip_lbl := Label.new()
	clip_lbl.text = ""
	clip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_lbl.clip_text = true
	clip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clip_lbl.add_theme_font_size_override("font_size", 15)
	clip_lbl.add_theme_color_override("font_color", Color(0.86, 0.96, 1.0))
	hbox.add_child(clip_lbl)

	var paste_btn := Button.new()
	_bind_tr(paste_btn, "fm_paste_here")
	paste_btn.focus_mode = Control.FOCUS_NONE
	paste_btn.add_theme_font_size_override("font_size", 15)
	paste_btn.custom_minimum_size = Vector2(124, 36)
	var pst_norm := StyleBoxFlat.new()
	pst_norm.bg_color = Color(0.14, 0.44, 0.34, 0.96)
	pst_norm.corner_radius_top_left = 8
	pst_norm.corner_radius_top_right = 8
	pst_norm.corner_radius_bottom_left = 8
	pst_norm.corner_radius_bottom_right = 8
	pst_norm.border_width_top = 1
	pst_norm.border_width_bottom = 1
	pst_norm.border_width_left = 1
	pst_norm.border_width_right = 1
	pst_norm.border_color = Color(0.40, 0.92, 0.72, 0.92)
	pst_norm.content_margin_left = 12
	pst_norm.content_margin_right = 12
	pst_norm.content_margin_top = 6
	pst_norm.content_margin_bottom = 6
	var pst_hov := pst_norm.duplicate() as StyleBoxFlat
	pst_hov.bg_color = Color(0.18, 0.56, 0.44, 1.0)
	paste_btn.add_theme_stylebox_override("normal", pst_norm)
	paste_btn.add_theme_stylebox_override("hover", pst_hov)
	paste_btn.add_theme_stylebox_override("pressed", pst_hov)
	paste_btn.pressed.connect(func(): _execute_clipboard_paste(source))
	hbox.add_child(paste_btn)

	var cancel_btn := Button.new()
	_bind_tr(cancel_btn, "fm_cancel")
	cancel_btn.focus_mode = Control.FOCUS_NONE
	cancel_btn.add_theme_font_size_override("font_size", 15)
	cancel_btn.custom_minimum_size = Vector2(88, 36)
	cancel_btn.pressed.connect(_clear_clipboard)
	hbox.add_child(cancel_btn)

	if source == "local":
		_local_clip_bar = bar
		_local_clip_lbl = clip_lbl
		_local_paste_btn = paste_btn
	else:
		_smb_clip_bar = bar
		_smb_clip_lbl = clip_lbl
		_smb_paste_btn = paste_btn
	return bar

func _style_danger_button(btn: Button) -> void:
	var norm := StyleBoxFlat.new()
	norm.bg_color = Color(0.48, 0.14, 0.16, 0.96)
	norm.corner_radius_top_left = 8
	norm.corner_radius_top_right = 8
	norm.corner_radius_bottom_left = 8
	norm.corner_radius_bottom_right = 8
	norm.border_width_top = 1
	norm.border_width_bottom = 1
	norm.border_width_left = 1
	norm.border_width_right = 1
	norm.border_color = Color(0.96, 0.42, 0.44, 0.92)
	norm.content_margin_left = 12
	norm.content_margin_right = 12
	norm.content_margin_top = 6
	norm.content_margin_bottom = 6
	var hov := norm.duplicate() as StyleBoxFlat
	hov.bg_color = Color(0.62, 0.18, 0.20, 1.0)
	var dis := norm.duplicate() as StyleBoxFlat
	dis.bg_color = Color(0.22, 0.14, 0.16, 0.55)
	dis.border_color = Color(0.42, 0.24, 0.26, 0.45)
	btn.add_theme_stylebox_override("normal", norm)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", hov)
	btn.add_theme_stylebox_override("disabled", dis)

func _set_modify_mode(source: String, enabled: bool) -> void:
	if source == "local":
		_local_modify_mode = enabled
		if not enabled:
			_local_selected.clear()
		if _local_modify_btn:
			_local_modify_btn.set_pressed_no_signal(enabled)
		_refresh_modify_ui("local")
		if _win_local_has_items:
			var sc_y := _lib_scroll.scroll_vertical if _lib_scroll else 0
			_render_win_local_file_list(_win_local_last_items, sc_y)
	elif source == "smb":
		if enabled and _smb_cur_share.is_empty():
			enabled = false
		_smb_modify_mode = enabled
		if not enabled:
			_smb_selected.clear()
		if _smb_modify_btn:
			_smb_modify_btn.set_pressed_no_signal(enabled)
		_refresh_modify_ui("smb")
		if _smb_has_items:
			var sc_y := _smb_file_scroll.scroll_vertical if _smb_file_scroll else 0
			_render_smb_file_list(_smb_last_items, sc_y)

func _get_selectable_items(source: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if source == "local":
		for item in _win_local_last_items:
			if not (item is Dictionary):
				continue
			var d: Dictionary = item
			var nm := str(d.get("name", ""))
			var is_dir := bool(d.get("is_dir", false))
			var is_img := (not is_dir) and (bool(d.get("is_image", false)) or PlayerController.is_image_path(nm))
			if is_img and not _show_images:
				continue
			var p := str(d.get("path", ""))
			var fp := str(d.get("file_path", p))
			var uri := str(d.get("uri", p))
			var target_p := fp if not fp.is_empty() else p
			var key := _norm_match_key(target_p if not target_p.is_empty() else uri)
			if not key.is_empty():
				out.append({
					"key": key,
					"desc": { "name": nm, "path": p, "file_path": fp, "uri": uri, "is_dir": is_dir },
				})
	elif source == "smb" and not _smb_cur_share.is_empty():
		for item in _smb_last_items:
			if not (item is Dictionary):
				continue
			var d: Dictionary = item
			var nm := str(d.get("name", ""))
			var is_dir := bool(d.get("is_dir", false))
			var is_img := (not is_dir) and (bool(d.get("is_image", false)) or PlayerController.is_image_path(nm))
			if is_img and not _show_images:
				continue
			var sh := str(d.get("share", _smb_cur_share))
			var p := str(d.get("path", ""))
			if p.is_empty():
				continue
			var key := _norm_match_key(sh + "/" + p)
			out.append({
				"key": key,
				"desc": { "name": nm, "share": sh, "path": p, "is_dir": is_dir },
			})
	return out

func _toggle_select_all(source: String) -> void:
	var selectable := _get_selectable_items(source)
	var sel_dict: Dictionary = _local_selected if source == "local" else _smb_selected
	var all_selected := (not selectable.is_empty()) and (sel_dict.size() >= selectable.size())
	sel_dict.clear()
	if not all_selected:
		for entry in selectable:
			sel_dict[str(entry["key"])] = entry["desc"]
	_refresh_modify_ui(source)
	if source == "local" and _win_local_has_items:
		var sc_y := _lib_scroll.scroll_vertical if _lib_scroll else 0
		_render_win_local_file_list(_win_local_last_items, sc_y)
	elif source == "smb" and _smb_has_items:
		var sc_y := _smb_file_scroll.scroll_vertical if _smb_file_scroll else 0
		_render_smb_file_list(_smb_last_items, sc_y)

func _refresh_modify_ui(source: String) -> void:
	if source == "local":
		if _local_modify_btn:
			_local_modify_btn.text = _tr("fm_done") if _local_modify_mode else _tr("fm_modify")
		if _local_modify_bar:
			_local_modify_bar.visible = _local_modify_mode
		var cnt := _local_selected.size()
		var total := _get_selectable_items("local").size()
		if _local_sel_lbl:
			_local_sel_lbl.text = _tr("fm_selected_n", [cnt])
		if _local_sel_all_btn:
			_local_sel_all_btn.text = _tr("fm_clear_sel") if (total > 0 and cnt >= total) else _tr("fm_select_all")
			_local_sel_all_btn.disabled = (total == 0 or _fm_op_busy)
		var no_act := (cnt == 0 or _fm_op_busy)
		if _local_copy_btn:
			_local_copy_btn.disabled = no_act
		if _local_move_btn:
			_local_move_btn.disabled = no_act
		if _local_del_btn:
			_local_del_btn.disabled = no_act
		var has_clip := (_fm_clip_source == "local" and not _fm_clip_items.is_empty())
		if _local_clip_bar:
			_local_clip_bar.visible = has_clip
		if has_clip and _local_clip_lbl:
			var ckey := "fm_clip_move" if _fm_clip_op == "move" else "fm_clip_copy"
			_local_clip_lbl.text = _tr(ckey, [_fm_clip_items.size()])
		if _local_paste_btn:
			_local_paste_btn.disabled = (_fm_op_busy or _win_local_cur_dir.is_empty())
	elif source == "smb":
		if _smb_modify_btn:
			_smb_modify_btn.text = _tr("fm_done") if _smb_modify_mode else _tr("fm_modify")
		if _smb_modify_bar:
			_smb_modify_bar.visible = (_smb_modify_mode and not _smb_cur_share.is_empty())
		var cnt := _smb_selected.size()
		var total := _get_selectable_items("smb").size()
		if _smb_sel_lbl:
			_smb_sel_lbl.text = _tr("fm_selected_n", [cnt])
		if _smb_sel_all_btn:
			_smb_sel_all_btn.text = _tr("fm_clear_sel") if (total > 0 and cnt >= total) else _tr("fm_select_all")
			_smb_sel_all_btn.disabled = (total == 0 or _fm_op_busy)
		var no_act := (cnt == 0 or _fm_op_busy)
		if _smb_copy_btn:
			_smb_copy_btn.disabled = no_act
		if _smb_move_btn:
			_smb_move_btn.disabled = no_act
		if _smb_del_btn:
			_smb_del_btn.disabled = no_act
		var has_clip := (_fm_clip_source == "smb" and not _fm_clip_items.is_empty())
		if _smb_clip_bar:
			_smb_clip_bar.visible = has_clip
		if has_clip and _smb_clip_lbl:
			var ckey := "fm_clip_move" if _fm_clip_op == "move" else "fm_clip_copy"
			_smb_clip_lbl.text = _tr(ckey, [_fm_clip_items.size()])
		if _smb_paste_btn:
			_smb_paste_btn.disabled = (_fm_op_busy or _smb_cur_share.is_empty())

func _start_clipboard_op(source: String, op: String) -> void:
	var sel_dict: Dictionary = _local_selected if source == "local" else _smb_selected
	if sel_dict.is_empty():
		return
	_fm_clip_source = source
	_fm_clip_op = op
	_fm_clip_items = sel_dict.values().duplicate(true)
	if source == "smb":
		_fm_clip_smb_server = _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
		_fm_clip_smb_user = _smb_cur_user
		_fm_clip_smb_pass = _smb_cur_pass
	# Exit Modify mode so the user can browse freely to the destination folder and click Paste Here.
	_set_modify_mode(source, false)
	_refresh_modify_ui("local")
	_refresh_modify_ui("smb")

func _clear_clipboard() -> void:
	_fm_clip_source = ""
	_fm_clip_op = ""
	_fm_clip_items.clear()
	_refresh_modify_ui("local")
	_refresh_modify_ui("smb")

func _execute_clipboard_paste(source: String) -> void:
	if _fm_op_busy or controller == null or _fm_clip_source != source or _fm_clip_items.is_empty():
		return
	var op := _fm_clip_op
	var items := _fm_clip_items.duplicate(true)
	_fm_op_busy = true
	_refresh_modify_ui(source)
	var work_key := "fm_working_move" if op == "move" else "fm_working_copy"
	if _status_label:
		_has_custom_status = true
		_status_label.text = _tr(work_key, [items.size()])
	if source == "local":
		controller.run_local_file_op(op, items, _win_local_cur_dir)
	elif source == "smb":
		var srv := _smb_cur_host if not _smb_cur_host.is_empty() else _fm_clip_smb_server
		var usr := _smb_cur_user if not _smb_cur_server.is_empty() else _fm_clip_smb_user
		var pwd := _smb_cur_pass if not _smb_cur_server.is_empty() else _fm_clip_smb_pass
		controller.run_smb_file_op(op, srv, usr, pwd, items, _smb_cur_share, _smb_cur_path)

func _open_confirm_delete(source: String) -> void:
	var sel_dict: Dictionary = _local_selected if source == "local" else _smb_selected
	if sel_dict.is_empty() or _confirm_del_panel == null:
		return
	_confirm_del_source = source
	_confirm_del_items = sel_dict.values().duplicate(true)
	if _confirm_del_title:
		_confirm_del_title.text = _tr("fm_confirm_del_title")
	if _confirm_del_msg:
		_confirm_del_msg.text = _tr("fm_confirm_del_msg", [_confirm_del_items.size()])
	if _confirm_del_preview:
		var lines: Array[String] = []
		var max_show := mini(5, _confirm_del_items.size())
		for i in range(max_show):
			var it: Dictionary = _confirm_del_items[i]
			var prefix := "📁 " if bool(it.get("is_dir", false)) else "📄 "
			lines.append(prefix + str(it.get("name", "")))
		if _confirm_del_items.size() > max_show:
			lines.append("… +%d" % (_confirm_del_items.size() - max_show))
		_confirm_del_preview.text = "\n".join(lines)
	_confirm_del_panel.visible = true

func _close_confirm_delete() -> void:
	if _confirm_del_panel:
		_confirm_del_panel.visible = false
	_confirm_del_source = ""
	_confirm_del_items.clear()

func _execute_confirmed_delete() -> void:
	if _fm_op_busy or controller == null or _confirm_del_items.is_empty():
		_close_confirm_delete()
		return
	var source := _confirm_del_source
	var items := _confirm_del_items.duplicate(true)
	_close_confirm_delete()
	_fm_op_busy = true
	_refresh_modify_ui(source)
	if _status_label:
		_has_custom_status = true
		_status_label.text = _tr("fm_working_delete", [items.size()])
	if source == "local":
		controller.run_local_file_op("delete", items, "")
	elif source == "smb":
		var srv := _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
		controller.run_smb_file_op("delete", srv, _smb_cur_user, _smb_cur_pass, items, _smb_cur_share, _smb_cur_path)

func _on_file_op_completed(result: Dictionary) -> void:
	_fm_op_busy = false
	var op := str(result.get("op", ""))
	var source := str(result.get("source", ""))
	var ok := bool(result.get("ok", false))
	var count := int(result.get("count", 0))
	var err := str(result.get("error", ""))
	if ok:
		if source == "local":
			_local_selected.clear()
		elif source == "smb":
			_smb_selected.clear()
		if op == "copy" or op == "move":
			_fm_clip_source = ""
			_fm_clip_op = ""
			_fm_clip_items.clear()
		var done_key := "fm_done_" + op
		var msg := _tr(done_key, [count])
		if not err.is_empty():
			msg += " (%s)" % err
		if _status_label:
			_has_custom_status = true
			_status_label.text = msg
	else:
		if _status_label:
			_has_custom_status = true
			_status_label.text = "Error: " + (err if not err.is_empty() else "File operation failed")
		if bool(result.get("needs_all_files_permission", false)) and controller:
			controller.request_all_files_permission()
	_refresh_modify_ui("local")
	_refresh_modify_ui("smb")
	# Reload active directory so list matches disk/share state immediately.
	if source == "local" and not _win_local_cur_dir.is_empty():
		_win_open_local_dir(_win_local_cur_dir, true)
	elif source == "smb":
		var srv := _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
		if not srv.is_empty():
			_smb_connect(srv, _smb_cur_user, _smb_cur_pass, _smb_cur_share, _smb_cur_path, true)

func _build_file_manager_overlays() -> void:
	# --- 1. Root-Level Search Overlay ---
	_search_panel = PanelContainer.new()
	_search_panel.visible = false
	_search_panel.z_index = 10
	_search_panel.anchor_left = 0.06
	_search_panel.anchor_right = 0.94
	_search_panel.anchor_top = 0.05
	_search_panel.anchor_bottom = 0.95
	var sp_style := StyleBoxFlat.new()
	sp_style.bg_color = Color(0.065, 0.095, 0.145, 0.99)
	sp_style.corner_radius_top_left = 14
	sp_style.corner_radius_top_right = 14
	sp_style.corner_radius_bottom_left = 14
	sp_style.corner_radius_bottom_right = 14
	sp_style.border_width_top = 2
	sp_style.border_width_bottom = 2
	sp_style.border_width_left = 2
	sp_style.border_width_right = 2
	sp_style.border_color = Color(0.38, 0.78, 1.0, 0.92)
	sp_style.content_margin_left = 18
	sp_style.content_margin_right = 18
	sp_style.content_margin_top = 14
	sp_style.content_margin_bottom = 14
	_search_panel.add_theme_stylebox_override("panel", sp_style)
	add_child(_search_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_search_panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vbox.add_child(hdr)

	_search_title_lbl = Label.new()
	_bind_tr(_search_title_lbl, "fm_search_title")
	_search_title_lbl.add_theme_font_size_override("font_size", 22)
	_search_title_lbl.add_theme_color_override("font_color", Color(0.50, 0.85, 1.0))
	hdr.add_child(_search_title_lbl)

	_search_scope_lbl = Label.new()
	_search_scope_lbl.text = ""
	_search_scope_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_scope_lbl.clip_text = true
	_search_scope_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_search_scope_lbl.add_theme_font_size_override("font_size", 16)
	_search_scope_lbl.add_theme_color_override("font_color", Color(0.68, 0.78, 0.90))
	hdr.add_child(_search_scope_lbl)

	var close_btn := Button.new()
	_bind_tr(close_btn, "close")
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.custom_minimum_size = Vector2(96, 40)
	close_btn.pressed.connect(_close_search_overlay)
	hdr.add_child(close_btn)

	# Query input bar
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 8)
	vbox.add_child(q_row)

	_search_input = LineEdit.new()
	_search_input.placeholder_text = _tr("fm_search_ph")
	_search_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_input.custom_minimum_size = Vector2(0, 46)
	_search_input.text_submitted.connect(func(_txt: String): _execute_file_search())
	_search_input.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
			_set_search_keyboard_visible(true)
	)
	q_row.add_child(_search_input)

	_search_kb_toggle_btn = Button.new()
	_search_kb_toggle_btn.icon = _make_keyboard_icon()
	_search_kb_toggle_btn.toggle_mode = true
	_search_kb_toggle_btn.focus_mode = Control.FOCUS_NONE
	_search_kb_toggle_btn.custom_minimum_size = Vector2(54, 46)
	_search_kb_toggle_btn.toggled.connect(func(on: bool): _set_search_keyboard_visible(on))
	q_row.add_child(_search_kb_toggle_btn)

	var q_clear := Button.new()
	_bind_tr(q_clear, "clear")
	q_clear.focus_mode = Control.FOCUS_NONE
	q_clear.custom_minimum_size = Vector2(82, 46)
	q_clear.pressed.connect(func():
		if _search_input:
			_search_input.text = ""
			_search_input.grab_focus()
	)
	q_row.add_child(q_clear)

	_search_go_btn = Button.new()
	_bind_tr(_search_go_btn, "fm_search")
	_search_go_btn.icon = _make_search_icon()
	_search_go_btn.add_theme_constant_override("h_separation", 6)
	_search_go_btn.focus_mode = Control.FOCUS_NONE
	_search_go_btn.custom_minimum_size = Vector2(124, 46)
	_search_go_btn.pressed.connect(_execute_file_search)
	q_row.add_child(_search_go_btn)

	_search_status_lbl = Label.new()
	_search_status_lbl.text = _tr("fm_search_hint")
	_search_status_lbl.add_theme_font_size_override("font_size", 16)
	_search_status_lbl.add_theme_color_override("font_color", Color(0.72, 0.84, 0.96))
	vbox.add_child(_search_status_lbl)

	# Results area
	var res_box := PanelContainer.new()
	res_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rb_style := StyleBoxFlat.new()
	rb_style.bg_color = Color(0.05, 0.08, 0.12, 0.96)
	rb_style.corner_radius_top_left = 10
	rb_style.corner_radius_top_right = 10
	rb_style.corner_radius_bottom_left = 10
	rb_style.corner_radius_bottom_right = 10
	rb_style.border_width_top = 1
	rb_style.border_width_bottom = 1
	rb_style.border_width_left = 1
	rb_style.border_width_right = 1
	rb_style.border_color = Color(0.28, 0.42, 0.58, 0.85)
	rb_style.content_margin_left = 10
	rb_style.content_margin_right = 10
	rb_style.content_margin_top = 8
	rb_style.content_margin_bottom = 8
	res_box.add_theme_stylebox_override("panel", rb_style)
	vbox.add_child(res_box)

	_search_results_scroll = ScrollContainer.new()
	_search_results_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_results_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_search_results_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	res_box.add_child(_search_results_scroll)

	_search_results_list = VBoxContainer.new()
	_search_results_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_results_list.add_theme_constant_override("separation", 6)
	_search_results_scroll.add_child(_search_results_list)

	# Compact on-screen VR keyboard inside Search overlay
	_search_kb_panel = PanelContainer.new()
	_search_kb_panel.visible = false
	var skb_style := StyleBoxFlat.new()
	skb_style.bg_color = Color(0.08, 0.11, 0.17, 0.98)
	skb_style.corner_radius_top_left = 10
	skb_style.corner_radius_top_right = 10
	skb_style.corner_radius_bottom_left = 10
	skb_style.corner_radius_bottom_right = 10
	skb_style.border_width_top = 1
	skb_style.border_width_bottom = 1
	skb_style.border_width_left = 1
	skb_style.border_width_right = 1
	skb_style.border_color = Color(0.32, 0.68, 0.96, 0.82)
	skb_style.content_margin_left = 8
	skb_style.content_margin_right = 8
	skb_style.content_margin_top = 6
	skb_style.content_margin_bottom = 6
	_search_kb_panel.add_theme_stylebox_override("panel", skb_style)
	vbox.add_child(_search_kb_panel)

	var kb_vbox := VBoxContainer.new()
	kb_vbox.add_theme_constant_override("separation", 5)
	_search_kb_panel.add_child(kb_vbox)

	var s_rows := [
		["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "_"],
		["q", "w", "e", "r", "t", "y", "u", "i", "o", "p", ".", "⌫"],
		["a", "s", "d", "f", "g", "h", "j", "k", "l", " ", "⏎"],
		["SHIFT", "z", "x", "c", "v", "b", "n", "m", "(", ")", "Hide"]
	]
	for r in s_rows:
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 5)
		kb_vbox.add_child(hbox)
		for key_label in r:
			var kb := Button.new()
			kb.text = "Space" if key_label == " " else key_label
			kb.focus_mode = Control.FOCUS_NONE
			kb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			kb.custom_minimum_size = Vector2(0, 42)
			if key_label == "SHIFT":
				kb.toggle_mode = true
				kb.toggled.connect(func(on: bool):
					for lb in _search_kb_letter_btns:
						lb.text = lb.text.to_upper() if on else lb.text.to_lower()
				)
			elif key_label == "⌫":
				kb.pressed.connect(func():
					if _search_input:
						_delete_char_left_of_caret(_search_input)
				)
			elif key_label == "⏎":
				kb.pressed.connect(_execute_file_search)
			elif key_label == "Hide":
				kb.pressed.connect(func(): _set_search_keyboard_visible(false))
			elif key_label == " ":
				kb.pressed.connect(func():
					if _search_input:
						_search_input.grab_focus()
						_search_input.insert_text_at_caret(" ")
				)
			else:
				if key_label.length() == 1 and key_label >= "a" and key_label <= "z":
					_search_kb_letter_btns.append(kb)
				kb.pressed.connect(func():
					if _search_input:
						_search_input.grab_focus()
						_search_input.insert_text_at_caret(kb.text)
				)
			hbox.add_child(kb)

	# --- 2. Root-Level Confirm Delete Dialog ---
	_confirm_del_panel = PanelContainer.new()
	_confirm_del_panel.visible = false
	_confirm_del_panel.z_index = 12
	_confirm_del_panel.anchor_left = 0.22
	_confirm_del_panel.anchor_right = 0.78
	_confirm_del_panel.anchor_top = 0.22
	_confirm_del_panel.anchor_bottom = 0.78
	var cd_style := StyleBoxFlat.new()
	cd_style.bg_color = Color(0.08, 0.09, 0.13, 0.99)
	cd_style.corner_radius_top_left = 14
	cd_style.corner_radius_top_right = 14
	cd_style.corner_radius_bottom_left = 14
	cd_style.corner_radius_bottom_right = 14
	cd_style.border_width_top = 2
	cd_style.border_width_bottom = 2
	cd_style.border_width_left = 2
	cd_style.border_width_right = 2
	cd_style.border_color = Color(0.95, 0.36, 0.38, 0.95)
	cd_style.content_margin_left = 22
	cd_style.content_margin_right = 22
	cd_style.content_margin_top = 18
	cd_style.content_margin_bottom = 18
	_confirm_del_panel.add_theme_stylebox_override("panel", cd_style)
	add_child(_confirm_del_panel)

	var cd_vbox := VBoxContainer.new()
	cd_vbox.add_theme_constant_override("separation", 12)
	_confirm_del_panel.add_child(cd_vbox)

	_confirm_del_title = Label.new()
	_confirm_del_title.text = _tr("fm_confirm_del_title")
	_confirm_del_title.add_theme_font_size_override("font_size", 22)
	_confirm_del_title.add_theme_color_override("font_color", Color(1.0, 0.56, 0.56))
	cd_vbox.add_child(_confirm_del_title)

	_confirm_del_msg = Label.new()
	_confirm_del_msg.text = ""
	_confirm_del_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_del_msg.add_theme_font_size_override("font_size", 18)
	_confirm_del_msg.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	cd_vbox.add_child(_confirm_del_msg)

	_confirm_del_preview = Label.new()
	_confirm_del_preview.text = ""
	_confirm_del_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_confirm_del_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_del_preview.add_theme_font_size_override("font_size", 16)
	_confirm_del_preview.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92))
	cd_vbox.add_child(_confirm_del_preview)

	var cd_btns := HBoxContainer.new()
	cd_btns.add_theme_constant_override("separation", 14)
	cd_btns.alignment = BoxContainer.ALIGNMENT_END
	cd_vbox.add_child(cd_btns)

	var cd_cancel := Button.new()
	_bind_tr(cd_cancel, "fm_cancel")
	cd_cancel.focus_mode = Control.FOCUS_NONE
	cd_cancel.custom_minimum_size = Vector2(126, 46)
	cd_cancel.pressed.connect(_close_confirm_delete)
	cd_btns.add_child(cd_cancel)

	_confirm_del_ok_btn = Button.new()
	_bind_tr(_confirm_del_ok_btn, "fm_delete")
	_confirm_del_ok_btn.focus_mode = Control.FOCUS_NONE
	_confirm_del_ok_btn.custom_minimum_size = Vector2(138, 46)
	_style_danger_button(_confirm_del_ok_btn)
	_confirm_del_ok_btn.pressed.connect(_execute_confirmed_delete)
	cd_btns.add_child(_confirm_del_ok_btn)

	# --- 3. Root-Level Boundary OFF Safety Warning Dialog ---
	_boundary_warn_panel = PanelContainer.new()
	_boundary_warn_panel.visible = false
	_boundary_warn_panel.z_index = 12
	_boundary_warn_panel.anchor_left = 0.20
	_boundary_warn_panel.anchor_right = 0.80
	_boundary_warn_panel.anchor_top = 0.20
	_boundary_warn_panel.anchor_bottom = 0.80
	var bw_style := StyleBoxFlat.new()
	bw_style.bg_color = Color(0.07, 0.085, 0.125, 1.0)
	bw_style.corner_radius_top_left = 14
	bw_style.corner_radius_top_right = 14
	bw_style.corner_radius_bottom_left = 14
	bw_style.corner_radius_bottom_right = 14
	bw_style.border_width_top = 2
	bw_style.border_width_bottom = 2
	bw_style.border_width_left = 2
	bw_style.border_width_right = 2
	bw_style.border_color = Color(0.98, 0.68, 0.22, 0.96)
	bw_style.content_margin_left = 24
	bw_style.content_margin_right = 24
	bw_style.content_margin_top = 18
	bw_style.content_margin_bottom = 20
	_boundary_warn_panel.add_theme_stylebox_override("panel", bw_style)
	add_child(_boundary_warn_panel)

	var bw_vbox := VBoxContainer.new()
	bw_vbox.add_theme_constant_override("separation", 14)
	_boundary_warn_panel.add_child(bw_vbox)

	var bw_hdr := HBoxContainer.new()
	bw_hdr.add_theme_constant_override("separation", 10)
	bw_vbox.add_child(bw_hdr)

	var bw_title := Label.new()
	_bind_tr(bw_title, "boundary_warn_title")
	bw_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bw_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bw_title.add_theme_font_size_override("font_size", 22)
	bw_title.add_theme_color_override("font_color", Color(1.0, 0.78, 0.34))
	bw_hdr.add_child(bw_title)

	var bw_close := Button.new()
	bw_close.text = "✕"
	bw_close.focus_mode = Control.FOCUS_NONE
	bw_close.custom_minimum_size = Vector2(42, 38)
	bw_close.add_theme_font_size_override("font_size", 18)
	bw_close.pressed.connect(_close_boundary_warning)
	bw_hdr.add_child(bw_close)

	var bw_sep := ColorRect.new()
	bw_sep.color = Color(0.98, 0.68, 0.22, 0.30)
	bw_sep.custom_minimum_size = Vector2(0, 2)
	bw_vbox.add_child(bw_sep)

	var bw_msg := Label.new()
	_bind_tr(bw_msg, "boundary_warn_body")
	bw_msg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bw_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bw_msg.add_theme_font_size_override("font_size", 18)
	bw_msg.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	bw_vbox.add_child(bw_msg)

	var bw_btns := HBoxContainer.new()
	bw_btns.add_theme_constant_override("separation", 14)
	bw_btns.alignment = BoxContainer.ALIGNMENT_END
	bw_vbox.add_child(bw_btns)

	var bw_cancel := Button.new()
	_bind_tr(bw_cancel, "fm_cancel")
	bw_cancel.focus_mode = Control.FOCUS_NONE
	bw_cancel.custom_minimum_size = Vector2(126, 46)
	bw_cancel.pressed.connect(_close_boundary_warning)
	bw_btns.add_child(bw_cancel)

	var bw_ok := Button.new()
	_bind_tr(bw_ok, "boundary_warn_ok")
	bw_ok.focus_mode = Control.FOCUS_NONE
	bw_ok.custom_minimum_size = Vector2(210, 46)
	_style_danger_button(bw_ok)
	bw_ok.pressed.connect(_confirm_boundary_off)
	bw_btns.add_child(bw_ok)

func _set_search_keyboard_visible(vis: bool) -> void:
	if _search_kb_panel:
		_search_kb_panel.visible = vis
	if _search_kb_toggle_btn:
		_search_kb_toggle_btn.set_pressed_no_signal(vis)

func _open_search_overlay(source: String) -> void:
	if _search_panel == null:
		return
	_close_smb_keyboard()
	_close_confirm_delete()
	_search_source = source
	_search_busy = false
	if _search_scope_lbl:
		if source == "local":
			_search_scope_lbl.text = _win_local_path_label.text if _win_local_path_label else _win_local_cur_dir
		elif source == "smb":
			_search_scope_lbl.text = _smb_path_label.text if _smb_path_label else ""
		elif source == "dlna":
			_search_scope_lbl.text = _dlna_path_label.text if _dlna_path_label else ""
	if _search_input:
		_search_input.text = ""
	if _search_status_lbl:
		_search_status_lbl.text = _tr("fm_search_hint")
	if _search_results_list:
		for c in _search_results_list.get_children():
			c.queue_free()
	if _search_go_btn:
		_search_go_btn.disabled = false
	_search_panel.visible = true
	# Open soft keyboard automatically on standalone headsets (Android); keep hidden on desktop Windows where physical keyboard is primary.
	_set_search_keyboard_visible(OS.get_name() != "Windows")
	if _search_input:
		_search_input.grab_focus()

func _close_search_overlay() -> void:
	_search_busy = false
	if _search_panel:
		_search_panel.visible = false
	_set_search_keyboard_visible(false)

func _execute_file_search() -> void:
	if controller == null or _search_input == null:
		return
	var q := _search_input.text.strip_edges()
	if q.is_empty():
		if _search_status_lbl:
			_search_status_lbl.text = _tr("fm_search_hint")
		return
	_set_search_keyboard_visible(false)
	_search_busy = true
	if _search_go_btn:
		_search_go_btn.disabled = true
	if _search_status_lbl:
		_search_status_lbl.text = _tr("fm_searching")
	if _search_results_list:
		for c in _search_results_list.get_children():
			c.queue_free()
	if _search_results_scroll:
		_search_results_scroll.scroll_vertical = 0

	if _search_source == "local":
		controller.search_local_files(_win_local_cur_dir, q, _show_images)
	elif _search_source == "smb":
		var srv := _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
		controller.search_smb_files(srv, _smb_cur_user, _smb_cur_pass, _smb_cur_share, _smb_cur_path, q, _show_images)
	elif _search_source == "dlna":
		var start_id := "0"
		if not _dlna_nav_stack.is_empty():
			var top: Dictionary = _dlna_nav_stack[_dlna_nav_stack.size() - 1]
			start_id = str(top.get("object_id", top.get("id", "0")))
		controller.search_dlna_files(_dlna_cur_server, start_id, _dlna_nav_stack, q, _show_images)

func _on_file_search_results_received(result: Dictionary) -> void:
	if _search_panel == null or not _search_panel.visible:
		return
	var res_src := str(result.get("source", ""))
	if not res_src.is_empty() and res_src != _search_source:
		return
	_search_busy = false
	if _search_go_btn:
		_search_go_btn.disabled = false
	if _search_results_list == null:
		return
	for c in _search_results_list.get_children():
		_search_results_list.remove_child(c)
		c.queue_free()

	if not bool(result.get("ok", false)):
		if _search_status_lbl:
			_search_status_lbl.text = "Error: " + str(result.get("error", "Search failed"))
		return

	var items: Array = result.get("items", [])
	var truncated := bool(result.get("truncated", false))
	if items.is_empty():
		if _search_status_lbl:
			_search_status_lbl.text = _tr("fm_search_empty")
		var empty := Label.new()
		empty.text = _tr("fm_search_empty")
		empty.add_theme_color_override("font_color", Color(0.65, 0.72, 0.82))
		_search_results_list.add_child(empty)
		return

	if _search_status_lbl:
		_search_status_lbl.text = _tr("fm_search_found_more", [items.size(), items.size()]) if truncated else _tr("fm_search_found", [items.size()])

	for raw in items:
		if not (raw is Dictionary):
			continue
		var item: Dictionary = raw
		var nm := str(item.get("name", ""))
		var sz := int(item.get("size", 0))
		var rel_dir := str(item.get("rel_folder", ""))
		var is_img := bool(item.get("is_image", false)) or PlayerController.is_image_path(nm)
		var size_part := ("  (%s)" % _format_file_size(sz)) if sz > 0 else ""
		var folder_part := ("   —   📁 %s" % rel_dir) if not rel_dir.is_empty() else ""

		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.custom_minimum_size = Vector2(0, 48)
		btn.text = "%s  %s%s%s" % ["🖼️" if is_img else "🎬", nm, size_part, folder_part]
		var snap := item.duplicate(true)
		var src_snap := _search_source
		btn.pressed.connect(func(): _on_search_result_clicked(src_snap, snap))
		_search_results_list.add_child(btn)

func _on_search_result_clicked(source: String, item: Dictionary) -> void:
	_close_search_overlay()
	_clear_search_highlight()
	if source == "local":
		var target_dir := str(item.get("dir", ""))
		var match_p := str(item.get("file_path", item.get("path", "")))
		if match_p.is_empty():
			match_p = str(item.get("uri", item.get("name", "")))
		_search_highlight_source = "local"
		_search_highlight_key = _norm_match_key(match_p)
		if target_dir.is_empty() or (_norm_match_key(target_dir) == _norm_match_key(_win_local_cur_dir) and _win_local_has_items):
			_render_win_local_file_list(_win_local_last_items, 0)
		else:
			_record_current_win_local_scroll(true)
			_win_open_local_dir(target_dir, false)
	elif source == "smb":
		var target_share := str(item.get("share", _smb_cur_share))
		var target_parent := str(item.get("parent_rel", ""))
		var target_path := str(item.get("path", ""))
		_search_highlight_source = "smb"
		_search_highlight_key = _norm_match_key(target_share + "/" + target_path)
		if target_share == _smb_cur_share and target_parent == _smb_cur_path and _smb_has_items:
			_render_smb_file_list(_smb_last_items, 0)
		else:
			_record_current_smb_scroll(true)
			var srv := str(item.get("host", ""))
			if srv.is_empty():
				srv = _smb_cur_host if not _smb_cur_host.is_empty() else _smb_cur_server
			_smb_connect(srv, _smb_cur_user, _smb_cur_pass, target_share, target_parent, false)
	elif source == "dlna":
		var parent_obj_id := str(item.get("parent_object_id", "0"))
		var raw_stack = item.get("nav_stack", [])
		var rebuilt_stack: Array[Dictionary] = []
		if raw_stack is Array:
			for step in raw_stack:
				if step is Dictionary:
					var oid := str(step.get("object_id", step.get("id", "0")))
					rebuilt_stack.append({
						"object_id": oid,
						"name": str(step.get("name", "")),
						"scroll": int(step.get("scroll", 0)),
					})
		if not rebuilt_stack.is_empty():
			_dlna_nav_stack = rebuilt_stack
		var match_v := str(item.get("url", ""))
		if match_v.is_empty():
			match_v = str(item.get("object_id", item.get("name", "")))
		_search_highlight_source = "dlna"
		_search_highlight_key = _norm_match_key(match_v)
		_dlna_restore_scroll_on_load = false
		_dlna_update_breadcrumb()
		_show_dlna_file_hint(_tr("dlna_loading_folder"))
		if controller and not _dlna_cur_server.is_empty():
			controller.dlna_browse(_dlna_cur_server, parent_obj_id)
