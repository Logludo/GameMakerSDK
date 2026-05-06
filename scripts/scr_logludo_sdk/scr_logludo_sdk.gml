/* ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ 
* LOGLUDO SDK by Logludo LLC
* ~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~ 
*/

// --- SDK Configuration ---
#macro LOGLUDO global.logludo_sdk

global.logludo_settings = {
	api_url: "https://api.logludo.com/v0",
};

// Initialize the global struct immediately
LOGLUDO = {
	session_id: "sess_" + string(date_current_datetime()) + "_" + string(irandom(999999)),
	user_id: "anonymous",
	
	// The main function to fire off events
	send_event: function(_name, _payload) {
		var _body = {
			"game_id":		"MiniBowl",
			game_version:	GM_version,
			session_id:		session_id,
			user_id:		user_id,
			event_name:		_name,
			payload:		json_stringify(_payload)
		};
		
		var _json = json_stringify(_body);
		var _headers = ds_map_create();
		ds_map_add(_headers, "Content-Type", "application/json");
		
		var _req = http_request(global.logludo_settings.api_url, "POST", _headers, _json);
		
		ds_map_destroy(_headers);
		
		show_debug_message(">> LOGLUDO: Events sent");
		
		return _req;
	}
};

#region AUTOMATIC BOOTSTRAPPER

// Create the actual object that handles the Async HTTP events
var _logludo_init = time_source_create(time_source_global, 1, time_source_units_frames, function() {
	if (!instance_exists(obj_logludo_controller)) {
		instance_create_depth(0, 0, 0, obj_logludo_controller);
	}
});
time_source_start(_logludo_init);

#endregion