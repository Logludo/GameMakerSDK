/// @description Track sending status
if (variable_global_exists("logludo_sdk")) {
    if (LOGLUDO.request_id != -1) {
        send_status = "Sending...";
        last_request_id = LOGLUDO.request_id;
    } else {
        if (last_request_id != -1) {
            // It was sending and now it's done
            send_status = "Sent";
            // Get current time formatted nicely
            var _h = string(current_hour);
            var _m = string(current_minute);
            var _s = string(current_second);
            if (string_length(_h) < 2) _h = "0" + _h;
            if (string_length(_m) < 2) _m = "0" + _m;
            if (string_length(_s) < 2) _s = "0" + _s;
            last_send_time_string = _h + ":" + _m + ":" + _s;
            last_request_id = -1;
        }
    }
}
