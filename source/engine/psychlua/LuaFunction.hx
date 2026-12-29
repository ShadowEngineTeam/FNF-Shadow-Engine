package psychlua;

#if FEATURE_LUA
import hxluau.Types;

/**
 * Holds a Lua function that can be called from Haxe.
 * 
 * @see https://github.com/DragShot/linc_luajit/blob/master/llua/LuaCallback.hx
 * 
 * @author DragShot
 */
@:allow(psychlua.Convert)
class LuaFunction
{
	@:noCompletion
	private var l:Null<cpp.Pointer<Lua_State>>;

	@:noCompletion
	private var ref:Int;

	private static var kept:Array<LuaReference> = [];

	private static var nextSweep:Int = 64;

	/**
	 * Creates a new LuaFunction instance.
	 * 
	 * @param l The Lua state pointer.
	 * @param ref The Lua function reference.
	 */
	private function new(l:cpp.Pointer<Lua_State>, ref:Int):Void
	{
		this.l = l;
		this.ref = ref;

		if (kept.length >= nextSweep)
		{
			kept = kept.filter(k ->
			{
				if (k.func.get() != null)
					return true;
				Lua.unref(k.l.raw, k.ref);
				return false;
			});
			nextSweep = kept.length < 32 ? 64 : kept.length * 2;
		}
		kept.push(new LuaReference(l, ref, this));
	}

	/** Lets go of the functions of a script that is about to close. **/
	public static function closing(state:cpp.RawPointer<Lua_State>):Void
	{
		kept = kept.filter(k ->
		{
			if (k.l.raw != state)
				return true;
			final func:Null<LuaFunction> = k.func.get();
			if (func != null)
				func.l = null;
			return false;
		});
	}

	/**
	 * Calls the Lua function.
	 * 
	 * @param args The function arguments.
	 * @return The function results as a Haxe array.
	 */
	public function call(args:Array<Dynamic>):Array<Dynamic>
	{
		if (l != null)
		{
			Lua.rawgeti(l.raw, Lua.REGISTRYINDEX, ref);

			return Convert.callFunctionWithoutName(l.raw, args);
		}

		return [];
	}

	/**
	 * Disposes of the Lua function reference.
	 */
	public function dispose():Void
	{
		if (l != null)
		{
			kept = kept.filter(k -> k.ref != ref || k.l.raw != l.raw);
			Lua.unref(l.raw, ref);
			l = null;
		}
	}
}

/** What Lua keeps for a function, to let go of it once Haxe does not have the function anymore. **/
private class LuaReference
{
	public final l:cpp.Pointer<Lua_State>;
	public final ref:Int;
	public final func:cpp.vm.WeakRef<LuaFunction>;

	public function new(l:cpp.Pointer<Lua_State>, ref:Int, func:LuaFunction)
	{
		this.l = l;
		this.ref = ref;
		this.func = new cpp.vm.WeakRef(func);
	}
}
#end
