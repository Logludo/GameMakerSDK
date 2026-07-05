/// @description Handle Button Clicks
var _mx = mouse_x;
var _my = mouse_y;
var _start_y = 50;
var _btn2_y = _start_y + 60;
var _btn3_y = _start_y + 120;
var _status_y = _btn3_y + 80;
var _reset_y = _status_y + 100;

if (_mx >= 20 && _mx <= 220) {
    // Button 1
    if (_my >= _start_y && _my <= _start_y + 40) {
        LOGLUDO.send_event("progression_event", {
            progression_type: "level",
            progression_id: "world_1_boss",
            status: "complete",
            score: irandom_range(1000, 5000)
        });
    }
    // Button 2
    else if (_my >= _btn2_y && _my <= _btn2_y + 40) {
        LOGLUDO.send_event("error_event", {
            severity: "warning",
            message: "This is a test warning.",
            current_scene: room_get_name(room)
        });
    }
    // Button 3
    else if (_my >= _btn3_y && _my <= _btn3_y + 40) {
        LOGLUDO.send_event("custom_action", {
            action_id: "button_clicked",
            clicked_times: 1
        });
    }
    // Reset Data
    else if (_my >= _reset_y && _my <= _reset_y + 40) {
        if (variable_global_exists("logludo_sdk")) {
            LOGLUDO.event_buffer = [];
            LOGLUDO.pending_batch = [];
            LOGLUDO.save_offline();
            if (file_exists("logludo_device.json")) {
                file_delete("logludo_device.json");
            }
            if (file_exists("logludo_offline.json")) {
                file_delete("logludo_offline.json");
            }
            show_message("Local data reset! Restart the game for changes to fully apply.");
        }
    }
}
