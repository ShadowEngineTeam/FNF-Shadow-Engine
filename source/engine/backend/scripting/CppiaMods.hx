package backend.scripting;

#if FEATURE_CPPIA
import haxe.CallStack;

/**
 * Loads the compiled code of the mods, `mymod.cppia` in the folder of a mod named `mymod`.
 * A file made for one platform, like `mymod.windows.cppia` or `mymod.mobile.cppia`, is used over it.
 *
 * It runs for the first enabled mod and for the ones that run globally.
 * The `Main` class of a mod, which extends `CppiaMain`, is created when it loads. It stays until the mod is unloaded and decides which scripts run on each state.
 */
@:cppFileCode('#include <typeinfo>\n#include <cstring>')
class CppiaMods
{
	/**
	 * The names a file can have for the platform the game is running on, the first ones are preferred.
	 */
	static final PLATFORMS:Array<String> = [
		#if windows 'windows', #elseif mac 'macos', #elseif linux 'linux', #elseif android 'android', #elseif ios 'ios', #end
		#if mobile 'mobile' #else 'desktop' #end
	];

	/**
	 * How many errors the mods that were already stopped can still cause before the game gives up.
	 */
	static final MAX_LEFTOVER_ERRORS:Int = 20;

	static var mods:Array<CppiaMod> = [];
	static var activeMods:Array<String> = [];

	/**
	 * The mods that run their code when they have any, and what their files were like when they were last loaded.
	 */
	public static var watchedMods(default, null):Array<String> = [];
	static var loadedFiles:String = '';

	/**
	 * The mods that were stopped because of an error, they stay that way until the mods are reloaded.
	 */
	static var brokenMods:Array<CppiaMod> = [];

	static var leftoverErrors:Int = 0;

	/**
	 * Finds a class of the mods by its full name.
	 */
	public static function getClass(name:String):Null<Class<Dynamic>>
	{
		for (mod in mods)
		{
			if (mod.classes.exists(name))
				return mod.classes.get(name);
		}

		return null;
	}

	/**
	 * The names of the mods that have a class. Several can have the same one, like `Main`.
	 */
	public static function getModsWithClass(name:String):Array<String>
	{
		return [for (mod in mods) if (mod.classes.exists(name)) mod.name];
	}

	/**
	 * Finds the classes of the mods that extend a class, directly or through others.
	 */
	public static function getClassesExtending(parent:Class<Dynamic>):Array<Class<Dynamic>>
	{
		return [for (mod in mods) for (cl in mod.getClassesExtending(parent)) cl];
	}

	/**
	 * Finds what a mod uses in place of a state or substate, the first mod that replaces it wins.
	 */
	public static function getRedirect(state:Class<FlxState>):Null<Class<FlxState>>
	{
		for (mod in mods)
		{
			final redirect:Null<Class<FlxState>> = mod.main?.redirects.get(cast state);
			if (redirect != null)
				return redirect;
		}

		return null;
	}

	/**
	 * Asks the mods for the scripts that run on a state.
	 */
	public static function createScripts(state:IMusicState):Array<CppiaScript>
	{
		final scripts:Array<CppiaScript> = [];
		for (mod in mods)
		{
			try
			{
				for (script in mod.main?.createScripts(state) ?? [])
				{
					script.start(mod, state);
					scripts.push(script);
				}
			}
			catch (e:Dynamic)
			{
				trace('${mod.name}: The scripts could not be created: $e${CallStack.toString(CallStack.exceptionStack())}');
			}
		}

		return scripts;
	}

	/**
	 * Loads the mods that should be running and unloads the others, showing what went wrong with the ones that can't load.
	 * @param reload Load them again even when they are the same mods, for when their files changed
	 */
	public static function load(reload:Bool = false):Void
	{
		// Compiles the code of mods to machine code, it only does something on devices that allow that
		cpp.cppia.Host.enableJit(true);

		final errors:Array<String> = update(reload);
		if (errors.length > 0)
			CoolUtil.showPopUp(errors.join('\n\n'), 'Error on CPPIA mod!');
	}

	static function update(reload:Bool):Array<String>
	{
		final names:Array<String> = getActiveMods();
		if (!reload && names.join('|') == activeMods.join('|'))
			return [];

		activeMods = names;
		loadedFiles = describeFiles();
		brokenMods = [];
		leftoverErrors = 0;

		return replaceMods(names);
	}

	static function getActiveMods():Array<String>
	{
		final enabled:Array<String> = Mods.parseList().enabled;

		watchedMods = enabled.filter(mod -> mod == enabled[0] || Mods.getPack(mod)?.runsGlobally == true);

		return watchedMods.filter(mod -> getPath(mod) != null);
	}

	/**
	 * Whether the code of a mod was built again, added or removed since the mods were loaded.
	 */
	public static function haveFilesChanged():Bool
	{
		return describeFiles() != loadedFiles;
	}

	static function describeFiles():String
	{
		return [
			for (mod in watchedMods)
			{
				final path:Null<String> = getPath(mod);
				final stat:Null<sys.FileStat> = path == null ? null : FileSystem.stat(path);
				stat == null ? mod : '$path ${stat.size} ${stat.mtime.getTime()}';
			}
		].join('|');
	}

	static function getPath(mod:String):Null<String>
	{
		final files:Array<String> = [for (platform in PLATFORMS) '$mod.$platform.cppia'].concat(['$mod.cppia']);
		final file:Null<String> = Lambda.find(files, file -> FileSystem.exists(Paths.mods('$mod/$file')));

		return file == null ? null : Paths.mods('$mod/$file');
	}

