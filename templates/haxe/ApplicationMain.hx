package;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
#end

#if (lime_cffi && !macro)
import haxe.Resource;
import lime._internal.backend.native.NativeCFFI;
#end

#if ((linux || mac) && !macro)
#if (linux && cpp)
import hxgamemode.GamemodeClient;
#end
@:image('icons/desktop/iconOG.png')
class ApplicationIcon extends lime.graphics.Image {}
#end

#if (windows && cpp)
import backend.Native;
#end

@:dox(hide)
@:access(lime.app.Application)
@:access(lime.system.System)
@:access(openfl.display.Stage)
@:access(openfl.events.UncaughtErrorEvents)
#if (lime_cffi && !macro)
@:access(lime._internal.backend.native.NativeCFFI)
#end
#if (static_link || ios)
@:cppFileCode("\nextern \"C\" int lime_register_prims ();\n::foreach ndlls::::if (registerStatics)::extern \"C\" int ::nameSafe::_register_prims ();::end::::end::")
#end
class ApplicationMain
{
	#if !macro
	public static function main():Void
	{
		#if (windows && cpp)
		// Disable the Windows "ghosting" effect that dims unresponsive windows.
		Native.disableWindowsGhosting();

		// Disable Windows error reporting (avoids sending bug reports to Microsoft).
		Native.disableErrorReporting();

		// Set the console output to UTF-8 on Windows to support Unicode characters.
		Native.setConsoleOutputToUTF8();
		#end

		#if (static_link || ios)
		untyped __cpp__("lime_register_prims ()");
		::foreach ndlls::::if (registerStatics)::untyped __cpp__("::nameSafe::_register_prims ()");::end::::end::
		#end

		#if (lime_cffi && !macro)
	    NativeCFFI.lime_haxe_resource_init(Resource.listNames, Resource.getBytes);
	    #end

		lime.system.System.__registerEntryPoint("::APP_FILE::", create);

		#if mobile
		loadEnvTable();
		#end

		#if (native && !webassembly)
		applyRenderSettings();
		#end

		create(null);
	}

