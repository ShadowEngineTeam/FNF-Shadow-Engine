package backend.scripting;

#if (FEATURE_SHADOWCODE && desktop)
import sys.io.Process;
import sys.thread.Thread;

/**
 * Opens the code of mods in Shadow Code, the editor for CPPIA mods.
 *
 * The code of `mods/mymod` is in `projects/mymod`, and gets built into the mod's folder.
 */
class ShadowCode
{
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

		final project:String = FileSystem.absolutePath('projects/$mod');
		FileSystem.createDirectory(project);

		final process:Process = new Process(program, [project, '--mod', FileSystem.absolutePath(Paths.mods(mod)), '--stubs', stubs]);
		skipOutput(process.stdout);
		skipOutput(process.stderr);

		return true;
	}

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
}
#end
