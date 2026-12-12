"""Audit the renderer source profiles without invoking Haxe or Lime.

Run from a 2D engine checkout with its pinned local haxelibs installed.
"""
import re
from pathlib import Path
from xml.etree import ElementTree


OPENFL = Path(".haxelib/openfl/git/src/openfl")
LIME = Path(".haxelib/lime/git")
BGFX = "lime_bgfx_"
DEVICE = "src/lime/_internal/backend/native"
SCENE = ("Stage3D", "CubeTexture", "Matrix3D", "Vector3D", "Orientation3D",
         "PerspectiveProjection", "PerspectiveMatrix3D", "Utils3D", "AGALMiniAssembler")
OPERATIONS = ("create_texture", "create_texture_3d", "create_texture_cube",
              "update_texture_3d", "update_texture_cube", "set_view_transform",
              "alloc_transform", "set_transform", "set_transform_cached")
# Strip comments and string literals before checking executable identifiers.
LITERAL = re.compile(r'''//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*' ''', re.S | re.X)
DIRECTIVE = re.compile(r"#\s*(ifn?def|if|elseif|elif|else|endif|end)\b"
                       r"(?:[ \t]+(!?(?:openfl_2d_only|lime_2d_only|LIME_2D_ONLY))\b)?")


def profile(source, enabled):
    """Resolve profile guards. Keep all alternatives for unrelated target guards."""
    source = LITERAL.sub(" ", source)
    source = re.sub(r"(#if\s+)\((!?\w+_2d_only)\)", r"\1\2", source)
    output, stack = [], []
    active, start = True, 0
    for directive in DIRECTIVE.finditer(source):
        if active:
            output.append(source[start:directive.start()])
        kind, flag = directive.groups()
        if kind in ("if", "ifdef", "ifndef"):
            branch = None if flag is None else enabled != (flag.startswith("!") or kind == "ifndef")
            stack.append((active, branch))
            active = active and branch is not False
        elif kind in ("else", "elif", "elseif"):
            parent, branch = stack[-1]
            active = parent and branch is not True
        else:
            active, _ = stack.pop()
        start = directive.end()
    assert not stack, "unbalanced conditional"
    output.append(source[start:])
    return "".join(output)


def check(source, present=(), absent=(), label=""):
    for name in (*present, *absent):
        found = re.search(r"\b" + re.escape(name) + r"\b", source) is not None
        assert found == (name in present), f"{label}: {name} ({'present' if found else 'missing'})"


def read(path):
    return path.read_text(encoding="utf-8-sig")


