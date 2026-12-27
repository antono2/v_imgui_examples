// Exercises both sound diagram primitives with the selected native ImGui build.
module drawcompat

import antono2.imgui

fn test_spatial_strokes_emit_geometry() {
	context := imgui.create_context(unsafe { nil })
	defer { imgui.destroy_context(context) }
	mut io := imgui.get_io_nil()
	io.DisplaySize = imgui.ImVec2{ x: 320, y: 240 }
	io.DeltaTime = 1.0 / 60.0
	io.BackendFlags = imgui.BackendFlags(imgui.BackendFlags_.renderer_has_textures)
	io.IniFilename = unsafe { nil }
	imgui.new_frame()
	defer { imgui.end_frame() }
	imgui.begin(c'Spatial stroke test', unsafe { nil }, 0)
	defer { imgui.end() }
	draw := imgui.get_window_draw_list()
	initial_vertices := draw.VtxBuffer.Size
	white := u32(0xffffffff)
	line(draw, imgui.ImVec2{ x: 4, y: 8 }, imgui.ImVec2{ x: 28, y: 8 }, white, 2)
	line_vertices := draw.VtxBuffer.Size
	assert line_vertices > initial_vertices
	circle(draw, imgui.ImVec2{ x: 16, y: 16 }, 6, white, 16, 2)
	assert draw.VtxBuffer.Size > line_vertices
}
