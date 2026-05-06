// Catch the response from Tinybird/Cloudflare
var _id = async_load[? "id"];
var _status = async_load[? "http_status"];

if (async_load[? "url"] == global.logludo_settings.api_url) {
	if (_status == 202) {
		show_debug_message(">> LOGLUDO: Event Buffered Successfully (202)");
	} else {
		var _err = async_load[? "result"];
		show_debug_message(">> LOGLUDO ERROR: " + string(_status) + " - " + string(_err));
	}
}