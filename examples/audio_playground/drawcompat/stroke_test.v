// Exercises both sound diagram primitives with the selected native ImGui build.
module drawcompat

import antono2.imgui

fn test_spatial_strokes_emit_geometry() {
	context := imgui.create_context(unsafe { nil })
	defer { imgui.destroy_context(context) }
	draw := imgui.im_draw_list_im_draw_list(imgui.get_draw_list_shared_data())
	defer { imgui.im_draw_list_destroy(draw) }
	imgui.im_draw_list__reset_for_new_frame(draw)
	white := u32(0xffffffff)
	line(draw, imgui.ImVec2{ x: 4, y: 8 }, imgui.ImVec2{ x: 28, y: 8 }, white, 2)
	line_vertices := draw.VtxBuffer.Size
	assert line_vertices > 0
	circle(draw, imgui.ImVec2{ x: 16, y: 16 }, 6, white, 16, 2)
	assert draw.VtxBuffer.Size > line_vertices
}
