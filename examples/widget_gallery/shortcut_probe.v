// Exposes live raw-widget bounds and edit state when running native shortcut tests.
module main

import antono2.imgui
import json2
import os

struct ShortcutTarget {
	x       f32
	y       f32
	width   f32
	height  f32
	visible bool
	active  bool
}

struct GalleryShortcutSnapshot {
	name          ShortcutTarget
	popup_button  ShortcutTarget
	name_has_text bool
	popup_open    bool
}

struct GalleryShortcutProbe {
	path string
mut:
	name         ShortcutTarget
	popup_button ShortcutTarget
	previous     string
}

fn new_gallery_shortcut_probe() GalleryShortcutProbe {
	return GalleryShortcutProbe{ path: os.getenv('VIMGUI_GALLERY_SHORTCUT_REPORT') }
}

fn current_shortcut_target() ShortcutTarget {
	top, bottom := imgui.get_item_rect_min(), imgui.get_item_rect_max()
	origin := imgui.get_main_viewport().Pos
	return ShortcutTarget{
		x:       top.x - origin.x
		y:       top.y - origin.y
		width:   bottom.x - top.x
		height:  bottom.y - top.y
		visible: imgui.is_item_visible()
		active:  imgui.is_item_active()
	}
}

fn (mut probe GalleryShortcutProbe) observe_name() {
	if probe.path != '' {
		probe.name = current_shortcut_target()
	}
}

fn (mut probe GalleryShortcutProbe) observe_popup_button() {
	if probe.path != '' {
		probe.popup_button = current_shortcut_target()
	}
}

fn (mut probe GalleryShortcutProbe) publish(name_has_text bool, popup_open bool) {
	if probe.path == '' {
		return
	}
	snapshot := json2.encode(GalleryShortcutSnapshot{
		name:          probe.name
		popup_button:  probe.popup_button
		name_has_text: name_has_text
		popup_open:    popup_open
	})
	if snapshot == probe.previous {
		return
	}
	// The driver should see a complete snapshot even if it reads during a frame.
	temporary := probe.path + '.tmp'
	os.write_file(temporary, snapshot) or { panic(err) }
	os.rename(temporary, probe.path) or { panic(err) }
	probe.previous = snapshot
}
