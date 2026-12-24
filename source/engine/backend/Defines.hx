package backend;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;
#end

/**
 * The defines the engine was built with, like `FEATURE_LUA` or `windows`.
 *
 * Mods are compiled apart from the engine, so their `#if` doesn't know them. They can check them here while they run.
 */
class Defines
{
	#if !macro
	static final values:Map<String, String> = getValues();

	public static function exists(name:String):Bool
	{
		return values.exists(name);
	}

	/**
	 * The value of a define, `1` for the ones without any and null when it isn't defined.
	 */
	public static function get(name:String):Null<String>
	{
		return values.get(name);
	}
	#end

	static macro function getValues():Expr
	{
		final expressions:Array<Expr> = [];
		for (name => value in Context.getDefines())
		{
			// Folders of the computer that built the engine
			if (value.indexOf('/') == -1 && value.indexOf('\\') == -1)
				expressions.push(macro $v{name} => $v{value});
		}

		return macro $a{expressions};
	}
}
