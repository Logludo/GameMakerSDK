/// @desc Clean up resources

if (capture_surface != -1 && surface_exists(capture_surface)) {
	surface_free(capture_surface);
	capture_surface = -1;
}

if (view_camera[7] != -1) {
	camera_destroy(view_camera[7]);
	view_camera[7] = -1;
}