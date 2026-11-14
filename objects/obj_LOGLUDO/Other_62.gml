/// @desc Verify API Response

var _id = async_load[? "id"];

// Batch Telemetry Response
if (_id == LOGLUDO.request_id) {
	var _status = async_load[? "http_status"];
	if (_status >= 200 && _status < 300) {
		show_debug_message(">> LOGLUDO: Batch Accepted! (" + string(_status) + ")");
		LOGLUDO.clear_pending();
	} else {
		var _err = async_load[? "result"];
		show_debug_message(">> LOGLUDO ERROR: " + string(_status) + " - " + string(_err));
		LOGLUDO.request_id = -1; 
	}
} 
// SceneLytics Tile / Manifest Upload Response
else if (variable_struct_exists(LOGLUDO.capture_request_ids, string(_id))) {
	var _status = async_load[? "http_status"];
	if (_status >= 200 && _status < 300) {
		show_debug_message(">> LOGLUDO: LEVEL CAPTURE RECEIVED! (" + string(_status) + ")");
	} else {
		var _err = async_load[? "result"];
		show_debug_message(">> LOGLUDO ERROR (Capture): " + string(_status) + " - " + string(_err));
	}
	variable_struct_remove(LOGLUDO.capture_request_ids, string(_id));
	LOGLUDO.capture_active_requests = max(0, LOGLUDO.capture_active_requests - 1);
}
