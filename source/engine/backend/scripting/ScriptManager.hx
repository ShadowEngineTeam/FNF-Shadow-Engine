package backend.scripting;

import haxe.io.Path;
import hscript.SScript;
import psychlua.FunkinLua;
import psychlua.LuaUtils;
import psychlua.HScript;
import backend.IMusicState;

typedef CallOptions =
{
	?ignoreStops:Bool,
	?exclusions:Array<String>,
	?excludeValues:Array<Dynamic>
}

class ScriptManager
{
	#if FEATURE_CPPIA
	public var cppiaArray:Null<Array<CppiaScript>> = null;
	#end

	public var luaArray:Array<FunkinLua> = [];
	public var hscriptArray:Array<HScript> = [];
	public var instancesExclude:Array<String> = [];
	public var publicVariables:Map<String, Dynamic> = new Map();

	public final hscriptExtensions:Array<String> = ['hx', 'hscript', 'hxs', 'hxc'];
	public final luaExtensions:Array<String> = ['lua', 'luau'];

	var state:IMusicState;

	/** True when at least one script is loaded. */
	public var hasScripts(get, never):Bool;

	inline function get_hasScripts():Bool
		return luaArray.length > 0 || hasHaxeScripts;

	/** True when at least one HScript or CPPIA script is loaded, they get the same events. */
	public var hasHaxeScripts(get, never):Bool;

	inline function get_hasHaxeScripts():Bool
		return hscriptArray.length > 0 #if FEATURE_CPPIA || (cppiaArray != null && cppiaArray.length > 0) #end;

	/** Shared, never-mutated default for `opts.excludeValues`. */
	static final DEFAULT_EXCLUDE_VALUES:Array<Dynamic> = [ScriptResult.Continue];

	public function new(state:IMusicState)
	{
		this.state = state;
	}

	public function call(funcToCall:String, args:Array<Dynamic> = null, ?opts:CallOptions):Dynamic
	{
		if (opts == null)
			opts = {};
		if (args == null)
			args = [];
		if (opts.excludeValues == null)
			opts.excludeValues = DEFAULT_EXCLUDE_VALUES;

		var luaResult = callOnLuas(funcToCall, args, opts);
		var hsResult = callOnHScript(funcToCall, args, opts);
		if (hsResult != null && !opts.excludeValues.contains(hsResult))
			return hsResult;
		return luaResult;
	}

