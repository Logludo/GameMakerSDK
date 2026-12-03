/// @desc Clean up resources
if (variable_instance_exists(id, "__logludo_disabled") && __logludo_disabled) exit;

if (variable_instance_exists(id, "capture_surface") && capture_surface != -1 && surface_exists(capture_surface)) {
	view_surface_id[7] = -1;
	surface_free(capture_surface);
	capture_surface = -1;
}

if (view_camera[7] != -1) {
	camera_destroy(view_camera[7]);
	view_camera[7] = -1;
}

if (variable_global_exists("logludo_sdk") && LOGLUDO._controller_inst == id) {
	LOGLUDO._controller_inst = noone;
}
