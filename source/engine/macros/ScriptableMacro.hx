package macros;

#if macro
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;

/**
 * Fixes library classes that don't compile when the engine is a CPPIA host.
 */
class ScriptableMacro
{
	static final RAW_POINTER_CLASSES:Array<String> = ['hxarchive.ArchiveReader', 'hxffmpeg.impl.Player'];

	public static function init():Void
	{
		for (name in RAW_POINTER_CLASSES)
			Compiler.addGlobalMetadata(name, '@:build(macros.ScriptableMacro.inlineRawPointers())', false);
	}

	/**
	 * Haxe writes a script version of every function, but scripts can't return a raw pointer.
	 * Functions that are extern and inline don't get one.
	 */
	public static function inlineRawPointers():Array<Field>
	{
		final fields:Array<Field> = Context.getBuildFields();
		for (field in fields)
		{
			switch (field.kind)
			{
				case FFun({ret: TPath({pack: ['cpp'], name: 'RawPointer'})}) if (!field.access.contains(AStatic)):
					field.access = [for (access in field.access) if (access != AInline) access].concat([AExtern, AInline]);
				default:
			}
		}

		return fields;
	}
}
#end
