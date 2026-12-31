package macros;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Context;

class BuildMessages
{
	public static function init():Void
	{
		if (Context.defined("display"))
			return;

		final configured:String = "Configured project successfully!";

		if (Context.defined("cpp"))
		{
			final messages:String = '<echo value="$configured"/><echo value="Starting build..."/>';
			Compiler.addMetadata("@:buildXml('" + messages + "')", "backend.Main");
		}
		else
			Sys.println(configured);
	}
}
#end
