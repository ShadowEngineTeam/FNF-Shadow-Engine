package backend;

#if emscripten
@:cppFileCode('
#include <emscripten.h>

EM_JS(int, se_get_renderer_option, (), {
	const requested = Module["limeRenderer"] || new URLSearchParams(location.search).get("renderer") || "";
	for (const entry of requested.toLowerCase().split(/[,;]/)) {
		const name = entry.trim();
		if (name === "webgpu") return 1;
		if (name === "webgl") return 2;
	}
	return 0;
});

EM_JS(void, se_save_renderer_option, (int index), {
	const selected = ["auto", "webgpu", "webgl"][index] || "auto";
	const url = new URL(location.href);
	const order = selected === "webgpu" ? "webgpu,webgl" : selected;
	try {
		localStorage.setItem("shadow-engine.renderer", order);
		url.searchParams.delete("renderer");
	} catch (error) {
		url.searchParams.set("renderer", order);
	}
	history.replaceState(history.state, "", url.href);
});
')
class RenderSettings
{
	static final modes:Array<String> = ['Auto', 'WebGPU', 'WebGL'];

	public static function getRendererNames():Array<String>
		return modes.copy();

	/** Displays the requested renderer. The page supplies the renderer list before Lime creates the window. **/
	public static function loadRendererPreference():Void
	{
		final index:Int = untyped __cpp__('se_get_renderer_option()');
		ClientPrefs.data.renderer = modes[index] ?? modes[0];
	}

	public static function saveRenderer():Void
	{
		final index:Int = modes.indexOf(ClientPrefs.data.renderer);
		untyped __cpp__('se_save_renderer_option({0})', index);
	}
}
#else
import lime.graphics.bgfx.BGFX;
import lime.graphics.bgfx.BGFXRendererType;

/**
 * The Renderer and Low Latency options.
 *
 * The renderer is picked before the window is made, so it is kept in `renderer.txt`, which
 * templates/haxe/ApplicationMain.hx reads into `SDL_LIME_BGFX_RENDERER`, and takes a restart.
 */
class RenderSettings
{
	public static inline final FILE:String = 'renderer.txt';

	public static final LOW_LATENCY_MODES:Array<String> = ['Off', 'On', 'Boost'];

	public static function getRendererNames():Array<String>
	{
		final names:Array<String> = ['Auto'];

		for (type in BGFX.getSupportedRenderers() ?? [])
		{
			final name:Null<String> = getRendererName(type);

			if (name != null && !names.contains(name))
				names.push(name);
		}

		return names;
	}

	public static function getRendererName(type:BGFXRendererType):Null<String>
	{
		return switch (type)
		{
			case DIRECT3D11: 'Direct3D11';
			case DIRECT3D12: 'Direct3D12';
			case METAL: 'Metal';
			case VULKAN: 'Vulkan';
			case OPENGL: 'OpenGL';
			case OPENGLES: 'OpenGLES';
			default: null;
		}
	}

	/**
	 * The renderers to try, in order: the chosen one, then the ones lime picks on its own,
	 * so a renderer that cannot start does not stop the game from opening.
	 */
	public static function getRendererTable(name:String):String
	{
		if (name == null || name == 'Auto')
			return '';

		final table:Array<String> = [name.toLowerCase()];

		for (fallback in #if windows ['d3d11', 'vulkan', 'opengl', 'opengles'] #elseif (mac || ios) ['metal'] #else ['vulkan', 'opengl', 'opengles'] #end)
			if (fallback != table[0] && !(fallback == 'd3d11' && table[0] == 'direct3d11'))
				table.push(fallback);

		table.push('software');
		return table.join(',');
	}

	public static function saveRenderer():Void
	{
		try
		{
			sys.io.File.saveContent(lime.system.System.applicationStorageDirectory + FILE, getRendererTable(ClientPrefs.data.renderer));
		}
		catch (e:haxe.Exception)
		{
			trace('Could not save the renderer: ${e.message}');
		}
	}

	#if desktop
	public static function supportsLowLatency():Bool
		return !haxe.Int64.isZero(BGFX.getCaps().supported & BGFX.CAPS_LOW_LATENCY);

	public static function applyLowLatency():Void
	{
		if (supportsLowLatency())
			BGFX.setLowLatency(Std.int(Math.max(0, LOW_LATENCY_MODES.indexOf(ClientPrefs.data.lowLatency))));
	}
	#end
}
#end
