package psychlua;

#if FEATURE_LUA
import haxe.Constraints.IMap;
import psychlua.FunkinLua.State;
import hxluau.Types;

/**
 * Some borrowed code from hxluajit-wrapper.
 * @see https://github.com/MAJigsaw77/hxluajit-wrapper/blob/main/hxluajit/wrapper/LuaConverter.hx
 * 
 * We didn't use hxluajit-wrapper because we wanted to have our functions and methods as similar as possible to linc_luajit
 */
class Convert
{
	public static function addCallback(l:State, name:String, func:Dynamic)
	{
		// PsychLua expects the function to be null for local callbacks so if func is not TFunction we don't add the callback here
		if (Type.typeof(func) == TFunction)
			callbacks.set(name, func);

		Lua.pushstring(l, name);
		Lua.pushcclosure(l, cpp.Callable.fromStaticFunction(handleCallback), name, 1);
		Lua.setglobal(l, name);
	}

	public static function removeCallback(l:State, name:String)
	{
		if (!callbacks.exists(name))
			return;

		callbacks.remove(name);

		Lua.pushnil(l);
		Lua.setglobal(l, name);
	}

	public static function toLua(l:State, v:Dynamic):Bool
	{
		// Handle common reference types before Type.typeof() allocates their enum descriptors.
		if (v == null)
		{
			Lua.pushnil(l);
			return true;
		}

		if ((v is String))
		{
			Lua.pushstring(l, cast(v, String));
			return true;
		}

		if ((v is Array))
		{
			final elements:Array<Dynamic> = v;

			Lua.createtable(l, elements.length, 0);

			for (i in 0...elements.length)
			{
				Lua.pushinteger(l, i + 1);
				toLua(l, elements[i]);
				Lua.settable(l, -3);
			}
			return true;
		}

		switch (Type.typeof(v))
		{
			case TInt:
				Lua.pushinteger(l, cast(v, Int));
			case TFloat:
				Lua.pushnumber(l, cast(v, Float));
			case TBool:
				Lua.pushboolean(l, v == true ? 1 : 0);
			case TObject:
				final fields:Array<String> = Reflect.fields(v);
				final vx:Dynamic = Reflect.field(v, 'x');
				final vy:Dynamic = Reflect.field(v, 'y');
				final vz:Dynamic = Reflect.field(v, 'z');
				if (fields.length == 3 && vx != null && vy != null && vz != null
						&& (Type.typeof(vx) == TFloat || Type.typeof(vx) == TInt)
						&& (Type.typeof(vy) == TFloat || Type.typeof(vy) == TInt)
						&& (Type.typeof(vz) == TFloat || Type.typeof(vz) == TInt))
				{
					Lua.pushvector(l, cast(vx, Float), cast(vy, Float), cast(vz, Float));
				}
				else
				{
					Lua.createtable(l, fields.length, 0);

					for (field in fields)
					{
						Lua.pushstring(l, field);
						toLua(l, Reflect.field(v, field));
						Lua.settable(l, -3);
					}
				}
			case TClass(String):
				Lua.pushstring(l, cast(v, String));
			case TClass(Array):
				final elements:Array<Dynamic> = v;

				Lua.createtable(l, elements.length, 0);

				for (i in 0...elements.length)
				{
					Lua.pushinteger(l, i + 1);
					toLua(l, elements[i]);
					Lua.settable(l, -3);
				}
			case TClass(_) if (Std.isOfType(v, IMap)):
				final map:IMap<Dynamic, Dynamic> = cast v;

				Lua.createtable(l, 0, Lambda.count(map));

				for (key => value in map)
				{
					Lua.pushstring(l, Std.string(key));
					toLua(l, value);
					Lua.settable(l, -3);
				}
			case TNull:
				Lua.pushnil(l);
			default:
				//trace('toLua: ${Type.typeof(v)}');
				Lua.pushnil(l);
				return false;
		}
		return true;
	}

	public static function fromLua(l:State, idx:Int):Dynamic
	{
		var ret:Dynamic = null;

		switch (Lua.type(l, idx))
		{
			case type if (type == Lua.TNUMBER):
				ret = Lua.tonumber(l, idx);
			case type if (type == Lua.TSTRING):
				ret = Lua.tostring(l, idx).toString();
			case type if (type == Lua.TBOOLEAN):
				ret = Lua.toboolean(l, idx) == 1;
			case type if (type == Lua.TTABLE):
				ret = convertTable(l, idx);
			case type if (type == Lua.TFUNCTION):
				// The main thread, as a coroutine can be gone when the function is called
				ret = new LuaFunction(cpp.Pointer.fromRaw(Lua.mainthread(l)), Lua.ref(l, idx));
			case type if (type == Lua.TVECTOR):
				final vec:cpp.RawConstPointer<Lua_VectorType> = Lua.tovector(l, idx);
				if (vec != null)
					ret = {x: (vec[0] : Float), y: (vec[1] : Float), z: (vec[2] : Float)};
				else
					ret = null;
			case type if (type == Lua.TBUFFER):
				var bufPtr:cpp.RawPointer<cpp.Void> = Lua.tobuffer(l, idx, null);
				ret = bufPtr != null ? cpp.Pointer.fromRaw(bufPtr) : null;
			case type if (type == Lua.TUSERDATA || type == Lua.TLIGHTUSERDATA):
				ret = cpp.Pointer.fromRaw(Lua.touserdata(l, idx));
			case type if (type == Lua.TNIL):
				ret = null;
			default:
				//trace('fromLua: ${Lua.type(l, idx)}');
				ret = null;
		}

		return ret;
	}

