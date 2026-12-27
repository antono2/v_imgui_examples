// Prints the ABI layout of representative public Dear ImGui and ImPlot types.
module main

#flag -DCIMGUI_DEFINE_ENUMS_AND_STRUCTS
#include <cimgui.h>
#include <cimplot.h>

struct C.ImDrawList {
	_FringeScale f32
}

struct C.ImFont {
	FallbackChar u16
}

struct C.ImGuiIO {
	DisplaySize C.ImVec2_c
}

struct C.ImVec2_c {
	x f32
	y f32
}

struct C.ImGuiStyle {}

struct C.ImPlotStyle {}

struct C.ImDrawVert {}

fn main() {
	println('ImDrawList.size=${sizeof(C.ImDrawList)}')
	println('ImDrawList._FringeScale=${__offsetof(C.ImDrawList, _FringeScale)}')
	println('ImFont.size=${sizeof(C.ImFont)}')
	println('ImFont.FallbackChar=${__offsetof(C.ImFont, FallbackChar)}')
	println('ImGuiIO.size=${sizeof(C.ImGuiIO)}')
	println('ImGuiIO.DisplaySize=${__offsetof(C.ImGuiIO, DisplaySize)}')
	println('ImGuiStyle.size=${sizeof(C.ImGuiStyle)}')
	println('ImPlotStyle.size=${sizeof(C.ImPlotStyle)}')
	println('ImDrawVert.size=${sizeof(C.ImDrawVert)}')
}