	#if (native && !webassembly)
	/**
	 * Applies the Renderer and Render Scale options, which have to be set before the window is made.
	 */
	static function applyRenderSettings():Void
	{
		final storage:String = lime.system.System.applicationStorageDirectory;

		var renderers:String = readSetting(storage + 'renderer.txt');

		#if android
		// Vulkan on MediaTek chips is unreliable, so Auto starts with OpenGL ES there
		if (renderers == null)
		{
			final soc:String = (android.os.Build.SOC_MANUFACTURER ?? '').toLowerCase();
			final hardware:String = (android.os.Build.HARDWARE ?? '').toLowerCase();

			if (soc.length > 0 ? StringTools.startsWith(soc, 'mediatek') : StringTools.startsWith(hardware, 'mt'))
				renderers = 'opengles,vulkan,software';
		}
		#end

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

	public static function create(config):Void
	{
		#if (linux && cpp)
		GamemodeClient.request_start();
		#end

		::if (WIN_ORIENTATION != "auto")::
		lime.system.System.setHint("ORIENTATIONS", ::if (WIN_ORIENTATION == "portrait")::"Portrait PortraitUpsideDown"::else::"LandscapeLeft LandscapeRight"::end::);
		::end::

		final appMeta:Map<String, String> = [];

		appMeta.set("build", "::meta.buildNumber::");
		appMeta.set("company", "::meta.company::");
		appMeta.set("file", "::APP_FILE::");
		appMeta.set("name", "::meta.title::");
		appMeta.set("packageName", "::meta.packageName::");
		appMeta.set("version", "::meta.version::");

		var app = new openfl.display.Application(appMeta);

		#if (linux || mac)
		app.onCreateWindow.add(function(window:lime.ui.Window):Void
		{
			window.setIcon(new ApplicationIcon());
		});
		#end

		::foreach windows::
		var attributes:lime.ui.WindowAttributes = {
			allowHighDPI: ::allowHighDPI::,
			alwaysOnTop: ::alwaysOnTop::,
			transparent: ::transparent::,
			borderless: ::borderless::,
			element: null,
			frameRate: ::fps::,
			#if !web
			fullscreen: ::fullscreen::,
			#end
			height: ::height::,
			hidden: ::hidden::,
			maximized: ::maximized::,
			minimized: ::minimized::,
			parameters: ::parameters::,
			resizable: ::resizable::,
			title: "::title::",
			width: ::width::,
			x: ::x::,
			y: ::y::
		};

		attributes.context =
		{
			antialiasing: ::antialiasing::,
			background: ::background::,
			colorDepth: ::colorDepth::,
			depth: ::depthBuffer::,
			hardware: ::hardware::,
			stencil: ::stencilBuffer::,
			type: null,
			vsync: ::vsync::
		};

		if (app.window == null)
		{
			if (config != null)
			{
				for (field in Reflect.fields(config))
				{
					if (Reflect.hasField(attributes, field))
					{
						Reflect.setField(attributes, field, Reflect.field(config, field));
					}
					else if (Reflect.hasField(attributes.context, field))
					{
						Reflect.setField(attributes.context, field, Reflect.field(config, field));
					}
				}
			}
		}

		app.createWindow(attributes);
		::end::

		var preloader = getPreloader();
		app.preloader.onProgress.add(function(loaded, total)
		{
			@:privateAccess
			preloader.update(loaded, total);
		});
		app.preloader.onComplete.add(function()
		{
			@:privateAccess
			preloader.start();
		});

		preloader.onComplete.add(start.bind((cast app.window:openfl.display.Window).stage));

		#if !disable_preloader_assets
		ManifestResources.init(config);

		for (library in ManifestResources.preloadLibraries)
		{
			app.preloader.addLibrary(library);
		}

		for (name in ManifestResources.preloadLibraryNames)
		{
			app.preloader.addLibraryName(name);
		}
		#end

		app.preloader.load();

		var result = app.exec();

		#if (sys && !ios && !emscripten)
		lime.system.System.exit(result);
		#end

		#if (linux && cpp)
		GamemodeClient.request_end();
		#end
	}

	public static function start(stage:openfl.display.Stage):Void
	{
		if (stage.__uncaughtErrorEvents.__enabled)
		{
			try
			{
				ApplicationMain.getEntryPoint();

				stage.dispatchEvent(new openfl.events.Event(openfl.events.Event.RESIZE, false, false));

				if (stage.window.fullscreen)
				{
					stage.dispatchEvent(new openfl.events.FullScreenEvent(openfl.events.FullScreenEvent.FULL_SCREEN, false, false, true, true));
				}
			}
			catch (e:Dynamic)
			{
				#if !display
				stage.__handleError(e);
				#end
			}
		}
		else
		{
			ApplicationMain.getEntryPoint();

			stage.dispatchEvent(new openfl.events.Event(openfl.events.Event.RESIZE, false, false));

			if (stage.window.fullscreen)
			{
				stage.dispatchEvent(new openfl.events.FullScreenEvent(openfl.events.FullScreenEvent.FULL_SCREEN, false, false, true, true));
			}
		}
	}
	#end

	macro public static function getEntryPoint()
	{
		var hasMain = false;

		switch (Context.follow(Context.getType("::APP_MAIN::")))
		{
			case TInst(t, params):
				var type = t.get();
				for (method in type.statics.get())
				{
					if (method.name == "main")
					{
						hasMain = true;
						break;
					}
				}

				if (hasMain)
				{
					return Context.parse("@:privateAccess ::APP_MAIN::.main()", Context.currentPos());
				}
				else if (type.constructor != null)
				{
					return macro
					{
						var current = stage.getChildAt(0);

						if (current == null || !(current is openfl.display.DisplayObjectContainer))
						{
							current = new openfl.display.MovieClip();
							stage.addChild(current);
						}

						//this define is for internal use only
						//note: it may be removed abruptly in the future
						#if !no_openfl_entry_point
						new DocumentClass(cast current);
						#end
					};
				}
				else
				{
					Context.fatalError("Main class \"::APP_MAIN::\" has neither a static main nor a constructor.", Context.currentPos());
				}

			default:
				Context.fatalError("Main class \"::APP_MAIN::\" isn't a class.", Context.currentPos());
		}

		return null;
	}

	macro public static function getPreloader()
	{
		::if (PRELOADER_NAME != "")::
		var type = Context.getType("::PRELOADER_NAME::");

		switch (type)
		{
			case TInst(classType, _):
				var searchTypes = classType.get();

				while (searchTypes != null)
				{
					if (searchTypes.pack.length == 2 && searchTypes.pack[0] == "openfl" && searchTypes.pack[1] == "display" && searchTypes.name == "Preloader")
					{
						return macro
						{
							new ::PRELOADER_NAME::();
						};
					}

					if (searchTypes.superClass != null)
					{
						searchTypes = searchTypes.superClass.t.get();
					}
					else
					{
						searchTypes = null;
					}
				}

			default:
		}

		return macro
		{
			new openfl.display.Preloader(new ::PRELOADER_NAME::());
		};
		::else::
		return macro
		{
			new openfl.display.Preloader(new openfl.display.Preloader.DefaultPreloader());
		};
		::end::
	}

	#if !macro
	@:noCompletion @:dox(hide)
	public static function __init__()
	{
		var init = lime.app.Application;
	}
	#end
}
