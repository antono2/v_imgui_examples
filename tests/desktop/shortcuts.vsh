// Exercise desktop keyboard shortcuts using a dedicated X11 server.
import json2
import os
import rand
import strconv
import time

const screen_width = 1600
const screen_height = 1000
const screen_depth = 24
const startup_timeout = 30 * time.second
const command_timeout = '10s'
const manager_timeout = 10 * time.second
const state_timeout = 5 * time.second
const poll_interval = 50 * time.millisecond
const key_hold_time = 600 * time.millisecond
const focus_settle_time = 300 * time.millisecond
const transition_settle_time = 200 * time.millisecond
const gallery_saved_x = 350
const gallery_saved_y = 260
const examples = ['glfw_vulkan', 'widget_gallery', 'implot_dashboard']
const usage = 'Usage: v run tests/desktop/shortcuts.vsh BINARY_DIRECTORY [--raw-gallery]'

struct Geometry {
	x      int
	y      int
	width  int
	height int
}

struct GalleryTarget {
	x       f64
	y       f64
	width   f64
	height  f64
	visible bool
	active  bool
}

struct GallerySnapshot {
	name          GalleryTarget
	popup_button  GalleryTarget
	name_has_text bool
	popup_open    bool
}

struct TestApp {
	name string
	path string
mut:
	process  &os.Process
	log_file os.File
	window   string
}

fn call(args []string) os.Result {
	mut invocation := ['timeout', '--kill-after=2s', command_timeout]
	invocation << args
	return os.exec(invocation)
}

fn command(args ...string) !string {
	result := call(args)
	if result.exit_code != 0 {
		return error('${args.join(' ')} exited with status ${result.exit_code}: ${result.output.trim_space()}')
	}
	return result.output.trim_space()
}

fn start_process(binary string, args []string) !&os.Process {
	mut child := os.new_process(os.find_abs_path_of_executable(binary) or {
		if !os.is_executable(binary) {
			return err
		}
		binary
	})
	child.set_args(args)
	child.use_pgroup = true
	child.set_redirect_stdio()
	child.run()
	return child
}

fn stop(mut child os.Process) {
	if child.is_alive() {
		child.signal_term()
		timer := time.new_stopwatch()
		for child.is_alive() && timer.elapsed() < time.second {
			time.sleep(poll_interval)
		}
		if child.is_alive() {
			child.signal_pgkill()
			child.wait()
		}
	}
	child.close()
}

fn (mut app TestApp) record() ! {
	text := app.process.stdout_read() + app.process.stderr_read()
	if text != '' {
		app.log_file.write_string(text)!
		app.log_file.flush()
	}
}

fn (mut app TestApp) close() {
	if app.process.is_alive() {
		app.process.signal_pgkill()
		app.process.wait()
	}
	app.record() or {}
	app.process.close()
	app.log_file.close()
}

fn start_display() !&os.Process {
	bounds := '${screen_width}x${screen_height}x${screen_depth}'
	mut server := start_process('Xvfb', ['-displayfd', '1', '-screen', '0', bounds, '-nolisten',
		'tcp', '-noreset'])!
	mut ready := false
	defer {
		if !ready {
			stop(mut server)
		}
	}
	timer := time.new_stopwatch()
	mut output := ''
	for server.is_alive() && timer.elapsed() < state_timeout {
		output += server.stdout_read()
		if output.contains('\n') {
			number := output.trim_space()
			if number.len == 0 || !number.bytes().all(it.is_digit()) {
				return error('Unexpected private Xvfb display: ${output}')
			}
			os.setenv('DISPLAY', ':${number}', true)
			os.unsetenv('XAUTHORITY')
			ready = true
			return server
		}
		time.sleep(poll_interval)
	}
	return error('Private Xvfb failed to start: ${server.stderr_read()}')
}

fn properties(window string, name string) !string {
	return command('xprop', '-id', window, name)
}

