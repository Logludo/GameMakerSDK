/// @desc Snap to (0,0) (Anchor for Spatial Telemetry) & Reset Auto-Capture Room Timer

x = 0;
y = 0;

if (variable_instance_exists(id, "auto_capture_mode") && auto_capture_mode) {
	// If a room redirected mid-capture, abort cleanly so we never upload mismatched tiles
	if (capture_state > 0) {
		logludo_cleanup_capture_view(id);
		capture_state = 0;
		if (capture_room_name != "") {
			LOGLUDO.mark_capture_room_skipped(capture_room_name);
		}
	}

	auto_capture_timer = 0;
	auto_capture_redirect_hops++;
}
