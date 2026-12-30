package backend.scripting;

import haxe.io.Path;
import backend.Mods;
import backend.Paths;
import backend.io.FileSystem;
import flixel.FlxG;

/**
 * The scripts that run all the time, in every state: `data/global.hx` (or `.lua`) and everything in `data/global/`.
 */
class GlobalScript
{
	public static var hscriptArray:Array<psychlua.HScript> = new Array<psychlua.HScript>();
	public static var luaArray:Array<psychlua.FunkinLua> = new Array<psychlua.FunkinLua>();

	public static var hasScripts(get, never):Bool;

	inline static function get_hasScripts():Bool
		return hscriptArray.length > 0 || luaArray.length > 0;

	private static var initialized:Bool = false;
	private static final hscriptExtensions:Array<String> = ['hx', 'hscript', 'hxs', 'hxc'];
	private static final luaExtensions:Array<String> = ['lua', 'luau'];

	public static function init()
	{
		// The game was reset, which may be to change the mods
		if (initialized)
		{
			reload();
			return;
		}

		initialized = true;
		loadAll();
		ScriptSignalCalls.init();
	}

	static function loadAll()
	{
		for (ext in hscriptExtensions.concat(luaExtensions))
			for (path in Mods.directoriesWithFile(Paths.getPreloadPath(), 'data/global.$ext'))
				loadScript(path);

		for (folder in Mods.directoriesWithFile(Paths.getPreloadPath(), 'data/global/'))
			if (FileSystem.exists(folder))
				for (file in FileSystem.readDirectory(folder))
					loadScript(folder + file);
	}

	static function loadScript(path:String):Void
	{
		final ext:String = Path.extension(path);

		#if FEATURE_HSCRIPT
		if (hscriptExtensions.contains(ext))
		{
			if (hscript.SScript.global.exists(path))
				return;

			final script:psychlua.HScript = new psychlua.HScript(null, path);
			if (script.parsingException != null)
			{
				reportError('GlobalScript ERROR: ${script.parsingException.message}');
				script.destroy();
				return;
			}
			hscriptArray.push(script);
		}
		#end

		#if FEATURE_LUA
		if (luaExtensions.contains(ext))
		{
			final luaScript:psychlua.FunkinLua = new psychlua.FunkinLua(path);
			if (luaScript.lua == null)
				return;

			final curState:IMusicState = psychlua.FunkinLua.getCurrentMusicState();
			if (curState != null)
				curState.luaArray.remove(luaScript);
			luaArray.push(luaScript);
		}
		#end
	}

	public static function reload()
	{
		#if FEATURE_HSCRIPT
		for (script in hscriptArray)
			if (script != null)
			{
				if (script.exists('onDestroy'))
					script.call('onDestroy');
				script.destroy();
			}
		hscriptArray.resize(0);
		hscript.SScript.global.clear();
		#end

		#if FEATURE_LUA
		for (script in luaArray)
			if (script != null)
			{
				script.call('onDestroy', []);
				script.stop();
			}
		luaArray.resize(0);
		#end

		loadAll();
	}

	public static function set(name:String, value:Dynamic):Void
	{
		#if FEATURE_HSCRIPT
		for (script in hscriptArray)
			script?.set(name, value);
		#end

		#if FEATURE_LUA
		for (script in luaArray)
			script?.set(name, value);
		#end
	}

	public static function call(func:String, ?args:Array<Dynamic>)
	{
		if (args == null)
			args = [];

		#if FEATURE_HSCRIPT
		for (script in hscriptArray)
		{
			if (script == null)
				continue;
			if (script.exists(func))
			{
				final result:hscript.SScript.FunctionCall = script.call(func, args);
				if (!result.succeeded && result.exceptions.length > 0)
					reportError('ERROR (${script.origin}: $func) - ${result.exceptions[0]}');
			}
		}
		#end

		#if FEATURE_LUA
		for (script in luaArray)
		{
			if (script == null || script.closed)
				continue;
			try
			{
				script.call(func, args);
			}
			catch (e:Dynamic)
			{
			}
		}
		#end
	}

	static function reportError(msg:String)
	{
		trace(msg);
		if (FlxG.state != null && Std.isOfType(FlxG.state, MusicBeatState))
			cast(FlxG.state, MusicBeatState).addTextToDebug(msg, 0xFFFF0000);
	}

	public static function destroy()
	{
		#if FEATURE_HSCRIPT
		for (script in hscriptArray)
			if (script != null)
			{
				if (script.exists('onDestroy'))
					script.call('onDestroy');
				script.destroy();
			}
		hscriptArray = [];
		#end

		#if FEATURE_LUA
		for (script in luaArray)
			if (script != null)
			{
				script.call('onDestroy', []);
				script.stop();
			}
		luaArray = [];
		#end

		initialized = false;
	}
}
