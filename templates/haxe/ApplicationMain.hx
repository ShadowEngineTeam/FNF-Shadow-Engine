package;

import bootstrap.LimeBootstrap;
import bootstrap.OpenFLBootstrap;

#if (linux && cpp && !macro)
import hxgamemode.GamemodeClient;
#end
#if (windows && cpp && !macro)
import backend.Native;
#end

@:dox(hide)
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

		LimeBootstrap.registerPrims();
		LimeBootstrap.start(create);
	}

	public static function create(config:Dynamic):Void
	{
		#if (linux && cpp)
		GamemodeClient.request_start();
		#end

		LimeBootstrap.applyOrientation();
		final app:openfl.display.Application = OpenFLBootstrap.createApplication();

		// Before the window and the preloader, so a crash in them is reported too.
		backend.CrashHandler.init();

		// Setup shader cache folder.
		#if (lime_bgfx && sys && !emscripten)
		shaders.ShaderPrecompiler.initShaderCache();
		#end

		OpenFLBootstrap.createWindows(app, config);

		#if android
		lime.system.System.setHint("SDL_ANDROID_TRAP_BACK_BUTTON", "1");
		final stage:openfl.display.Stage = (cast app.window:openfl.display.Window).stage;
		stage.addEventListener(openfl.events.KeyboardEvent.KEY_UP, function(event:openfl.events.KeyboardEvent):Void
		{
			if (event.keyCode == flixel.input.android.FlxAndroidKey.BACK)
				event.preventDefault();
		});
		#end

		#if mobile
		mobile.backend.io.Assets.init();
		#end

		// Setup BGFX's cache folder.
		#if (lime_bgfx && sys && !emscripten)
		shaders.ShaderPrecompiler.initBGFXCache();
		#end

		OpenFLBootstrap.loadPreloader(app, config);
		LimeBootstrap.exec(app);

		#if (linux && cpp)
		GamemodeClient.request_end();
		#end
	}
	#end
}