fn geometry(window string) !Geometry {
	output := command('xdotool', 'getwindowgeometry', '--shell', window)!
	mut values := map[string]int{}
	for line in output.split_into_lines() {
		key, value := line.split_once('=') or { continue }
		if key in ['X', 'Y', 'WIDTH', 'HEIGHT'] {
			values[key] = strconv.atoi(value)!
		}
	}
	if values.len != 4 {
		return error('Incomplete window geometry: ${output}')
	}
	return Geometry{values['X'], values['Y'], values['WIDTH'], values['HEIGHT']}
}

fn (mut app TestApp) wait_geometry(expected Geometry) ! {
	timer := time.new_stopwatch()
	for timer.elapsed() < state_timeout {
		app.record()!
		if geometry(app.window)! == expected {
			return
		}
		time.sleep(poll_interval)
	}
	return error('${app.name}: expected geometry ${expected}, got ${geometry(app.window)!}')
}

fn diagnose_startup(name string, pid int, wm_pid int, logs string) {
	eprintln(call(['xwininfo', '-root', '-tree']).output)
	eprintln(call(['ps', '-o', 'pid,stat,wchan:24,comm', '-p', pid.str()]).output)
	if _ := os.find_abs_path_of_executable('gdb') {
		for label, target in {
			'${name}-startup': pid
			'window-manager':  wm_pid
		} {
			trace := call(['gdb', '-batch', '-ex', 'set pagination off', '-ex', 'thread apply all bt',
				'-p', target.str()]).output
			os.write_file(os.join_path(logs, label + '-stack.log'), trace) or {}
			eprintln(trace)
		}
	}
}

fn start_example(name string, root string, logs string, wm_pid int) !TestApp {
	path := os.join_path(logs, name + '.log')
	mut file := os.create(path)!
	mut child := start_process(os.join_path(root, name), []) or {
		file.close()
		return err
	}
	mut app := TestApp{ name: name, path: path, process: child, log_file: file }
	mut started := false
	defer {
		if !started {
			app.close()
		}
	}
	timer := time.new_stopwatch()
	for timer.elapsed() < startup_timeout {
		app.record()!
		if !app.process.is_alive() {
			app.record()!
			eprintln(os.read_file(path) or { '' })
			eprintln(call(['xwininfo', '-root', '-tree']).output)
			return error('Failed to open ${name}. See ${path}')
		}
		result := call(['xdotool', 'search', '--all', '--onlyvisible', '--pid', child.pid.str(),
			'--name', '^V ImGui:'])
		window := result.output.trim_space().split_into_lines()
		if result.exit_code == 0 && window.len == 1 && window[0] != ''
			&& window[0].bytes().all(it.is_digit()) {
			app.window = window[0]
			command('xdotool', 'windowactivate', '--sync', app.window) or {
				eprintln(call(['xprop', '-id', app.window, '_NET_WM_STATE']).output)
				eprintln(os.read_file(os.join_path(logs, 'window-manager.log')) or { '' })
				return err
			}
			time.sleep(focus_settle_time)
			started = true
			return app
		}
		time.sleep(poll_interval)
	}
	diagnose_startup(name, child.pid, wm_pid, logs)
	return error('No visible ${name} window within ${startup_timeout}. See ${path}')
}

fn (mut app TestApp) quit() ! {
	command('xdotool', 'windowactivate', '--sync', app.window)!
	time.sleep(focus_settle_time)
	command('xdotool', 'key', 'Escape')!
	timer := time.new_stopwatch()
	for timer.elapsed() < state_timeout {
		app.record()!
		if !app.process.is_alive() {
			app.record()!
			log_text := os.read_file(app.path)!
			lower := log_text.to_lower_ascii()
			if app.process.code != 0
				|| ['vuid-', 'validation error', 'segmentation', 'assert', 'fatal'].any(lower.contains(it)) {
				return error('${app.name} exited ${app.process.code}. See ${app.path}\n${log_text}')
			}
			return
		}
		time.sleep(poll_interval)
	}
	return error('Escape did not quit ${app.name}')
}

