# GPU-backed 2D rendering

The engine enables `openfl_2d_only` and `lime_2d_only` for every target. HaxeFlixel submits sprite rectangles and affine transforms in draw order. OpenFL sends two position floats per vertex and two indexed triangles per quad. Existing sprite and camera shaders receive the same uniforms, texture samplers and 4×4 orthographic projection. [Project configuration](../project.hxp) · [HaxeFlixel quad batch](https://github.com/ShadowEngineTeam/flixel/blob/8a35b292a67fa88ed7de05212946850e9c470b5c/flixel/graphics/tile/FlxDrawQuadsItem.hx#L116)

## Engine and mod API

`stage.context2D` provides GPU bitmap drawing, shader preparation and precompilation, and renderer diagnostics. OpenFL creates it with the stage's GPU device and replaces it after context loss. Camera captures use the stage's context for the current frame. Sprite overlap follows draw order, including Lua's `zIndex`. The Sserafim stage creates its perspective effect by skewing a 2D sprite. [Camera capture](../source/engine/backend/BitmapDataUtil.hx) · [Shader precompiler](../source/engine/shaders/ShaderPrecompiler.hx) · [Perspective floor](../assets/funkin_resources/preload/stages/props/PerspectiveSprite.hx)

The profile removes Stage3D layers, the display object's `transform.matrix3D` property and the cube-texture factory from the stage rendering path. Mods that request a Stage3D layer require porting. OpenFL still uses its internal GPU device implementation for display-list draws, filters and video textures.

## Depth and masking

OpenFL omits depth tests, depth writes and depth clears from ordinary display-list submissions. Stencil operations still clip masks and rotated scroll rectangles. Lime requests a stencil-only swap chain on WebGPU and Vulkan. Vulkan can fall back to a combined attachment. For offscreen masks, OpenFL checks support before selecting the stencil-only format on those backends. Other backends retain a combined attachment for mask compatibility.

## Verification

The matching engine, OpenFL and Lime branches are named `codex/2d-renderer`. The engine records the fork commits in [hmm.json](../hmm.json). A fresh remote install requires those commits to be available from the configured forks. The prebuilt Lime binaries predate the native swap-chain edit.

Source checks covered the engine's 2D API calls, Stage3D exclusion, depth and stencil state, both OpenFL profile configurations and the Haxe/C++ window flag. A numerical check of the specialized orthographic projection matched the baseline across all 16 output elements in 19,440 finite-input cases.

WebAssembly with PNG assets is the runtime test target. From the engine's local haxelib environment, rebuild Lime with `lime rebuild webassembly -release -nocffi -D PNG`, then build the game with `lime build webassembly -D PNG`. Browser checks should cover sprite and HUD overlap, nested masks, a shader-enabled song, camera capture, resize and context restoration. Compilation, browser output and frame time for these edits are pending.