	/**
	 * Swaps the running mods for the given ones. A mod that can't be loaded keeps running the version it had before.
	 * @return What went wrong
	 */
	static function replaceMods(names:Array<String>):Array<String>
	{
		final errors:Map<String, String> = new Map<String, String>();

		// All of them are read before any is stopped, so the game only waits for this once
		final newMods:Map<String, CppiaMod> = new Map<String, CppiaMod>();
		for (name in names)
		{
			try
				newMods.set(name, new CppiaMod(name, getPath(name)))
			catch (e:Dynamic)
				errors.set(name, Std.string(e));
		}

		final oldMods:Array<CppiaMod> = mods;
		for (mod in oldMods)
			mod.stop();
		removeListeners();

		mods = [];
		for (name in names)
		{
			final newMod:Null<CppiaMod> = newMods.get(name);
			if (newMod != null && tryStart(newMod, errors))
				continue;

			final oldMod:Null<CppiaMod> = Lambda.find(oldMods, mod -> mod.name == name);
			if (oldMod != null && tryStart(oldMod, null))
				errors.set(name, '${errors.get(name)}\nThe version that was running before is still used.');
		}

		for (mod in oldMods)
		{
			if (!mods.contains(mod))
				mod.release();
		}

		return [
			for (name in names)
			{
				if (errors.exists(name))
				{
					trace('$name: ${errors.get(name)}');
					'$name could not be loaded.\n${errors.get(name)}';
				}
			}
		];
	}

	static function tryStart(mod:CppiaMod, errors:Null<Map<String, String>>):Bool
	{
		// Added first, so its classes can be found while it starts
		mods.push(mod);
		try
		{
			mod.start();

			return true;
		}
		catch (e:Dynamic)
		{
			mods.remove(mod);
			mod.stop();
			mod.release();
			if (errors == null)
				trace('${mod.name} could not be started again: $e');
			else
				errors.set(mod.name, Std.string(e));

			return false;
		}
	}

	/**
	 * Stops the mod that caused an error the game didn't expect and goes back to the main menu, instead of crashing.
	 * @return Whether a mod caused it
	 */
	public static function handleError(error:String, stack:Array<StackItem>):Bool
	{
		final functions:Array<{className:String, name:String}> = [];
		for (item in stack)
		{
			switch (item)
			{
				case Method(className, name) | FilePos(Method(className, name), _, _, _) if (className != null):
					functions.push({className: className, name: name});
				case _:
			}
		}

		// Something the mod left running, like a listener or a timer
		if (findMods(brokenMods, functions).length > 0)
		{
			trace('Error in a mod that was stopped: $error');
			removeListeners();

			return ++leftoverErrors <= MAX_LEFTOVER_ERRORS;
		}

		final culprits:Array<CppiaMod> = findMods(mods, functions);
		if (culprits.length == 0)
			return false;

		final names:String = [for (mod in culprits) mod.name].join(', ');
		final message:String = '$names had an error and was stopped until the mods are reloaded.\n$error${CallStack.toString(stack)}';
		trace(message);

		stopMods(culprits);
		CoolUtil.showPopUp(message, 'Error on CPPIA mod!');
		leaveState();

		return true;
	}

	/**
	 * Mods can have classes with the same name, like `Main`, so all the functions of the stack are looked at.
	 */
	static function findMods(from:Array<CppiaMod>, functions:Array<{className:String, name:String}>):Array<CppiaMod>
	{
		var best:Int = 0;
		var result:Array<CppiaMod> = [];
		for (mod in from)
		{
			var count:Int = 0;
			for (func in functions)
			{
				// Functions without a name are only known by their class
				if (mod.classes.exists(func.className))
					count += mod.hasFunction(func.className, func.name) ? 2 : 1;
			}

			if (count > best)
			{
				best = count;
				result = [];
			}

			if (count > 0 && count == best)
				result.push(mod);
		}

		return result;
	}

	/**
	 * Listeners don't tell which mod they are from, so the other mods are started again to get theirs back.
	 */
	static function stopMods(broken:Array<CppiaMod>):Void
	{
		final others:Array<CppiaMod> = mods.filter(mod -> !broken.contains(mod));
		for (mod in mods)
			mod.stop();
		removeListeners();

		brokenMods = brokenMods.concat(broken);
		for (mod in broken)
			mod.release();

		mods = [];
		for (mod in others)
			tryStart(mod, null);
	}

	/**
	 * Goes to the main menu without trusting the current state, it could be the mod's or be half made.
	 */
	@:access(flixel.FlxGame)
	static function leaveState():Void
	{
		try
			FlxG.state.destroy()
		catch (e:Dynamic)
			trace('The state could not be destroyed: $e');

		FlxG.game._state = new FlxState();
		FlxG.game._nextState = null;
		FlxG.switchState(()-> new states.MainMenuState());
	}

	/**
	 * Removes the functions of mods from Flixel's signals, for the ones that don't do it themselves.
	 */
	static function removeListeners():Void
	{
		for (field in Type.getInstanceFields(Type.getClass(FlxG.signals)))
		{
			final signal:Dynamic = Reflect.field(FlxG.signals, field);
			if (!Std.isOfType(signal, flixel.util.FlxSignal.IFlxSignal))
				continue;

			final handlers:Null<Array<Dynamic>> = Reflect.field(signal, 'handlers');
			if (handlers == null)
				continue;

			for (handler in handlers.copy())
			{
				if (handler != null && isModFunction(handler.listener))
					handlers.remove(handler);
			}

			// An error in a listener leaves this on, and then nothing can be removed from the signal
			Reflect.setField(signal, 'processingListeners', false);
		}
	}

	/**
	 * Whether a function is from a mod and not from the engine.
	 */
	public static function isModFunction(func:Dynamic):Bool
	{
		return untyped __cpp__('({0}.mPtr && strstr(typeid(*{0}.mPtr).name(), "CppiaClosure"))', func);
	}
}
#end
