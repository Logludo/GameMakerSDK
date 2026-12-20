/// @desc PlayLytics In-Game Playtester Overlay (GUI Layer)
if (!variable_global_exists("logludo_sdk") || LOGLUDO._disabled) exit;
if (!LOGLUDO._is_controller_object(object_index) || (variable_instance_exists(id, "__logludo_disabled") && __logludo_disabled)) exit;

if (variable_global_exists("logludo_playlytics") && is_struct(global.logludo_playlytics) && global.logludo_playlytics.enabled) {
	logludo_playlytics_draw_gui();
}
