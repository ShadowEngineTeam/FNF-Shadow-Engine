package backend.scripting;

#if FEATURE_CPPIA
import cpp.cppia.Module;
import haxe.io.Bytes;

/**
 * A manager for a cppia module in a mod.
 */
class CppiaMod
{
	static final VERSION_PREFIX:String = 'shadow_engine_version:';
	static final VERSION:String = haxe.macro.Compiler.getDefine('SHADOW_ENGINE_VERSION');

	public final name:String;

	/**
	 * All the classes that this module has.
	 */
	public final classes:Map<String, Class<Dynamic>> = new Map<String, Class<Dynamic>>();

	/**
	 * The scripts of the mod that are running on a state.
	 */
	public final scripts:Array<CppiaScript> = [];

	/**
	 * The mod's `Main`, null when it isn't started.
	 */
	public var main(default, null):Null<CppiaMain> = null;

	final module:Module;

	/**
	 * Try parsing a module before we could load it.
	 */
	public function new(name:String, path:String)
	{
		this.name = name;

		final bytes:Null<Bytes> = File.getBytes(path);
		if (bytes == null || bytes.length == 0)
			throw '$path is empty or could not be read.';

		var madeFor:Null<String> = null;
		var types:Array<String> = [];
		try
		{
			final header:CppiaHeader = new CppiaHeader(bytes);
			final version:Null<String> = Lambda.find(header.strings, text -> text.startsWith(VERSION_PREFIX));
			if (version != null)
				madeFor = version.substr(VERSION_PREFIX.length);
			types = header.types;

			module = Module.fromData(bytes.getData());
		}
		catch (e:Dynamic)
		{
			throw explainError(path, Std.string(e), madeFor);
		}

		if (madeFor != null && madeFor != VERSION)
			trace('$name was made for version $madeFor of the engine, this is version $VERSION. It might not work properly.');

		for (type in types)
		{
			final cl:Null<Class<Dynamic>> = module.resolveClass(type);
			if (cl != null)
				classes.set(type, cl);
		}
	}

	static function explainError(path:String, error:String, madeFor:Null<String>):String
	{
		if (!error.startsWith('Could not link '))
			return '$path is damaged or is not a CPPIA file ($error).';

		final reason:String = 'It uses something this version of the engine does not have:\n${error.substr('Could not link '.length)}';

		return madeFor == null || madeFor == VERSION ? reason : '$reason\nIt was made for version $madeFor of the engine, this is version $VERSION.';
	}

	/**
	 * Start a module on it's entry point (its `Main` class)
	 */
	public function start():Void
	{
		final cl:Null<Class<Dynamic>> = classes.get('Main');
		if (cl == null || !isExtending(cl, CppiaMain))
			throw 'It needs a class named Main that extends ${Type.getClassName(CppiaMain)}.';

		CppiaMain.last = null;
		try
		{
			module.boot();
			main = Type.createInstance(cl, []);
		}
		catch (e:Dynamic)
		{
			main = CppiaMain.last;
			throw 'Its code stopped with an error: $e${haxe.CallStack.toString(haxe.CallStack.exceptionStack())}';
		}
	}

	/**
	 * Lets the mod clean up after itself with `Main.onDestroy`, if it has one.
	 */
	public function stop():Void
	{
		for (script in scripts.copy())
			script.destroy();

		try
		{
			main?.onDestroy();
		}
		catch (e:Dynamic)
		{
			trace('$name: onDestroy stopped with an error: $e');
		}

		main = null;
	}

	/**
	 * Frees the code once nothing uses it anymore. The mod can't be started again after this.
	 */
	public function release():Void
	{
		// Haxe's class for modules doesn't have this function yet
		untyped module.release();
	}

	/**
	 * The classes of the mod that extend a class, directly or through others, sorted by name.
	 */
	public function getClassesExtending(parent:Class<Dynamic>):Array<Class<Dynamic>>
	{
		final names:Array<String> = [for (name in classes.keys()) name];
		names.sort(Reflect.compare);

		return [
			for (name in names)
			{
				if (isExtending(classes.get(name), parent))
					classes.get(name);
			}
		];
	}

	static function isExtending(cl:Class<Dynamic>, parent:Class<Dynamic>):Bool
	{
		var current:Null<Class<Dynamic>> = Type.getSuperClass(cl);
		while (current != null && current != parent)
			current = Type.getSuperClass(current);

		return current != null;
	}

	/**
	 * Whether the mod has a function, going by the names in an error's stack.
	 */
	public function hasFunction(className:String, functionName:String):Bool
	{
		final cl:Null<Class<Dynamic>> = classes.get(className);

		return cl != null
			&& (functionName == 'new' || Type.getClassFields(cl).contains(functionName) || Type.getInstanceFields(cl).contains(functionName));
	}
}

/**
 * The start of a CPPIA file, a list of the texts in it and one of the types.
 */
private class CppiaHeader
{
	public final strings:Array<String>;
	public final types:Array<String>;

	final bytes:Bytes;
	var position:Int = 0;

	public function new(bytes:Bytes)
	{
		this.bytes = bytes;

		final format:String = readWord();
		if (format != 'CPPIA' && format != 'CPPIB')
			throw 'Bad magic';

		strings = readList();
		types = [for (type in readList()) type.replace('::', '.')];
	}

	function readList():Array<String>
	{
		return [for (_ in 0...readNumber()) readText()];
	}

	function readText():String
	{
		final length:Int = readNumber();
		final text:String = bytes.getString(position + 1, length);
		position += length + 1;

		return text;
	}

	function readNumber():Int
	{
		final number:Null<Int> = Std.parseInt(readWord());
		if (number == null || number < 0 || number > bytes.length)
			throw 'Bad header';

		return number;
	}

	function readWord():String
	{
		while (position < bytes.length && bytes.get(position) <= ' '.code)
			position++;

		final start:Int = position;
		while (position < bytes.length && bytes.get(position) > ' '.code)
			position++;

		return bytes.getString(start, position - start);
	}
}
#end
