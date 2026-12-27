// Keeps the sound diagram's stroke geometry across ImGui drawing signatures.
module drawcompat

import antono2.imgui

// The fallback compiler keeps aliases in function types. Current V resolves them.
type LegacyLine = fn (&imgui.ImDrawList, imgui.ImVec2_c, imgui.ImVec2_c, imgui.ImU32, f32)
type LegacyCircle = fn (&imgui.ImDrawList, imgui.ImVec2_c, f32, imgui.ImU32, i32, f32)
type CanonicalLegacyLine = fn (&C.ImDrawList, C.ImVec2_c, C.ImVec2_c, u32, f32)
type CanonicalLegacyCircle = fn (&C.ImDrawList, C.ImVec2_c, f32, u32, i32, f32)

pub fn line(draw &imgui.ImDrawList, start imgui.ImVec2, end imgui.ImVec2, color u32, thickness f32) {
	stroke_line(imgui.im_draw_list_add_line, draw, start, end, color, thickness)
}

pub fn circle(draw &imgui.ImDrawList, center imgui.ImVec2, radius f32, color u32, segments i32, thickness f32) {
	stroke_circle(imgui.im_draw_list_add_circle, draw, center, radius, color, segments, thickness)
}

// ImGui 1.93 changed the default stroke alignment. Its legacy flag preserves
// the alignment and radius adjustment used by the earlier drawing functions.
fn stroke_line[F](add F, draw &imgui.ImDrawList, start imgui.ImVec2, end imgui.ImVec2, color u32, thickness f32) {
	$if F is LegacyLine || F is CanonicalLegacyLine {
		add(draw, start, end, color, thickness)
	} $else {
		add(draw, start, end, color, thickness, imgui.ImDrawFlags(imgui.ImDrawFlags_.stroke_legacy))
	}
}

fn stroke_circle[F](add F, draw &imgui.ImDrawList, center imgui.ImVec2, radius f32, color u32, segments i32, thickness f32) {
	$if F is LegacyCircle || F is CanonicalLegacyCircle {
		add(draw, center, radius, color, segments, thickness)
	} $else {
		add(draw, center, radius, color, segments, thickness, imgui.ImDrawFlags(imgui.ImDrawFlags_.stroke_legacy))
	}
}
