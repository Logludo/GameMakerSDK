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
else if (variable_struct_exists(LOGLUDO, "experiment_request_id") && _id == LOGLUDO.experiment_request_id) {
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
				// Inline backfill onto buffered events so mismatched/older script files cannot crash on helper lookup
				if (variable_struct_exists(LOGLUDO, "event_buffer") && is_array(LOGLUDO.event_buffer)) {
					var _has_exps = (variable_struct_exists(LOGLUDO, "active_experiments") && is_array(LOGLUDO.active_experiments) && array_length(LOGLUDO.active_experiments) > 0);
					var _has_flags = (variable_struct_exists(LOGLUDO, "experiment_flags") && is_struct(LOGLUDO.experiment_flags) && variable_struct_names_count(LOGLUDO.experiment_flags) > 0);
					for (var _bi = 0; _bi < array_length(LOGLUDO.event_buffer); _bi++) {
						var _buffered = LOGLUDO.event_buffer[_bi];
						if (is_struct(_buffered) && variable_struct_exists(_buffered, "payload") && is_struct(_buffered.payload)) {
							var _pl = _buffered.payload;
							if (_has_exps && !variable_struct_exists(_pl, "experiments")) {
								var _exp_copy = [];
								array_copy(_exp_copy, 0, LOGLUDO.active_experiments, 0, array_length(LOGLUDO.active_experiments));
								variable_struct_set(_pl, "experiments", _exp_copy);
							}
							if (_has_flags && !variable_struct_exists(_pl, "experiment_flags")) {
								var _flags_copy = {};
								var _f_names = variable_struct_get_names(LOGLUDO.experiment_flags);
								for (var _fi = 0; _fi < array_length(_f_names); _fi++) {
									var _fk = _f_names[_fi];
									variable_struct_set(_flags_copy, _fk, variable_struct_get(LOGLUDO.experiment_flags, _fk));
								}
								variable_struct_set(_pl, "experiment_flags", _flags_copy);
							}
						}
					}
				}
				logludo_file_write_all("logludo_experiments.json", _result_str);
				show_debug_message(">> LOGLUDO: Experiments loaded (" + string(array_length(LOGLUDO.active_experiments)) + " active)");
			}
		} catch(e) {
			show_debug_message(">> LOGLUDO: Failed to parse experiments response: " + string(e));
		}
	}
	if (variable_struct_exists(LOGLUDO, "experiments_loaded")) {
		LOGLUDO.experiments_loaded = true;
	}
	if (variable_struct_exists(LOGLUDO, "_experiment_ready_callbacks") && is_array(LOGLUDO._experiment_ready_callbacks) && array_length(LOGLUDO._experiment_ready_callbacks) > 0) {
		var _cbs = LOGLUDO._experiment_ready_callbacks;
		LOGLUDO._experiment_ready_callbacks = [];
		for (var _ci = 0; _ci < array_length(_cbs); _ci++) {
			var _cb = _cbs[_ci];
			if (is_callable(_cb)) {
				_cb();
			}
		}
	}
	LOGLUDO.experiment_request_id = -1;
}