fn fullscreen_test(root string, logs string, wm_pid int, desktop_mode string) ! {
	fullscreen := Geometry{0, 0, screen_width, screen_height}
	for name in examples {
		mut app := start_example(name, root, logs, wm_pid)!
		defer { app.close() }
		normal := geometry(app.window)!
		frame := properties(app.window, '_NET_FRAME_EXTENTS')!
		command('xdotool', 'keydown', 'F11')!
		app.wait_geometry(fullscreen)!
		time.sleep(key_hold_time)
		held := geometry(app.window)!
		command('xdotool', 'keyup', 'F11')!
		if held != fullscreen || !properties(app.window, '_NET_FRAME_EXTENTS')!.contains('= 0, 0, 0, 0')
			|| command('xrandr', '--current')! != desktop_mode {
			return error('${name}: holding F11 changed fullscreen geometry, decorations or display mode')
		}
		time.sleep(100 * time.millisecond)
		command('xdotool', 'key', 'F11')!
		app.wait_geometry(normal)!
		if properties(app.window, '_NET_FRAME_EXTENTS')! != frame {
			return error('${name}: F11 did not restore frame decorations')
		}
		app.quit()!
		println('PASS: ${name} — F11, held key, restore geometry and Escape')
	}
}

fn maximized_test(root string, logs string, wm_pid int) ! {
	mut app := start_example('widget_gallery', root, logs, wm_pid)!
	defer { app.close() }
	normal := geometry(app.window)!
	command('wmctrl', '-i', '-r', app.window, '-b', 'add,maximized_vert,maximized_horz')!
	timer := time.new_stopwatch()
	for timer.elapsed() < state_timeout {
		app.record()!
		if properties(app.window, '_NET_WM_STATE')!.contains('_NET_WM_STATE_MAXIMIZED_VERT') {
			break
		}
		time.sleep(poll_interval)
	}
	time.sleep(transition_settle_time)
	maximized := geometry(app.window)!
	if normal == maximized {
		return error('Window manager did not maximize the gallery')
	}
	command('xdotool', 'key', 'F11')!
	app.wait_geometry(Geometry{0, 0, screen_width, screen_height})!
	command('xdotool', 'key', 'F11')!
	app.wait_geometry(maximized)!
	command('wmctrl', '-i', '-r', app.window, '-b', 'remove,maximized_vert,maximized_horz')!
	app.wait_geometry(normal)!
	app.quit()!
	println('PASS: Fullscreen preserves maximized state and normal restore bounds')
}

fn (mut app TestApp) wait_gallery(report string, label string, ready fn (GallerySnapshot) bool) !GallerySnapshot {
	timer := time.new_stopwatch()
	mut observed := ''
	for timer.elapsed() < state_timeout {
		app.record()!
		if !app.process.is_alive() {
			return error('The gallery exited while waiting for ${label}. See ${app.path}')
		}
		if value := os.read_file(report) {
			observed = value
			snapshot := json2.decode[GallerySnapshot](value)!
			if ready(snapshot) {
				return snapshot
			}
		}
		time.sleep(poll_interval)
	}
	return error('Timed out waiting for ${label}. Last gallery state: ${observed}')
}

fn (mut app TestApp) click_gallery_target(report string, name_field bool) ! {
	initial := app.wait_gallery(report, 'visible gallery controls', fn (state GallerySnapshot) bool {
		return state.name.visible && state.popup_button.visible
	})!
	target := if name_field { initial.name } else { initial.popup_button }
	if target.x < gallery_saved_x || target.y < gallery_saved_y {
		return error('The gallery did not load the displaced test layout: ${target}')
	}
	if target.width <= 0 || target.height <= 0 {
		return error('Invalid gallery target bounds: ${target}')
	}
	command('xdotool', 'mousemove', '--window', app.window,
		int(target.x + target.width / 2).str(), int(target.y + target.height / 2).str())!
	command('xdotool', 'mousedown', '1')!
	// Acknowledge the native press before releasing it, including on slow software renders.
	app.wait_gallery(report, 'gallery control press', fn [name_field] (state GallerySnapshot) bool {
		return if name_field { state.name.active } else { state.popup_button.active }
	}) or {
		command('xdotool', 'mouseup', '1') or {}
		return err
	}
	command('xdotool', 'mouseup', '1')!
}

