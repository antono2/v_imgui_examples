# Changelog

## Unreleased

- Reuse the render-finished semaphore only after the swapchain image it belongs
  to is acquired again. This keeps Vulkan presentation from racing semaphore
  reuse in the shared GLFW/Vulkan host.
- Use the Windows TinyCC bootstrap for the tested V3 compiler on Windows.
  Linux keeps its existing tested TinyCC bootstrap.
