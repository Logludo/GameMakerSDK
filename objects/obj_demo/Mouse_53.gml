/// @description Handle Button Clicks
var _mx = mouse_x;
var _my = mouse_y;
var _gmx = device_mouse_x_to_gui(0);
var _gmy = device_mouse_y_to_gui(0);
var _start_y = 50;
var _btn2_y = _start_y + 60;
var _btn3_y = _start_y + 120;
var _btn4_y = _start_y + 180;
var _btn5_y = _start_y + 240;
var _btn6_y = _start_y + 300;
var _btn7_y = _start_y + 360;
var _status_y = _btn7_y + 80;
var _reset_y = _status_y + 160;

if (_gmx >= 20 && _gmx <= 220) {
    // Button 1
    if (_gmy >= _start_y && _gmy <= _start_y + 40) {
        LOGLUDO.send_event("progression", {
            action: "world_1_boss",
            status: "complete",
            score: irandom_range(1000, 5000),
            scenelytics: {
                track_id: id,
                x: x,
                y: y,
                color: "rgba(255, 0, 0, 0.9)"
            }
        });
    }
    // Button 2
    else if (_gmy >= _btn2_y && _gmy <= _btn2_y + 40) {
        LOGLUDO.send_event("error", {
            action: "test_warning",
            severity: "warning",
            message: "This is a test warning.",
            current_scene: room_get_name(room)
        });
    }
    // Button 3
    else if (_gmy >= _btn3_y && _gmy <= _btn3_y + 40) {
        LOGLUDO.send_event("gameplay", {
            action: "button_clicked",
            clicked_times: 1
        });
    }
    // Button 4: Collect Apple
    else if (_gmy >= _btn4_y && _gmy <= _btn4_y + 40) {
        LOGLUDO.aggregate_add("apples_eaten", 1, "sum");
    }
    // Button 5: Use Weapon (Freq)
    else if (_gmy >= _btn5_y && _gmy <= _btn5_y + 40) {
        var _weapon = choose("shotgun", "pistol", "sniper", "rocket", "sword");
        LOGLUDO.aggregate_add("weapons_used", _weapon, "frequency");
    }
    // Button 6: Take Damage (Avg)
    else if (_gmy >= _btn6_y && _gmy <= _btn6_y + 40) {
        var _dmg = irandom_range(5, 50);
        LOGLUDO.aggregate_add("damage_taken", _dmg, "average");
    }
    // Button 7: End Level
    else if (_gmy >= _btn7_y && _gmy <= _btn7_y + 40) {
        LOGLUDO.send_event("progression", {
            action: "level_end",
            apples_collected: LOGLUDO.aggregate_pop("apples_eaten"),
            favorite_weapons: LOGLUDO.aggregate_pop("weapons_used"),
            average_damage_per_hit: LOGLUDO.aggregate_pop("damage_taken")
        });
    }
    // Reset Data
    else if (_gmy >= _reset_y && _gmy <= _reset_y + 40) {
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
} else {
    // Clicked somewhere else on the screen, start drag!
    is_dragging = true;
    drag_start_x = _mx;
    drag_start_y = _my;
}