fn raw_gallery_test(root string, logs string, wm_pid int) ! {
	original_directory := os.getwd()
	scratch := os.join_path(os.temp_dir(), 'widget-gallery-shortcuts-' + rand.uuid_v4())
	os.mkdir(scratch, mode: 0o700)!
	defer {
		os.unsetenv('VIMGUI_GALLERY_SHORTCUT_REPORT')
		os.chdir(original_directory) or {}
		os.rmdir_all(scratch) or {}
	}
	for target in ['editing', 'a popup'] {
		scene := os.join_path(scratch, target)
		os.mkdir(scene)!
		os.chdir(scene)!
		// Exercise a saved layout with the gallery displaced from its default position.
		os.write_file('imgui.ini', '[Window][Widget gallery]\nPos=${gallery_saved_x},${gallery_saved_y}\nSize=640,620\nCollapsed=0\n')!
		report := os.join_path(scene, 'gallery-state.json')
		os.setenv('VIMGUI_GALLERY_SHORTCUT_REPORT', report, true)
		mut app := start_example('widget_gallery', root, logs, wm_pid)!
		defer { app.close() }
		name_field := target == 'editing'
		app.click_gallery_target(report, name_field)!
		if name_field {
			command('xdotool', 'type', '--clearmodifiers', 'Escape cancels this edit')!
			app.wait_gallery(report, 'active text edit', fn (state GallerySnapshot) bool {
				return state.name.active && state.name_has_text
			})!
		} else {
			app.wait_gallery(report, 'open popup', fn (state GallerySnapshot) bool {
				return state.popup_open
			})!
		}
		command('xdotool', 'key', 'Escape')!
		app.wait_gallery(report, 'Escape dismissing ${target}', fn [name_field] (state GallerySnapshot) bool {
			return if name_field {
				!state.name.active && !state.name_has_text
			} else {
				!state.popup_open
			}
		})!
		app.quit()!
		println('PASS: Escape dismisses ${target} before quitting')
	}
}

fn run(args []string) ! {
	if args in [['-h'], ['--help']] {
		println(usage)
		return
	}
	if args.len !in [1, 2] || (args.len == 2 && args[1] !in ['', '--raw-gallery']) {
		return error(usage)
	}
	root := os.abs_path(args[0])
	if !os.is_dir(root) {
		return error('Missing example directory: ${root}')
	}
	logs := os.join_path(root, 'shortcut-logs')
	os.mkdir_all(logs)!
	mut manifests := os.glob('/usr/share/vulkan/icd.d/lvp_icd*.json')!
	manifests.sort()
	if manifests.len == 0 {
		return error('Lavapipe is required for the private X11 session')
	}
	os.setenv('VK_DRIVER_FILES', manifests[0], true)
	os.setenv('VK_ICD_FILENAMES', manifests[0], true)
	os.setenv('VK_INSTANCE_LAYERS', 'VK_LAYER_KHRONOS_validation', true)
	os.unsetenv('WAYLAND_DISPLAY')
	os.unsetenv('VIMGUI_SMOKE_FRAMES')
	os.unsetenv('VIMGUI_GALLERY_SHORTCUT_REPORT')
	os.setenv('XDG_SESSION_TYPE', 'x11', true)
	mut server := start_display()!
	defer { stop(mut server) }
	wm_log := os.join_path(logs, 'window-manager.log')
	mut wm := TestApp{
		name:     'window manager'
		path:     wm_log
		log_file: os.create(wm_log)!
		process:  start_process('openbox', ['--sm-disable'])!
	}
	defer { wm.close() }
	timer := time.new_stopwatch()
	for {
		wm.record()!
		if call(['xprop', '-root', '_NET_SUPPORTING_WM_CHECK']).output.contains('window id') {
			break
		}
		if !wm.process.is_alive() || timer.elapsed() >= manager_timeout {
			return error('Openbox did not register with private Xvfb. See ${wm_log}')
		}
		time.sleep(poll_interval)
	}
	desktop := command('xrandr', '--current')!
	fullscreen_test(root, logs, wm.process.pid, desktop)!
	maximized_test(root, logs, wm.process.pid)!
	if args.len == 2 && args[1] == '--raw-gallery' {
		raw_gallery_test(root, logs, wm.process.pid)!
	}
}

run(os.args[1..]) or {
	eprintln(err)
	exit(1)
}
