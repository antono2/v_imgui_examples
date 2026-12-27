# Example validation before release

Build and rendering results are recorded in the PR checks. See
[the 2026-10-03 interaction report](validation-2026-10-03.md) for completed checks,
the viewport fix and the remaining device checks.
[The 2026-10-09 follow-up](validation-2026-10-09.md) records the Linux startup
fix, dependency checks and desktop patch release scope. Checked interaction
items below describe the recorded earlier sessions; they do not imply a new
manual session for each release.

## Automated checks

The docking preview checks use the exact ImGui #145 revision recorded as
`imgui_preview` in `compatibility.json`. The desktop release pin stays in
`v.mod` until the new ImGui release is available. The Android checks exercise
the same preview commit, and the standard lane uses its existing standard tag.

```sh
v run setup.vsh --install --imgui-preview --example widget_gallery
```

Use an isolated module directory to keep the released build available while
testing the preview. [ImGui migration guide](https://github.com/antono2/imgui/blob/a8228835ed1322ae7296a60dbee09719df3968da/docs/migrating-0.4.0.md)

- Compile all desktop examples on Linux and Windows with pinned dependencies.
- Compile and render the standard ImGui variant on Linux.
- Render with Lavapipe, Xvfb and Vulkan validation; reject errors and require clean shutdown.
- Render 660 dashboard frames to cross the 600-sample ring boundary.
- Compile Android V UI and package signed debug APKs for armeabi-v7a, arm64-v8a and x86_64.
- Check package identity and the native V UI export.
- Keep current dependency masters as an advisory compatibility check.
- Check actual headless demo layouts with V regression tests at 100% and 200%
  text size. Clipboard feedback, scrolling previews, counters and plot visibility
  must preserve following hit targets. The gallery and touch checks cover raw
  and accessible views at widths of 360, 560 and 1000 pixels.

After building the Linux portable release's native library, run these geometry
checks with the same compiler and `VMODULES` as the release build:

```sh
GLFW_INCLUDE=/usr/include GLFW_LIB=/usr/lib/x86_64-linux-gnu v run scripts/test_demo_geometry.vsh
```

These checks render real ImGui frames without a GPU or platform window. Android
IME input and native accessibility adapter interactions remain separate checks.

After preparing the native dependencies, build the desktop examples and run
the Linux rendering smoke check.

```sh
v run scripts/build_desktop.vsh --output "$PWD/build" -cc gcc
v run scripts/smoke_desktop.vsh "$PWD/build"
```

Use `v run scripts/build_desktop.vsh --check` to check all three examples without
writing executables. Both modes accept additional V compiler flags.

Install Xvfb, Lavapipe, and Vulkan validation layers. The command accepts a
directory with the individual executables or the packaged `examples` launcher
and writes a log per example under `smoke-logs/` in that directory.

## Desktop interaction

The Linux startup regression uses a private Xvfb display and a V X11 manager
fixture. It checks ordinary startup, a handover to Openbox after a pending map
request, a dropped first request, a permanently unavailable mapping, and an
explicitly minimized window. Successful cases render three frames with Lavapipe
and Vulkan validation. Failure cases must return through the five-second
visibility deadline, rather than hanging inside GLFW's synchronous show call.

```sh
v run tests/desktop/window_startup.v build/glfw_vulkan
```

This check requires Xvfb, Openbox, X11 development headers, Lavapipe and Vulkan
validation layers. Source and portable-package CI retain `startup-logs` even
on failure. The shared host uses asynchronous requests on X11; other GLFW
platforms retain their normal show behavior.
Source CI also rebuilds the declared GLFW 3.4 version and repeats the cases
without a linked Xlib dependency. This exercises GLFW's local Xlib loading;
accessibility libraries must not mask that path by exposing Xlib globally.

- [x] Type a name; verify it appears in Details.
- [x] Change the gallery checkbox, slider and combo; reopen the popup and secondary windows.
- [x] Resize table columns and the main window; collapse/reopen windows.
- [x] Close and reopen the upstream demo.
- [x] Try standard and docking variants; toggle dockspace and platform viewports where supported.
- [x] Change plot amplitude/frequency and series visibility, including legend clicks.
- [x] Pan/zoom waveforms; pause/resume/reset history and observe a full wrap.
- [x] Close each application normally.
- [x] Escape quits each desktop example; active text editing and popups consume it first.
- [x] F11 toggles borderless fullscreen, preserves normal/maximized restore bounds and does not repeat while held.

Run `v run tests/desktop/shortcuts.vsh binary-dir --raw-gallery` for keyboard checks
of source builds, or omit `--raw-gallery` for accessible release builds. The
check uses its own Xvfb display with Openbox, xdotool, xprop and wmctrl.
The raw gallery check uses a displaced saved layout. It locates the Name field
and popup button from their live bounds and waits for each control to acknowledge
the interaction before pressing Escape.
It also checks that the display mode is unchanged and enables Vulkan validation
while toggling fullscreen. These keyboard checks were verified locally on Linux.

## Android interaction

Record the APK revision, ABI, device/Android version, keyboard app and languages.
Install the matching debug APK; its launcher label is **V ImGui Touch Examples**.

- [x] Tap the counter repeatedly and check the progress indicator.
- [x] Enter ASCII and non-ASCII text; select and replace part of it with the native keyboard.
- [x] Move the cursor with touch and hardware keys, where available.
- [x] Hide the keyboard with Back, then tap the active field to reopen it.
- [x] Copy/read clipboard text, including non-ASCII text; clear the preview.
- [x] Confirm Copy all text needs no selection; verify empty-field, copy, read and clear feedback.
- [x] Swipe static text and empty space in both directions; retain normal text selection and slider interaction.
- [x] Rotate while editing; confirm text, count and zoom survive window recreation.
- [x] Background/resume the app and repeat an edit.
- [x] Change zoom, use portrait/landscape and reach the bottom controls by scrolling.
- [x] Adapt to visible/hidden navigation bars and keyboard; keep the bottom controls inside the usable area.
- [x] Relaunch after process termination; confirm the sample starts with fresh state.
- [x] Check logcat for crashes, Vulkan errors or failed input initialization.

```sh
adb logcat -s vimgui-android-demo:I AndroidRuntime:E
```

Release only after reviewing CI results and recording the interactive results.
No physical-device or assistive-technology coverage is implied by compilation.

## Integrated accessibility release checks

The portable workflow renders each Linux bundle after copying its dependencies
and exercises the gallery through the real AT-SPI bus, including native roles,
button actions, status, high contrast, 200% text, off-screen list focus/selection
and view switching. Windows bundles are checked for missing imported runtime
DLLs. The Windows workflow also opens the packaged gallery in a runner's user
session and checks UI Automation actions, text/selection, list selection and
exact scroll percentages. Narrator speech still needs manual validation.
Unicode selected-text reads use the native `IUIAutomation` client API. The
legacy .NET selected-range wrapper also crashes against Windows' built-in
RichEdit on this runner; the comparison and reproduction instructions are in
[upstream's text checks](https://github.com/antono2/imgui/blob/master/tests/accessibility/README.md).

On the connected Android tablet, the integrated accessibility build passed native
roles/actions, checkbox state, progress ranges, Unicode text and UTF-16 selection,
full-field clipboard copy/read and feedback, zoom, scrolling from static text
and resume state. Repeat with the final release APK and test portrait/landscape,
visible system navigation bars and IME. Check TalkBack spoken navigation manually;
provider action tests do not establish the quality of spoken announcements.

The Android build uses the `imgui_android` commit from `compatibility.json`
for ImGui's V build entry point. It defaults to
`build/android-host/antono2/imgui`. Set `IMGUI_DIR` to reuse a checkout
of that exact commit.

Install a JDK, CMake, Ninja and the Android SDK and NDK. CI uses JDK 17 and
installs the Android packages with `v run scripts/android_ci.vsh install`.
Set `ANDROID_NDK_HOME` to the installed NDK for a local build. Use the V
revision from `compatibility.json` to build the accessibility-enabled debug APK
and run its instrumentation on the selected device.

```sh
ANDROID_ABI=x86_64 VIMGUI_ANDROID_APPLICATION_UI=1 v run scripts/build_android.vsh --build-only
v run scripts/test_android_accessibility.vsh
```

Choose the device's ABI for the build. Set `ANDROID_SERIAL` when more than one
device is connected. The test reads the ABI from the device and uses the
corresponding `build/android-touch-ABI` directory by default.

| Environment variable | Use |
| --- | --- |
| `JAVAC` | Select the Java compiler if `javac` is outside your PATH. |
| `VIMGUI_ANDROID_BUILD_DIR` | Use the same custom build directory for the APK and instrumentation. |
| `VIMGUI_ANDROID_TEST_APK` | Test a signed release APK in place of the debug APK. |
| `VIMGUI_ANDROID_TEST_KEYSTORE` | Sign the instrumentation APK with the app's certificate. |
| `VIMGUI_ANDROID_TEST_PASSWORD_FILE` | Read the release signing password from a file. |

A debug installation with a different certificate must be removed first.
Uninstalling it removes its saved demo data.

## Audio playground

See [audio validation](audio-playground.md#automated-validation) for isolated native input tests at 100–200% scaling on a 1080p display, compact-window scrolling, and real stereo audio loopback checks. The audio workflow builds Linux, macOS and Windows; physical-device presentation remains a separate check.