	public static function callFunctionWithoutName(l:State, args:Array<Dynamic>):Array<Dynamic>
	{
		// What was there before belongs to the caller
		final top:Int = Lua.gettop(l) - 1;

		for (arg in args)
			toLua(l, arg);

		final status:Int = Lua.pcall(l, args.length, Lua.MULTRET, 0);

		if (status != Lua.OK)
		{
			final rawErr = Lua.tostring(l, -1);
			final error:String = rawErr != null ? rawErr.toString() : 'Unknown error';
			trace('Error calling a function without name: $error');
			Lua.pop(l, 1);

			return [];
		}

		final args:Array<Dynamic> = [];

		{
			final count:Int = Lua.gettop(l) - top;

			for (i in 0...count)
				args.push(fromLua(l, top + i + 1));

			Lua.pop(l, count);
		}

		return args;
	}

	@:noCompletion
	private static function convertTable(l:State, idx:Int):Dynamic
	{
		var isArray:Bool = true;

		var count:Int = 0;
		var maxIndex:Int = 0;

		iterateTable(l, idx, function():Void
		{
			count++;

			if (isArray)
			{
				if (Lua.type(l, -2) == Lua.TNUMBER)
				{
					final key:Float = Lua.tonumber(l, -2);
					final index:Int = Std.int(key);

					if (index < 1 || index != key) // not a positive whole number
						isArray = false;
					else if (index > maxIndex)
						maxIndex = index;
				}
				else
					isArray = false;
			}
		});

		if (count == 0)
			return {};

		if (isArray && maxIndex == count)
		{
			final obj:Array<Dynamic> = [];

			iterateTable(l, idx, function():Void
			{
				obj[Std.int(Lua.tonumber(l, -2)) - 1] = fromLua(l, -1);
			});

			return obj;
		}
		else
		{
			final obj:haxe.DynamicAccess<Dynamic> = {};

			iterateTable(l, idx, function():Void
			{
				obj.set(Std.string(fromLua(l, -2)), fromLua(l, -1));
			});

			return obj;
		}
	}

	@:noCompletion
	private static function iterateTable(l:State, idx:Int, fn:Void->Void):Void
	{
		Lua.pushnil(l);

		while (Lua.next(l, idx < 0 ? idx - 1 : idx) != 0)
		{
			fn();

			Lua.pop(l, 1);
		}
	}

	@:noCompletion
	private static var funcs = [];

	@:noCompletion
	private static function handleMethod(l:State):Int
	{
		var argsLength:Int = Lua.gettop(l);
		var method = funcs[cast Lua.tonumber(l, Lua.upvalueindex(1))];
		var args = [];

		for (i in 0...argsLength)
			args[i] = fromLua(l, i + 1);

		try
		{
			var result = Reflect.callMethod(null, method, args);
			if (result != null)
				return toLua(l, result) ? 1 : 0;
			else
				return 0;
		}
		catch (e)
		{
			LuaL.error(l, '%s', cpp.ConstCharStar.fromString('METHOD ERROR!\n${e.stack}'));
			return 0;
		}
	}

	/** The message of an exception, and where in the engine it comes from. **/
	public static function describe(e:haxe.Exception):String
	{
		final calls:Array<String> = [];
		for (item in e.stack)
		{
			switch (item)
			{
				case FilePos(_, file, line) if (calls.length < 3 && file != null && !file.endsWith('Convert.hx') && !file.contains('std/')):
					final call:String = '$file:$line';
					if (!calls.contains(call))
						calls.push(call);
				default:
			}
		}
		return e.message + (calls.length > 0 ? ' (${calls.join(' < ')})' : '');
	}

	@:noCompletion
	private static var callbacks:Map<String, Dynamic> = new Map();

	@:noCompletion
	private static function handleCallback(l:State):Int
	{
		final callbackName:String = Lua.tostring(l, Lua.upvalueindex(1));
		try
		{
			// Callbacks work in coroutines too
			final main:State = Lua.mainthread(l);
			var callbackMethod:Dynamic = callbacks.get(callbackName);

			if (callbackMethod == null)
			{
				// trace('checking last script');
				var last:FunkinLua = FunkinLua.lastCalledScript;
				if (last == null || last.lua != main)
				{
					// trace('looping thru scripts');
					for (script in cast(FunkinLua.getCurrentMusicState().luaArray, Array<Dynamic>))
					{
						final funk:FunkinLua = cast(script, FunkinLua);
						if (funk != FunkinLua.lastCalledScript && funk != null && funk.lua == main)
						{
							// trace('found script');
							callbackMethod = funk.callbacks.get(callbackName);
							break;
						}
					}
				}
				else
				{
					callbackMethod = last.callbacks.get(callbackName);
				}
			}

			if (callbackMethod == null)
				return 0;

			var nparams:Int = Lua.gettop(l);
			var args:Array<Dynamic> = [];

			for (i in 0...nparams)
			{
				args[i] = fromLua(l, i + 1);
			}

			var ret:Dynamic = null;
			/* return the number of results */

			ret = Reflect.callMethod(null, callbackMethod, args);

			if (ret != null)
			{
				toLua(l, ret);
				return 1;
			}
		}
		catch (e:haxe.Exception)
		{
			LuaL.error(l, '%s', cpp.ConstCharStar.fromString('$callbackName: ${describe(e)}'));
			return 0;
		}

		return 0;
	}
}
#end
