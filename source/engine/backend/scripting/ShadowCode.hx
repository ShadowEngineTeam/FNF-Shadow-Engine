package backend.scripting;

#if (FEATURE_SHADOWCODE && (desktop || android))
#if desktop
import sys.io.Process;
import sys.thread.Thread;
#end

/**
 * Opens the code of mods in Shadow Code, the editor for CPPIA mods.
 *
 * The code of `mods/mymod` is in `projects/mymod`, and gets built into the mod's folder.
 */
class ShadowCode
{
	#if android
	static final DOWNLOAD:String = 'https://github.com/ShadowEngineTeam/ShadowCode/releases/latest';
	#else
	/**
	 * Where the editor is, next to the game. The `SHADOW_CODE` environment variable can have another path to it.
	 */
	static final PROGRAM:String = 'shadowcode/ShadowCode' #if windows + '.exe' #end;

	/**
	 * What mods are compiled with, made when the engine is built.
	 */
	static final STUBS:String = 'shadowcode/cppia.zip';

	#if !SHADOWCODE_LIBHAXE
	/**
	 * The version the engine was built with, mods have to be built with the same one.
	 */
	static final HAXE_VERSION:String = haxe.macro.Compiler.getDefine('haxe');
	#end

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
			return start(mod);
		}
		catch (e:Dynamic)
		{
			trace('Shadow Code could not be opened: $e');
			CoolUtil.showPopUp(Std.string(e), 'Shadow Code');

			return false;
		}
	}

	static function start(mod:Null<String>):Bool
	{
		if (mod == null || mod.length == 0)
			throw 'Select the mod to edit first, with left and right.';

		final project:String = FileSystem.absolutePath('projects/$mod');
		final modFolder:String = FileSystem.absolutePath(Paths.mods(mod));

		#if android
		FileSystem.createDirectory(project);

		return startApp(project, modFolder);
		#else
		final program:String = FileSystem.absolutePath(Sys.getEnv('SHADOW_CODE') ?? PROGRAM);
		if (!FileSystem.exists(program))
			throw 'Shadow Code was not found at:\n$program';

		final stubs:String = FileSystem.absolutePath(STUBS);
		if (!FileSystem.exists(stubs))
			throw 'The file mods are compiled with was not found at:\n$stubs';

		#if !SHADOWCODE_LIBHAXE
		if (!checkHaxe())
			return false;
		#end

		FileSystem.createDirectory(project);
		final process:Process = new Process(program, [project, '--mod', modFolder, '--stubs', stubs]);
		skipOutput(process.stdout);
		skipOutput(process.stderr);

		return true;
		#end
	}

	#if android
	/**
	 * It's its own app on phones, which takes what mods are compiled with from ours.
	 */
	static function startApp(project:String, modFolder:String):Bool
	{
		final openURL:Dynamic = lime.system.JNI.createStaticMethod('org/libsdl/app/SDLActivity', 'openURL', '(Ljava/lang/String;)Z');
		final game:String = FlxG.stage.application.meta.get('packageName');
		if (openURL('shadowcode://open?project=${project.urlEncode()}&mod=${modFolder.urlEncode()}&game=$game'))
			return true;

		if (FlxG.stage.window.alert(WARNING, 'Shadow Code is needed to edit the code of mods, but it is not installed.', 'Shadow Code', ['Download', 'Cancel']) == 0)
			CoolUtil.browserLoad(DOWNLOAD);

		return false;
	}
	#else
	#if !SHADOWCODE_LIBHAXE
	/**
	 * Offers to download Haxe if it's missing or has another version.
	 */
	static function checkHaxe():Bool
	{
		final installed:Null<String> = getInstalledHaxe();
		if (installed == HAXE_VERSION)
			return true;

		final message:String = installed == null
			? 'Haxe is needed to build mods, but it is not installed.\n\nInstall Haxe $HAXE_VERSION, then restart the game.'
			: 'Haxe $installed is installed, but mods have to be built with the version the engine was built with.\n\nInstall Haxe $HAXE_VERSION, then try again.';
		if (FlxG.stage.window.alert(WARNING, message, 'Shadow Code', ['Download', 'Cancel']) == 0)
			CoolUtil.browserLoad('https://haxe.org/download/version/$HAXE_VERSION/');

		return false;
	}

	static function getInstalledHaxe():Null<String>
	{
		try
		{
			final process:Process = new Process('haxe', ['-version']);
			// Haxe 3 prints it as an error
			final output:String = process.stdout.readAll().toString() + process.stderr.readAll().toString();
			final code:Null<Int> = process.exitCode();
			process.close();

			// Builds that aren't a release have their commit after it
			final version:EReg = ~/^[^\s+]+/;

			return code == 0 && version.match(output) ? version.matched(0) : null;
		}
		catch (e:Dynamic)
		{
			return null;
		}
	}

	#end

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
