package bootstrap;

#if (lime_cffi && !macro)
import haxe.Resource;
import lime._internal.backend.native.NativeCFFI;
#end

@:dox(hide)
@:access(lime.app.Application)
@:access(lime.system.System)
#if (lime_cffi && !macro)
@:access(lime._internal.backend.native.NativeCFFI)
#end
#if (static_link || ios)
@:cppFileCode("\nextern \"C\" int lime_register_prims ();\n::foreach ndlls::::if (registerStatics)::extern \"C\" int ::nameSafe::_register_prims ();::end::::end::")
#end
class LimeBootstrap
{
	#if !macro
	public static function registerPrims():Void
	{
		#if (static_link || ios)
		untyped __cpp__("lime_register_prims ()");
		::foreach ndlls::::if (registerStatics)::untyped __cpp__("::nameSafe::_register_prims ()");::end::::end::
		#end

		#if (lime_cffi && !macro)
		NativeCFFI.lime_haxe_resource_init(Resource.listNames, Resource.getBytes);
		#end
	}

	public static function start(create:Dynamic->Void):Void
	{
		#if (desktop && sys)
		// A shortcut or shell can launch the game from a directory outside the installation.
		final applicationDirectory:Null<String> = lime.system.System.applicationDirectory;
		if (applicationDirectory != null && applicationDirectory.length > 0)
			Sys.setCwd(applicationDirectory);
		#end

		#if lime_bgfx_verbose_logging
		lime.system.System.setHint("LIME_BGFX_VERBOSE_LOGGING", "1");
		#end

		lime.system.System.__registerEntryPoint("::APP_FILE::", create);

		#if (lime_cffi && !macro)
		// Lime takes the names from the application, but the settings are read before it exists. 1 is its APPLICATION_STORAGE
		lime.system.System.__applicationStorageDirectory = NativeCFFI.lime_system_get_directory(1, "::meta.company::", "::APP_FILE::");
		#end

		#if mobile
		loadEnvTable();
		#end

		#if (native && !webassembly)
		applyRenderSettings();
		#end

		create(null);
	}

	public static function applyOrientation():Void
	{
		::if (WIN_ORIENTATION != "auto")::
		lime.system.System.setHint("ORIENTATIONS", ::if (WIN_ORIENTATION == "portrait")::"Portrait PortraitUpsideDown"::else::"LandscapeLeft LandscapeRight"::end::);
		::end::
	}

	public static function exec(app:lime.app.Application):Void
	{
		final result:Int = app.exec();

		#if (sys && !ios && !emscripten)
		lime.system.System.exit(result);
		#end
	}

	#if (native && !webassembly)
	/**
	 * Applies the Renderer and Render Scale options, which have to be set before the window is made.
	 */
	static function applyRenderSettings():Void
	{
		final storage:String = lime.system.System.applicationStorageDirectory;

		final renderers:String = readSetting(storage + 'renderer.txt');

		if (renderers != null)
			lime.system.System.setHint('LIME_BGFX_RENDERER', renderers);

		#if mobile
		final scale:String = readSetting(storage + 'scaleSize.txt');

		if (scale != null)
			lime.system.System.setHint(#if android 'ANDROID_RENDER_SCALE' #else 'IOS_RENDER_SCALE' #end, scale);
		#end
	}

	static function readSetting(path:String):Null<String>
	{
		try
		{
			if (sys.FileSystem.exists(path))
			{
				final value:String = StringTools.trim(sys.io.File.getContent(path));

				if (value.length > 0)
					return value;
			}
		}
		catch (e:Dynamic) {}

		return null;
	}
	#end

	#if mobile
	/**
	 * Reads the ENV table, `env.txt`, before anything else starts: one `NAME=value` per line,
	 * with `#` starting a comment. For example:
	 *
	 * ```
	 * # renderers to try, in order
	 * SDL_LIME_BGFX_RENDERER=vulkan,opengles
	 * ```
	 *
	 * Mobile only, where there is no shell to set a variable from: the file sits in the storage
	 * directory on Android and in Documents on iOS. Desktop uses real environment variables.
	 */
	static function loadEnvTable():Void
	{
		#if android
		final path:String = lime.system.System.applicationStorageDirectory + 'env.txt';
		#else
		final path:String = lime.system.System.documentsDirectory + 'env.txt';
		#end

		try
		{
			if (!sys.FileSystem.exists(path))
				return;

			for (rawLine in sys.io.File.getContent(path).split('\n'))
			{
				final line:String = StringTools.trim(rawLine);
				final separator:Int = line.indexOf('=');

				if (line.length == 0 || line.charAt(0) == '#' || separator <= 0)
					continue;

				final name:String = StringTools.trim(line.substr(0, separator));
				final value:String = StringTools.trim(line.substr(separator + 1));

				if (Sys.getEnv(name) != null)
					continue;

				// Lime and SDL read their settings as hints; anything else gets the variable itself.
				Sys.putEnv(name, value);
				lime.system.System.setHint(name, value);
			}
		}
		catch (e:haxe.Exception)
		{
			Sys.println('Could not read the ENV table at ' + path + ': ' + e.message);
		}
	}
	#end
	#end

	#if !macro
	@:noCompletion @:dox(hide)
	public static function __init__()
	{
		var init = lime.app.Application;
	}
	#end
}