	public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ?opts:CallOptions):Dynamic
	{
		var returnVal:Dynamic = ScriptResult.Continue;
		#if FEATURE_LUA
		if (opts == null)
			opts = {};
		if (args == null)
			args = [];
		if (opts.excludeValues == null)
			opts.excludeValues = DEFAULT_EXCLUDE_VALUES;

		final exclusions:Null<Array<String>> = opts.exclusions;

		// Avoid allocating a removal list on every script callback.
		var toRemove:Null<Array<FunkinLua>> = null;
		for (script in luaArray)
		{
			if (script.closed)
			{
				if (toRemove == null)
					toRemove = [];
				toRemove.push(script);
				continue;
			}

			if (exclusions != null && exclusions.contains(script.scriptName))
				continue;

			var myValue:Dynamic = script.call(funcToCall, args);
			if ((myValue == ScriptResult.StopLua || myValue == ScriptResult.StopAll)
				&& !opts.excludeValues.contains(myValue)
				&& !opts.ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if (myValue != null && !opts.excludeValues.contains(myValue))
				returnVal = myValue;

			if (script.closed)
			{
				if (toRemove == null)
					toRemove = [];
				toRemove.push(script);
			}
		}

		if (toRemove != null)
			for (script in toRemove)
				luaArray.remove(script);
		#end
		return returnVal;
	}

	public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?opts:CallOptions):Dynamic
	{
		var returnVal:Dynamic = ScriptResult.Continue;

		#if FEATURE_HSCRIPT
		if (opts == null)
			opts = {};
		if (args == null)
			args = [];
		// The caller may reuse its exclusions array.
		if (opts.excludeValues == null)
			opts.excludeValues = DEFAULT_EXCLUDE_VALUES;

		final exclusions:Null<Array<String>> = opts.exclusions;

		for (script in hscriptArray)
			if (script != null && script.destroyed)
			{
				hscriptArray = hscriptArray.filter(script -> script == null || !script.destroyed);
				break;
			}

		for (script in hscriptArray)
		{
			if (script == null || !script.exists(funcToCall) || (exclusions != null && exclusions.contains(script.origin)))
				continue;

			try
			{
				var callValue = script.call(funcToCall, args);
				if (!callValue.succeeded)
				{
					var e = callValue.exceptions[0];
					if (e != null)
						state.addTextToDebug('ERROR (${callValue.calledFunction}) - ' + e.details(), FlxColor.RED);
				}
				else
				{
					var myValue = callValue.returnValue;
					if ((myValue == ScriptResult.StopHScript || myValue == ScriptResult.StopAll)
						&& !opts.excludeValues.contains(myValue)
						&& !opts.ignoreStops)
					{
						returnVal = myValue;
						break;
					}
					if (myValue != null && !opts.excludeValues.contains(myValue))
						returnVal = myValue;
				}
			}
		}
		#end

		#if FEATURE_CPPIA
		if (returnVal != ScriptResult.StopAll || opts?.ignoreStops)
		{
			final cppiaResult:Dynamic = callOnCppia(funcToCall, args, opts);
			if (cppiaResult != ScriptResult.Continue)
				returnVal = cppiaResult;
		}
		#end

		return returnVal;
	}

	#if FEATURE_CPPIA
	/**
	 * Makes the scripts of CPPIA mods for this state, only the first time.
	 */
	public function startCppiaScripts():Void
	{
		if (cppiaArray != null)
			return;

		cppiaArray = CppiaMods.createScripts(state);
		for (script in cppiaArray)
			script.call('onCreate', []);
	}

	function callOnCppia(funcToCall:String, args:Array<Dynamic>, ?opts:CallOptions):Dynamic
	{
		var returnVal:Dynamic = ScriptResult.Continue;
		if (cppiaArray == null)
			return returnVal;

		final excludeValues:Array<Dynamic> = opts?.excludeValues ?? DEFAULT_EXCLUDE_VALUES;
		for (script in cppiaArray)
		{
			final value:Dynamic = script.call(funcToCall, args ?? []);
			if (value == null || value == ScriptResult.Continue || excludeValues.contains(value))
				continue;

			returnVal = value;
			if (value == ScriptResult.StopAll && !opts?.ignoreStops)
				break;
		}

		return returnVal;
	}
	#end

	// A null default avoids per-frame array allocations.
	public function set(variable:String, arg:Dynamic, exclusions:Array<String> = null)
	{
		setOnLuas(variable, arg, exclusions);
		setOnHScript(variable, arg, exclusions);
	}

	public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null)
	{
		#if FEATURE_LUA
		if (luaArray.length == 0)
			return;

		for (script in luaArray)
		{
			if (exclusions != null && exclusions.contains(script.scriptName))
				continue;
			script.set(variable, arg);
		}
		#end
	}

	public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null)
	{
		#if FEATURE_HSCRIPT
		if (hscriptArray.length == 0)
			return;

		if (!instancesExclude.contains(variable))
			instancesExclude.push(variable);

		for (script in hscriptArray)
		{
			if (exclusions != null && exclusions.contains(script.origin))
				continue;
			script.set(variable, arg);
		}
		#end
	}

	#if FEATURE_LUA
	public function startLuasNamed(luaFile:String, ?doFileMethod:String->Bool):Bool
	{
		function doFile(file:String):Bool
		{
			if (!luaExtensions.contains(Path.extension(file)))
				return false;

			if (doFileMethod != null)
				return doFileMethod(file);

			var luaToLoad:String = file;
			if (!FileSystem.exists(luaToLoad))
			{
				#if FEATURE_MODS
				luaToLoad = Paths.modFolders(file);
				if (!FileSystem.exists(luaToLoad))
				#end
				luaToLoad = Paths.getPath(file);
			}

			if (FileSystem.exists(luaToLoad))
			{
				for (script in luaArray)
					if (script.scriptName == luaToLoad)
						return false;

				new FunkinLua(luaToLoad);
				return true;
			}
			return false;
		}

		var ext = Path.extension(luaFile);
		if (ext != null && ext.length > 0 && luaExtensions.contains(ext))
			return doFile(luaFile);

		var loaded = false;
		for (ext in luaExtensions)
			if (doFile(Path.withExtension(luaFile, ext)))
				loaded = true;
		return loaded;
	}
	#end

	#if FEATURE_HSCRIPT
	public function startHScriptsNamed(scriptFile:String, ?doFileMethod:String->Bool):Bool
	{
		function doFile(file:String):Bool
		{
			if (!hscriptExtensions.contains(Path.extension(file)))
				return false;

			if (doFileMethod != null)
				return doFileMethod(file);

			var scriptToLoad:String = file;
			if (!FileSystem.exists(scriptToLoad))
			{
				#if FEATURE_MODS
				scriptToLoad = Paths.modFolders(file);
				if (!FileSystem.exists(scriptToLoad))
				#end
				scriptToLoad = Paths.getPath(file);
			}

			if (FileSystem.exists(scriptToLoad))
			{
				if (SScript.global.exists(scriptToLoad))
					return false;
				initHScript(scriptToLoad);
				return true;
			}
			return false;
		}

		var ext = Path.extension(scriptFile);
		if (ext != null && ext.length > 0 && hscriptExtensions.contains(ext))
			return doFile(scriptFile);

		var loaded = false;
		for (ext in hscriptExtensions)
			if (doFile(Path.withExtension(scriptFile, ext)))
				loaded = true;
		return loaded;
	}

	public function initHScript(file:String):Void
	{
		try
		{
			var times:Float = Date.now().getTime();
			var newScript = new HScript(null, file, null, publicVariables);
			if (newScript.parsingException != null)
			{
				state.addTextToDebug('ERROR ON LOADING: ${newScript.parsingException.message}', FlxColor.RED);
				newScript.destroy();
				return;
			}

			trace('initialized hscript interp successfully: $file (${Std.int(Date.now().getTime() - times)}ms)');
			hscriptArray.push(newScript);
			if (newScript.exists('onCreate'))
			{
				var callValue = newScript.call('onCreate');
				if (!callValue.succeeded)
				{
					for (e in callValue.exceptions)
					{
						if (e != null)
							state.addTextToDebug('ERROR ($file: onCreate) - ${e.details()}', FlxColor.RED);
					}
					newScript.destroy();
					hscriptArray.remove(newScript);
				}
			}
		}
		catch (e)
		{
			state.addTextToDebug('ERROR - ' + e.details(), FlxColor.RED);
			var old = cast(SScript.global.get(file), HScript);
			if (old != null)
			{
				old.destroy();
				hscriptArray.remove(old);
			}
		}
	}
	#end

	public function stop():Void
	{
		#if FEATURE_LUA
		for (lua in luaArray)
			lua.stop();
		#end

		#if FEATURE_HSCRIPT
		for (script in hscriptArray)
		{
			if (script != null)
				script.stop();
		}
		#end
	}

	public function destroy():Void
	{
		#if FEATURE_LUA
		for (lua in luaArray)
		{
			lua.call('onDestroy', []);
			lua.stop();
		}
		luaArray = [];
		// The scripts of the state below a substate still use them
		if (state is FlxState && !(state is FlxSubState))
			FunkinLua.customFunctions.clear();
		#end

		#if FEATURE_HSCRIPT
		for (script in hscriptArray)
		{
			if (script != null)
			{
				script.call('onDestroy');
				script.destroy();
			}
		}
		hscriptArray.resize(0);
		if (state is FlxState && !(state is FlxSubState))
			HScript.sharedStaticVariables.clear();
		#end

		#if FEATURE_CPPIA
		for (script in cppiaArray ?? [])
			script.destroy();
		cppiaArray = [];
		#end
	}
}
