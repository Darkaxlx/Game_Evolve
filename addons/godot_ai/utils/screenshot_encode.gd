@tool
class_name McpScreenshotEncode
extends RefCounted













const SCREENSHOT_RESULT_MAX_BYTES: = 1024 * 1024 - 4096
const MAX_PNG_BYTES: = (SCREENSHOT_RESULT_MAX_BYTES - 64 * 1024) * 3 / 4





static func downscale_and_encode(image: Image, max_resolution: int, use_hdr_2d: = false, max_png_bytes: int = MAX_PNG_BYTES) -> Dictionary:




	if use_hdr_2d and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		image.convert(Image.FORMAT_RGBA8)
		image.linear_to_srgb()
	var original_width: = image.get_width()
	var original_height: = image.get_height()

	if max_resolution > 0:
		var longest: = maxi(original_width, original_height)
		if longest > max_resolution:
			var scale: = float(max_resolution) / float(longest)



			var new_w: = maxi(1, int(original_width * scale))
			var new_h: = maxi(1, int(original_height * scale))
			image.resize(new_w, new_h, Image.INTERPOLATE_LANCZOS)

	var png: = image.save_png_to_buffer()
	while png.size() > max_png_bytes and (image.get_width() > 1 or image.get_height() > 1):

		var scale: = minf(0.9, sqrt(float(max_png_bytes) / float(png.size())) * 0.9)
		image.resize(maxi(1, int(image.get_width() * scale)), maxi(1, int(image.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
		png = image.save_png_to_buffer()
	return {
		"base64": Marshalls.raw_to_base64(png), 
		"width": image.get_width(), 
		"height": image.get_height(), 
		"original_width": original_width, 
		"original_height": original_height, 
	}
