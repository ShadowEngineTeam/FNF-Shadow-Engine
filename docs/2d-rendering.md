# GPU-backed 2D rendering

The engine enables `openfl_2d_only` and `lime_2d_only` for every target. HaxeFlixel submits sprite rectangles and affine transforms in draw order. OpenFL packs bitmap vertices into four floats (X, Y, U, V) and sends two position floats per vertex and two indexed triangles per quad. Existing sprite and camera shaders receive the same uniforms, texture samplers and 4×4 orthographic projection. [Project configuration](../project.hxp) · [HaxeFlixel quad batch](https://github.com/ShadowEngineTeam/flixel/blob/43a4258fca0f9e474ef4e3e70328cdd90eb4a54e/flixel/graphics/tile/FlxDrawQuadsItem.hx#L116)

## Engine and mod API

The display list, camera capture, shader precompiler and diagnostics share the GPU device exposed by `stage.context3D`. Camera capture recreates its renderer when the stage device changes. Sprite overlap follows draw order, including Lua's `zIndex`. The Sserafim stage creates its perspective effect by skewing a 2D sprite. [Camera capture](../source/engine/backend/BitmapDataUtil.hx) · [Shader precompiler](../source/engine/shaders/ShaderPrecompiler.hx) · [Perspective floor](../assets/funkin_resources/preload/stages/props/PerspectiveSprite.hx)

The profile excludes Stage3D, cube textures, Flash 3D geometry types and the AGAL assembler from Haxe compilation. Display objects store planar rotation and scale. Textured triangles use XY positions and UV pairs. For older UVT triples, the renderer reads U and V at stride three and ignores the perspective weight. Mods that use X/Y tilt, Z scale, or Stage3D need porting. Sprite and camera shaders continue to use GLSL. OpenFL's internal GPU device draws the display list, filters and video textures.

Lime excludes the encoded texture loader, cube and volume texture operations, and raw model/view transform submissions from its 2D BGFX bindings. The game can still display perspective-looking artwork and shader effects.

## Depth and masking

Lime masks depth tests, depth writes and depth clears on GPU submissions, including raw state flags. The dedicated native bindings enforce the same masks. Stencil operations still clip masks and rotated scroll rectangles. Lime requests a stencil-only swap chain on WebGPU and Vulkan. Vulkan can fall back to a combined attachment. For offscreen masks, OpenFL checks support before selecting the stencil-only format on those backends. Other backends retain a combined attachment for mask compatibility.

## Verification

The matching engine, Flixel, Flixel Addons, OpenFL and Lime branches are named `codex/2d-renderer`. The engine records the fork commits in [hmm.json](../hmm.json). A fresh remote install requires those commits to be available from the configured forks. The Lime workflows pass `-D lime_2d_only` for desktop, mobile and WebAssembly. The checked-in native binaries still require rebuilding to exclude the unused 3D bindings.

The build registers `macros.Rendering2DCheck` to flag excluded types and API members if a dependency update restores them. Repeatable source checks are on the engine branch `codex/2d-rendering-checks` in `tools/check_2d_renderer.py`. They run with Python and the pinned fork sources. Earlier source checks covered the engine's 2D API calls, Stage3D exclusion, depth and stencil state, both OpenFL profile configurations and the Haxe/C++ window flag. A numerical check of the specialized orthographic projection matched the baseline across all 16 output elements in 19,440 finite-input cases.

WebAssembly with PNG assets is the runtime test target. From the engine's local haxelib environment, rebuild Lime with `lime rebuild webassembly -release -nocffi -D lime_2d_only -D PNG`, then build the game with `lime build webassembly -D PNG`. Browser checks should cover sprite and HUD overlap, nested masks, a shader-enabled song, camera capture, resize and context restoration. Compilation, browser output and frame time for these edits are pending.
