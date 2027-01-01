package backend.scripting;

#if FEATURE_SHADOWCODE
#if desktop
import sys.io.Process;
import sys.thread.Thread;
#end

/**
 * Opens the code of mods in Shadow Code, the editor for CPPIA mods. It's made in its own repository.
 *
 * The code of `mods/mymod` is in `projects/mymod`, and gets built into the mod's folder.
 */
#if emscripten
@:cppInclude('emscripten.h')
#end
#if ios
@:cppFileCode('extern "C" bool SDL_OpenURL(const char *url);')
#end
class ShadowCode
{
	static final DOWNLOAD:String = 'https://github.com/ShadowEngineTeam/ShadowCode/releases/latest';

	#if desktop
	/**
	 * Where the editor is, next to the game. The `SHADOW_CODE` environment variable can have another path to it.
	 */
	static final PROGRAM:String = 'shadowcode/ShadowCode' #if windows + '.exe' #end;

	/**
	 * What mods are compiled with, made when the engine is built.
	 */
	static final STUBS:String = 'shadowcode/classes.zip';
	#end

	/**
	 * Opens the project of a mod, Shadow Code fills it with an example if it's new.
	 * Only one can be open. Shadow Code makes sure of that itself, it could still be open from before the game was restarted.
	 *
	 * @return Whether it was started.
	 */
	public static function open(mod:Null<String>):Bool
	{
		try
		{
			if (mod == null || mod.length == 0)
				throw 'Select the mod to edit first, with left and right.';

			if (start(FileSystem.absolutePath('projects/$mod'), FileSystem.absolutePath(Paths.mods(mod))))
				return true;
		}
		catch (e:Dynamic)
		{
			trace('Shadow Code could not be opened: $e');
			CoolUtil.showPopUp(Std.string(e), 'Shadow Code');

			return false;
		}

		final message:String = 'Shadow Code is needed to edit the code of mods, but it is not installed.'
			#if desktop + '\n\nAfter downloading it, unpack it in:\n${haxe.io.Path.directory(FileSystem.absolutePath(PROGRAM))}' #end;
		if (FlxG.stage.window.alert(WARNING, message, 'Shadow Code', ['Download', 'Cancel']) == 0)
			CoolUtil.browserLoad(DOWNLOAD);

		return false;
	}

	/**
	 * @return False when it isn't installed.
	 */
	static function start(project:String, modFolder:String):Bool
	{
		#if desktop
		final program:String = FileSystem.absolutePath(Sys.getEnv('SHADOW_CODE') ?? PROGRAM);
		if (!FileSystem.exists(program))
			return false;

		final stubs:String = FileSystem.absolutePath(STUBS);
		if (!FileSystem.exists(stubs))
			throw 'The file mods are compiled with was not found at:\n$stubs';

		FileSystem.createDirectory(project);
		final process:Process = new Process(program, [project, '--mod', modFolder, '--stubs', stubs]);
		skipOutput(process.stdout);
		skipOutput(process.stderr);

		return true;
		#elseif mobile
		FileSystem.createDirectory(project);
		#if ios
		// Apps can't read each other's there, only the folder that the player shares
		FileSystem.createDirectory('shadowcode');
		sys.io.File.copy(haxe.io.Path.join([lime.system.System.applicationDirectory, 'assets/classes.zip']), 'shadowcode/classes.zip');
		#end

		// It's its own app there, which takes what mods are compiled with from ours
		return openURL('shadowcode://open?project=${project.urlEncode()}&mod=${modFolder.urlEncode()}&game=${FlxG.stage.application.meta.get('packageName')}');
		#else
		// It's a page of the same website with the same files, and makes the project itself
		untyped __cpp__('MAIN_THREAD_EM_ASM({
			const page = "shadowcode/?mod=" + encodeURIComponent(UTF8ToString($0));
			fetch("shadowcode/ShadowCode.js", {method: "HEAD"}).then((found) => {
				if (!found.ok)
					alert("This website has no Shadow Code to edit the code of mods with.");
				else if (!window.open(page, "_blank"))
					alert("The browser blocked Shadow Code, allow pop-ups for this website.");
			});
		}, {0}.utf8_str())', haxe.io.Path.withoutDirectory(modFolder));

		return true;
		#end
	}

	#if mobile
	/**
	 * Lime's own doesn't tell whether there was an app for it.
	 */
	static function openURL(url:String):Bool
	{
		#if android
		final open:Dynamic = lime.system.JNI.createStaticMethod('org/libsdl/app/SDLActivity', 'openURL', '(Ljava/lang/String;)Z');

		return open(url);
		#else
		return untyped __cpp__('SDL_OpenURL({0}.utf8_str())', url);
		#end
	}
	#end

	#if desktop
	/**
	 * The editor would freeze once its output fills up, if nothing reads it.
	 */
	static function skipOutput(output:haxe.io.Input):Void
	{
		Thread.create(() ->
		{
			final buffer:haxe.io.Bytes = haxe.io.Bytes.alloc(4096);
			try
			{
				while (true)
					output.readBytes(buffer, 0, buffer.length);
			}
			catch (e:haxe.io.Eof)
			{
				// It was closed
			}
		});
	}
	#end
}
#end