def main():
    count = 0
    stale = (*SCENE, "__stage3D", "__frontBufferTexture", "__contextState", "__vertexConstants",
             "__fragmentConstants", "__vertexBufferUVT", "__vertexBufferDataUVT", "vertexBufferPositionUVT", "__rotationX", "__rotationY", "__scaleZ", "setDepthTest",
             "setProgramConstantsFromMatrix", "stage3Ds", "get_matrix3D")
    for path in OPENFL.rglob("*.hx"):
        check(profile(read(path), True), absent=stale, label=str(path))
        count += 1

    devices = [LIME / "src/lime/graphics/bgfx/BGFX.hx", LIME / DEVICE / "NativeBGFXRenderContext.hx"]
    texture_ops = ("createTexture", "createTexture3D", "updateTexture3D", "createTextureCube",
                   "updateTextureCube", "setViewTransform", "allocTransform", "setTransform", "setTransformCached")
    for enabled in (True, False):
        for path in devices:
            selected = profile(read(path), enabled)
            check(selected, present=("createTexture2D", "updateTexture2D", "setUniform", "setStencil"),
                  label=str(path))
            check(selected, **{"absent" if enabled else "present": texture_ops}, label=str(path))
        for path in [LIME / DEVICE / "NativeCFFI.hx", LIME / "project/src/bindings/bgfx/BGFXBindings.cpp"]:
            selected = profile(read(path), enabled)
            names = tuple(BGFX + op for op in OPERATIONS)
            check(selected, **{"absent" if enabled else "present": names}, label=str(path))
            check(selected, present=(BGFX + "create_texture_2d", BGFX + "update_texture_2d"), label=str(path))
        stars = profile(read(Path(".haxelib/flixel-addons/git/flixel/addons/display/FlxStarField.hx")), enabled)
        check(stars, present=("FlxStarField2D",), label="planar star field")
        check(stars, **{"absent" if enabled else "present": ("FlxStarField3D",)}, label="star field")
        matrix = profile(read(LIME / "src/lime/math/Matrix4.hx"), enabled)
        check(matrix, present=("createOrtho",), label="shader projection")
        check(matrix, **{"absent" if enabled else "present": ("createPerspective",)}, label="projection")
        display = profile(read(OPENFL / "display/DisplayObject.hx"), enabled)
        check(display, present=("get_rotation", "get_scaleX", "get_scaleY"), label="display transforms")
        check(display, **{"absent" if enabled else "present": ("rotationX", "rotationY", "scaleZ")})
        triangles = profile(read(OPENFL / "display/_internal/Context3DGraphics.hx"), enabled)
        if enabled:
            assert "uvtData.length >= numVertices * 3 ? 3 : 2" in triangles
            assert "uvtData[uvOffset + 2]" not in triangles
            assert "vertexBufferData[offset + 0] = vertices[vertOffset];" in triangles
        else:
            assert "uvtData[uvOffset + 2]" in triangles
        stage = profile(read(OPENFL / "display/Stage.hx"), enabled)
        assert "public var context3D(default, null):Context3D;" in stage
        check(stage, absent=("context2D", "Context2D"), label="stage context")
        for name in SCENE:
            path, = OPENFL.rglob(name + ".hx")
            check(profile(read(path), enabled), **{"absent" if enabled else "present": (name,)}, label=str(path))
    binding = profile(read(LIME / "project/src/bindings/bgfx/BGFXBindings.cpp"), True)
    assert "flags &= ~(BGFX_STATE_WRITE_Z | BGFX_STATE_DEPTH_TEST_MASK)" in binding
    assert "flags &= ~(BGFX_CLEAR_DEPTH | BGFX_CLEAR_DISCARD_DEPTH)" in binding
    assert binding.count("bgfx::setViewClear(") == binding.count("viewClearFlags(flags)") == 3
    assert "bgfx::setState(flags," in binding
    native = profile(read(devices[1]), True)
    assert native.count("flags &= ~(CLEAR_DEPTH | CLEAR_DISCARD_DEPTH)") == 3
    assert "state &= ~Int64.make(0x00000040, 0x000000F0)" in native

    # Cross-check the Haxe state masks against the pinned native header.
    header = read(LIME / "project/lib/bgfx/include/bgfx/defines.h")
    def bits(name):
        return int(re.search(r"#define " + name + r"\s+UINT(?:16|64)_C\((0x[0-9a-fA-F]+)\)", header)[1], 16)
    depth_bits = bits("BGFX_STATE_WRITE_Z") | bits("BGFX_STATE_DEPTH_TEST_MASK")
    assert depth_bits == (0x40 << 32) | 0xF0
    clear_bits = bits("BGFX_CLEAR_DEPTH") | bits("BGFX_CLEAR_DISCARD_DEPTH")
    assert clear_bits == 0x0802
    for path in devices:
        for name in ("STATE_DEFAULT", "STATE_WRITE_MASK"):
            values = []
            for enabled in (False, True):
                match = re.search(name + r":Int64 = Int64.make\((0x\w+), (0x\w+)\)", profile(read(path), enabled))
                high, low = (int(word, 16) for word in match.groups())
                values.append((high << 32) | low)
            assert values[1] == values[0] & ~depth_bits, name
    assert not (OPENFL / "display/Context2D.hx").exists()
    for name in ("display/BitmapData.hx", "media/Video.hx"):
        assert "VERTEX_BUFFER_STRIDE:Int = 4;" in profile(read(OPENFL / name), True)
    for path in (OPENFL / "display").rglob("Context3D*.hx"):
        source = profile(read(path), True)
        assert "vertexBuffer, 0, FLOAT_3" not in source, path
        assert "vertexBuffer, 3, FLOAT_2" not in source, path
    backend = profile(read(OPENFL / "display3D/backends/bgfx/BGFXContext3D.hx"), True)
    assert "layout.add(BGFXAttrib.POSITION, 2," in backend
    assert "__presentVertexBuffer.uploadFromArray(vertexData, 0, 4)" in backend
    assert "__presentVertexBuffer, 2, Context3DVertexBufferFormat.FLOAT_2" in backend
    for target in ("android", "ios", "linux", "mac", "webassembly", "windows"):
        workflow = read(LIME / ".github/workflows" / (target + ".yml"))
        commands = [line for line in workflow.splitlines()
                    if f"lime rebuild {target} " in line and not line.lstrip().startswith("#")]
        assert commands and all("-D lime_2d_only" in line for line in commands), target
    project = read(Path("project.hxp"))
    assert 'addMacroFlag("macros.Rendering2DCheck.install()")' in project
    for flag in ("openfl_2d_only", "lime_2d_only"):
        assert f'setDefine("{flag}");' in project and f'setHaxedef("{flag}");' in project
    assert 'defines.exists("PNG") ? []' in project and 'imageFolders.push("images-png")' in project
    assert ElementTree.parse(LIME / "project/Build.xml").find(
        './/compilerflag[@value="-DLIME_2D_ONLY"][@if="lime_2d_only"]') is not None
    assert '<haxedef name="lime_2d_only" if="lime_2d_only" />' in read(LIME / "include.xml")
    print(f"Passed source checks across {count} OpenFL modules and both Lime binding profiles.")


if __name__ == "__main__":
    main()
