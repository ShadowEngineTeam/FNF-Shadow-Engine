package macros;

import haxe.macro.Expr;
#if macro
import haxe.macro.Context;
import haxe.macro.Type;
#end

/**
 * Lists every shader class in the build: openfl's, flixel's, the engine's and the libraries'.
 */
class ShaderClassMacro
{
	static inline final RESOURCE:String = 'ShadowEngine_ShaderClasses';

	/**
	 * The names of the classes that extend `openfl.display.Shader` and can be made without arguments.
	 * Runtime shaders are left out, since they are made from source files.
	 */
	public static macro function list():ExprOf<Array<String>>
	{
		if (!registered)
		{
			registered = true;
			Context.onGenerate(onGenerate);
		}

		return macro
		{
			final data:Null<String> = haxe.Resource.getString($v{RESOURCE});
			data == null ? [] : (haxe.Unserializer.run(data) : Array<String>);
		};
	}

	#if macro
	static var registered:Bool = false;

	static function onGenerate(types:Array<Type>):Void
	{
		final names:Array<String> = [];

		for (type in types)
		{
			switch (type)
			{
				case TInst(ref, _):
					final cls:ClassType = ref.get();
					if (cls.isInterface || cls.isExtern || cls.kind != KNormal)
						continue;

					final name:String = ref.toString();
					if (name == 'openfl.display.Shader' || !extendsShader(cls) || extendsClass(cls, 'flixel.addons.display.FlxRuntimeShader'))
						continue;

					// The copies ShadowScript makes for scripts to extend have the sources of the class they copy
					if (StringTools.endsWith(name, '_HSX'))
						continue;

					if (cls.constructor == null || !hasOptionalArgs(cls.constructor.get().type))
						continue;

					names.push(name);
				default:
			}
		}

		Context.addResource(RESOURCE, haxe.io.Bytes.ofString(haxe.Serializer.run(names)));
	}

	static function extendsShader(cls:ClassType):Bool
		return extendsClass(cls, 'openfl.display.Shader');

	static function extendsClass(cls:ClassType, target:String):Bool
	{
		var current:Null<ClassType> = cls;

		while (current != null)
		{
			if (current.pack.concat([current.name]).join('.') == target)
				return true;

			current = current.superClass != null ? current.superClass.t.get() : null;
		}

		return false;
	}

	static function hasOptionalArgs(type:Type):Bool
	{
		return switch (type)
		{
			case TFun(args, _): Lambda.foreach(args, arg -> arg.opt);
			case TLazy(f): hasOptionalArgs(f());
			default: false;
		}
	}
	#end
}
