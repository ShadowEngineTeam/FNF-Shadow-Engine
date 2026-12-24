package backend.scripting;

#if (FEATURE_CPPIA && desktop)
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
	static final STUBS:String = 'cppia.zip';

	static final running:Map<String, Process> = new Map<String, Process>();

	/**
	 * Opens the project of a mod, Shadow Code fills it with an example if it's new.
	 */
	public static function open(mod:Null<String>):Void
	{
		try
		{
			start(mod);
		}
		catch (e:Dynamic)
		{
			trace('Shadow Code could not be opened: $e');
			CoolUtil.showPopUp(Std.string(e), 'Shadow Code');
		}
	}

	static function start(mod:Null<String>):Void
	{
		if (mod == null || mod.length == 0)
			throw 'Select the mod to edit first, with left and right.';

		// Two of them would overwrite each other's files
		final process:Null<Process> = running.get(mod);
		if (process != null && process.exitCode(false) == null)
			throw '$mod is already open in Shadow Code.';

		final program:String = FileSystem.absolutePath(Sys.getEnv('SHADOW_CODE') ?? PROGRAM);
		if (!FileSystem.exists(program))
			throw 'Shadow Code was not found at:\n$program';

		final stubs:String = FileSystem.absolutePath(STUBS);
		if (!FileSystem.exists(stubs))
			throw 'The file mods are compiled with was not found at:\n$stubs';

		final project:String = FileSystem.absolutePath('projects/$mod');
		FileSystem.createDirectory(project);

		final newProcess:Process = new Process(program, [project, '--mod', FileSystem.absolutePath(Paths.mods(mod)), '--stubs', stubs]);
		running.set(mod, newProcess);
		skipOutput(newProcess.stdout);
		skipOutput(newProcess.stderr);
	}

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
