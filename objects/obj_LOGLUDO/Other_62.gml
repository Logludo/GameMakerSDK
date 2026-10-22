/// @desc Verify API Response

var _id = async_load[? "id"];

// Only react if this is our active batch request
if (_id == LOGLUDO.request_id) {
	var _status = async_load[? "http_status"];
	
	if (_status >= 200 && _status < 300) {
		show_debug_message(">> LOGLUDO: Batch Accepted by Tinybird/CF! (" + string(_status) + ")");
		LOGLUDO.clear_pending(); // It worked! Delete from offline storage
	} else {
		var _err = async_load[? "result"];
		show_debug_message(">> LOGLUDO ERROR: " + string(_status) + " - " + string(_err));
		show_debug_message(">> LOGLUDO: Retrying sending batch later...");
		
		// The API rejected it, or we lost connection. 
		// Free the request lock so it can try again next time an event is added.
		LOGLUDO.request_id = -1; 
	}
} else if (_id == LOGLUDO.capture_request_id || variable_struct_exists(LOGLUDO.capture_request_ids, string(_id))) {
	var _status = async_load[? "http_status"];
	
	if (_status >= 200 && _status < 300) {
		show_debug_message(">> LOGLUDO: LEVEL CAPTURE RECEIVED! (" + string(_status) + ")");
	} else {
		var _err = async_load[? "result"];
		show_debug_message(">> LOGLUDO ERROR (Capture): " + string(_status) + " - " + string(_err));
	}
	
	if (variable_struct_exists(LOGLUDO.capture_request_ids, string(_id))) {
		variable_struct_remove(LOGLUDO.capture_request_ids, string(_id));
		LOGLUDO.capture_active_requests = max(0, LOGLUDO.capture_active_requests - 1);
	}
	if (_id == LOGLUDO.capture_request_id) {
		LOGLUDO.capture_request_id = -1;
	}
}