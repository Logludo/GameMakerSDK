/// @desc Clean up resources
if (variable_instance_exists(id, "__logludo_disabled") && __logludo_disabled) exit;

logludo_cleanup_capture_view(id);

if (variable_global_exists("logludo_sdk") && LOGLUDO._controller_inst == id) {
	LOGLUDO._controller_inst = noone;
}
