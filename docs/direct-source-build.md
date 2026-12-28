# Direct source build

Use this Ubuntu x86-64 example when V, Git, CMake, a C/C++ toolchain and the
Vulkan and GLFW development packages are already installed. See the [guided
setup](../README.md#build-from-source) for other environments.

```bash
export VMODULES="${VMODULES:-$HOME/.vmodules}"
export VULKAN_SDK=/usr
export GLFW_INCLUDE=/usr/include
export GLFW_LIB=/usr/lib/x86_64-linux-gnu

v install antono2.imgui@v0.4.0
(
  cd "$VMODULES/antono2/imgui" &&
  ./build_vimgui.vsh --linkage shared --glfw system
)

git clone https://github.com/antono2/v_imgui_examples
cd v_imgui_examples
v -no-memory-limit -path "$VMODULES/antono2|@vlib|@vmodules" run .
```

Use an absolute directory for `VMODULES` so both checkouts resolve the same
dependency store. The generated ImGui and ImPlot bindings can require about
11 GiB of RAM or swap during compilation. The `-no-memory-limit` option lifts
V's default compiler memory guard.

In a graphical session with a Vulkan-capable driver, the docking build opens a
window with a main-viewport dockspace and a checkbox for detached platform
windows. The Standard build pinned by this checkout uses the companion
`v0.4.0-standard` release under the same V import and opens independent
floating windows. For source work with the current standard branch, see the
[separate `antono2.imgui_std` module](https://github.com/antono2/imgui/tree/standard#install).
The example source in this checkout imports `antono2.imgui`.
