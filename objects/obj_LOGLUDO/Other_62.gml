/// @desc Verify API Response
if (!variable_global_exists("logludo_sdk") || LOGLUDO._disabled) exit;
if (!LOGLUDO._is_controller_object(object_index) || (variable_instance_exists(id, "__logludo_disabled") && __logludo_disabled)) exit;

var _async_status = ds_map_exists(async_load, "status") ? async_load[? "status"] : -1;
if (_async_status > 0) exit; // Still downloading

var _id = ds_map_exists(async_load, "id") ? async_load[? "id"] : -1;
var _http_status = ds_map_exists(async_load, "http_status") ? async_load[? "http_status"] : 0;
if (!is_real(_http_status)) _http_status = 0;

// Batch Telemetry Response
if (_id == LOGLUDO.request_id) {
	if (_async_status == 0 && _http_status >= 200 && _http_status < 300) {
		var _batch_res_str = ds_map_exists(async_load, "result") ? async_load[? "result"] : "";
		if (_batch_res_str != "") {
			try {
				var _batch_res = json_parse(_batch_res_str);
				if (is_struct(_batch_res) && variable_struct_exists(_batch_res, "sample_rate")) {
					LOGLUDO._save_cached_config(_batch_res.sample_rate);
				}
			} catch (e) {}
		}
		LOGLUDO._log("info", ">> LOGLUDO: Batch Accepted! (" + string(_http_status) + ")");
		LOGLUDO.clear_pending();
	} else {
		var _err = ds_map_exists(async_load, "result") ? async_load[? "result"] : "network_error";
		LOGLUDO._log("errors", ">> LOGLUDO ERROR: " + string(_http_status) + " - " + string(_err));
		if (_async_status == 0 && _http_status >= 400 && _http_status < 500 && _http_status != 429) {
			LOGLUDO._log("errors", ">> LOGLUDO: Permanent 4xx client error (" + string(_http_status) + "). Discarding rejected batch to prevent retry storm.");
			LOGLUDO.clear_pending();
		} else {
			LOGLUDO.mark_flush_failed();
		}
	}
}
// SceneLytics Tile / Manifest Upload Response
else if (variable_struct_exists(LOGLUDO.capture_request_ids, string(_id))) {
	if (_async_status == 0 && _http_status >= 200 && _http_status < 300) {
		LOGLUDO._log("info", ">> LOGLUDO: LEVEL CAPTURE RECEIVED! (" + string(_http_status) + ")");
	} else {
		var _err = ds_map_exists(async_load, "result") ? async_load[? "result"] : "network_error";
		LOGLUDO._log("errors", ">> LOGLUDO ERROR (Capture): " + string(_http_status) + " - " + string(_err));
	}
	variable_struct_remove(LOGLUDO.capture_request_ids, string(_id));
	LOGLUDO.capture_active_requests = max(0, LOGLUDO.capture_active_requests - 1);
}
// Experiments / Feature Flags Response
else if (variable_struct_exists(LOGLUDO, "experiment_request_id") && _id == LOGLUDO.experiment_request_id) {
	if (_async_status == 0 && _http_status >= 200 && _http_status < 300) {
		var _result_str = ds_map_exists(async_load, "result") ? async_load[? "result"] : "";
		try {
			var _exp_data = json_parse(_result_str);
			if (is_struct(_exp_data) && variable_struct_exists(_exp_data, "success") && _exp_data.success) {
				if (variable_struct_exists(_exp_data, "experiments") && is_array(_exp_data.experiments)) {
					LOGLUDO.active_experiments = _exp_data.experiments;
				}
				if (variable_struct_exists(_exp_data, "flags") && is_struct(_exp_data.flags)) {
					LOGLUDO.experiment_flags = _exp_data.flags;
				}
				if (variable_struct_exists(LOGLUDO, "event_buffer") && is_array(LOGLUDO.event_buffer)) {
					var _has_exps = (is_array(LOGLUDO.active_experiments) && array_length(LOGLUDO.active_experiments) > 0);
					var _has_flags = (is_struct(LOGLUDO.experiment_flags) && variable_struct_names_count(LOGLUDO.experiment_flags) > 0);
					for (var _bi = 0; _bi < array_length(LOGLUDO.event_buffer); _bi++) {
						var _buffered = LOGLUDO.event_buffer[_bi];
						if (is_struct(_buffered) && variable_struct_exists(_buffered, "payload") && is_struct(_buffered.payload)) {
							var _pl = _buffered.payload;
							if (_has_exps && !variable_struct_exists(_pl, "experiments")) {
								var _exp_copy = array_create(array_length(LOGLUDO.active_experiments));
								array_copy(_exp_copy, 0, LOGLUDO.active_experiments, 0, array_length(LOGLUDO.active_experiments));
								variable_struct_set(_pl, "experiments", _exp_copy);
							}
							if (_has_flags && !variable_struct_exists(_pl, "experiment_flags")) {
								variable_struct_set(_pl, "experiment_flags", LOGLUDO._clone_experiment_flags());
							}
						}
					}
				}
				logludo_file_write_all("logludo_experiments.json", _result_str);
				if (logludo_is_dev()) {
					show_debug_message(">> LOGLUDO: Experiments loaded (" + string(array_length(LOGLUDO.active_experiments)) + " active)");
				}
			}
		} catch (e) {
			if (logludo_is_dev()) {
				show_debug_message(">> LOGLUDO: Failed to parse experiments response: " + string(e));
			}
		}
	}
	LOGLUDO.experiments_loaded = true;
	LOGLUDO._flush_experiment_callbacks();
	LOGLUDO.experiment_request_id = -1;
}
// Server Sampling Config Response
else if (variable_struct_exists(LOGLUDO, "config_request_id") && _id == LOGLUDO.config_request_id) {
	if (_async_status == 0 && _http_status >= 200 && _http_status < 300) {
		var _cfg_str = ds_map_exists(async_load, "result") ? async_load[? "result"] : "";
		if (_cfg_str != "") {
			try {
				var _cfg = json_parse(_cfg_str);
				if (is_struct(_cfg) && variable_struct_exists(_cfg, "sample_rate")) {
					LOGLUDO._save_cached_config(_cfg.sample_rate);
				}
			} catch (e) {}
		}
	}
	LOGLUDO.config_request_id = -1;
}
// PlayLytics Async HTTP Responses
else if (variable_global_exists("logludo_playlytics") && is_struct(global.logludo_playlytics)) {
	logludo_playlytics_async_http(_id, _async_status, _http_status, ds_map_exists(async_load, "result") ? string(async_load[? "result"]) : "");
}
