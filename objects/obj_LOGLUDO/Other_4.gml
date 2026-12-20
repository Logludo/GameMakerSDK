/// @desc Room Start: Spatial Anchor, Scene Transition, & Room-Entry Flush
if (!variable_global_exists("logludo_sdk") || !LOGLUDO._is_controller_object(object_index) || (variable_instance_exists(id, "__logludo_disabled") && __logludo_disabled)) exit;

x = 0;
y = 0;

if (variable_instance_exists(id, "auto_capture_mode") && auto_capture_mode) {
	if (capture_state > 0) {
		logludo_cleanup_capture_view(id);
		capture_state = 0;
		if (capture_room_name != "") {
			LOGLUDO.mark_capture_room_skipped(capture_room_name);
		}
	}
	auto_capture_timer = 0;
	auto_capture_redirect_hops++;
	exit;
}

if (variable_global_exists("logludo_sdk")) {
	LOGLUDO._on_room_enter(id);
	if (variable_global_exists("logludo_playlytics") && is_struct(global.logludo_playlytics) && global.logludo_playlytics.enabled && room_exists(room)) {
		logludo_playlytics_record_scene(room_get_name(room));
	}
}
