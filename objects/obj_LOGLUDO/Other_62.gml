/// @desc Verify API Response

if (ds_map_exists(async_load, "status") && async_load[? "status"] > 0) exit;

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
		// If it's a permanent 4xx client error (except 429 rate limiting), discard the rejected batch
		// so the client doesn't storm the gateway with an infinite retry loop
		if (_status >= 400 && _status < 500 && _status != 429) {
			show_debug_message(">> LOGLUDO: Permanent 4xx client error (" + string(_status) + "). Discarding rejected batch to prevent retry storm.");
			LOGLUDO.clear_pending();
		} else {
			LOGLUDO.mark_flush_failed();
		}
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
// Experiments / Feature Flags Response
else if (_id == LOGLUDO.experiment_request_id) {
	var _status = async_load[? "http_status"];
	if (_status >= 200 && _status < 300) {
		var _result_str = async_load[? "result"];
		try {
			var _exp_data = json_parse(_result_str);
			if (is_struct(_exp_data) && variable_struct_exists(_exp_data, "success") && _exp_data.success) {
				if (variable_struct_exists(_exp_data, "experiments") && is_array(_exp_data.experiments)) {
					LOGLUDO.active_experiments = _exp_data.experiments;
				}
				if (variable_struct_exists(_exp_data, "flags") && is_struct(_exp_data.flags)) {
					LOGLUDO.experiment_flags = _exp_data.flags;
				}
				// Backfill experiment_flags onto any buffered events queued before server flags arrived
				for (var _bi = 0; _bi < array_length(LOGLUDO.event_buffer); _bi++) {
					var _buffered = LOGLUDO.event_buffer[_bi];
					if (is_struct(_buffered) && variable_struct_exists(_buffered, "payload") && is_struct(_buffered.payload)) {
						LOGLUDO._attach_experiment_context(_buffered.payload);
					}
				}
				logludo_file_write_all("logludo_experiments.json", _result_str);
				show_debug_message(">> LOGLUDO: Experiments loaded (" + string(array_length(LOGLUDO.active_experiments)) + " active)");
			}
		} catch(e) {
			show_debug_message(">> LOGLUDO: Failed to parse experiments response: " + string(e));
		}
	}
	LOGLUDO.experiment_request_id = -1;
}
