import sys.FileSystem;
import sys.io.File;

using StringTools;

/**
 * Null for `args` means it's a variable, and a missing `type` can be anything.
 */
typedef Field =
{
	name:String,
	?type:String,
	?args:String,
	?isStatic:Bool
}

typedef TypeInfo =
{
	?parent:String,
	fields:Array<Array<Null<String>>>,
	?statics:Array<Array<Null<String>>>
}

private typedef Declaration =
{
	kind:String,
	lines:Array<String>
}

/**
 * What the classes that scripts can reach have in them, from the stubs that mods are compiled with.
 */
class ScriptTypes
{
	static final STUBS:String = 'shadowcode/stubs/src';

	/**
	 * Has too much, and scripts don't get far into these.
	 */
	static final SKIPPED:EReg = ~/^(cpp|haxe|hl|js|lime|sys|hscript|macros)\./;

	/**
	 * From `ClassesMacro`, the folders are the ones with the engine's own code.
	 */
	public static var engine(get, null):{name:String, sources:Array<String>};

	static function get_engine():{name:String, sources:Array<String>}
	{
		if (engine == null)
			engine = haxe.Json.parse(File.getContent('shadowcode/stubs/engine.json'));

		return engine;
	}

	/**
	 * `??` only exists since Haxe 4.3.
	 */
	public static function or<T>(value:Null<T>, other:T):T
	{
		return value == null ? other : value;
	}

	/**
	 * Whether the engine has it in its own code, and not in a library.
	 */
	public static function isOwn(name:String):Bool
	{
		// The part before the class is the file
		final module:String = ~/^((?:[a-z_]\w*\.)*[A-Z]\w*).*$/.replace(name, '$1');

		return Lambda.exists(engine.sources, (folder) -> FileSystem.exists('$folder/${module.replace('.', '/')}.hx'));
	}

	static final modules:Map<String, Map<String, Declaration>> = [];

	/**
	 * All of the classes there are, also the ones that `collect` doesn't have.
	 */
	public static function getNames(folder:String = ''):Array<String>
	{
		final names:Array<String> = [];
		for (file in FileSystem.readDirectory('$STUBS/$folder'))
		{
			final path:String = folder == '' ? file : '$folder/$file';
			if (FileSystem.isDirectory('$STUBS/$path'))
				for (name in getNames(path))
					names.push(name);
			else if (file.endsWith('.hx'))
			{
				final module:String = path.substr(0, path.length - 3).replace('/', '.');
				for (name => declaration in getModule(module))
					if (declaration.kind != 'interface')
						names.push(module.split('.').pop() == name ? module : '$module.$name');
			}
		}
		names.sort(Reflect.compare);

		return names;
	}

	/**
	 * The classes in the packages of the engine and Flixel, and everything they lead to.
	 */
	public static function collectAll(names:Array<String>):Map<String, TypeInfo>
	{
		return collect(names.filter((name) -> name.startsWith('flixel.') || isOwn(name)));
	}

	/**
	 * Everything that can be reached from these, by the name that `resolve` gives.
	 */
	public static function collect(paths:Array<String>):Map<String, TypeInfo>
	{
		final types:Map<String, TypeInfo> = [];
		final waiting:Array<String> = paths.copy();
		while (waiting.length > 0)
		{
			final path:Null<String> = resolve(waiting.shift());
			if (path == null || types.exists(path) || SKIPPED.match(path))
				continue;

			final declaration:Declaration = find(path);
			final fields:Array<Field> = getFields(declaration.lines);
			final toRow = (field:Field) -> field.args == null ? [field.name, field.type] : [field.name, field.type, field.args];
			final info:TypeInfo = {fields: [for (field in fields) if (!field.isStatic) toRow(field)]};
			final statics:Array<Array<Null<String>>> = [for (field in fields) if (field.isStatic) toRow(field)];
			if (statics.length > 0)
				info.statics = statics;

			final parent:EReg = ~/\bextends ([\w.]+)/;
			if (declaration.kind == 'class' && parent.match(declaration.lines[0]))
			{
				info.parent = or(resolve(parent.matched(1)), parent.matched(1));
				waiting.push(info.parent);
			}
			types.set(path, info);

			for (field in fields)
				if (field.type != null)
					for (part in ~/[<>,\s]+/g.split(field.type))
						if (part.contains('.'))
							waiting.push(part);
		}

		return types;
	}

	/**
	 * The class behind a name, typedefs and most abstracts only stand for another one.
	 *
	 * @return Null when it's nothing with fields.
	 */
	public static function resolve(path:Null<String>, depth:Int = 0):Null<String>
	{
		if (path == null || depth > 5)
			return null;

		final declaration:Null<Declaration> = find(path);
		if (declaration == null)
			return null;

		return switch (declaration.kind)
		{
			case 'class': path;
			case 'abstract':
				final inside:EReg = ~/abstract \w+(?:<[^(]*>)?\(([\w.]+)/;
				inside.match(declaration.lines[0]) ? resolve(inside.matched(1), depth + 1) : null;
			case 'typedef':
				final target:EReg = ~/typedef \w+(?:<[^=]*>)?\s*=\s*([\w.]+)/;
				target.match(declaration.lines.slice(0, 3).join('\n')) ? resolve(target.matched(1), depth + 1) : null;
			default: null;
		}
	}

	static function find(path:String):Null<Declaration>
	{
		final dot:Int = path.lastIndexOf('.');
		final name:String = path.substr(dot + 1);
		final own:Null<Declaration> = getModule(path)[name];

		return own != null || dot < 0 ? own : getModule(path.substr(0, dot))[name];
	}

	/**
	 * One file can have several.
	 */
	static function getModule(path:String):Map<String, Declaration>
	{
		if (modules.exists(path))
			return modules[path];

		final found:Map<String, Declaration> = [];
		modules.set(path, found);
		final file:String = '$STUBS/${path.replace('.', '/')}.hx';
		if (!FileSystem.exists(file))
			return found;

		final start:EReg = ~/^(?:(?:private|final|extern) )*(class|interface|typedef|enum abstract|abstract|enum) (\w+)/;
		var lines:Array<String> = [];
		for (line in File.getContent(file).split('\n'))
		{
			if (!line.startsWith('\t') && start.match(line))
			{
				lines = [];
				found.set(start.matched(2), {kind: start.matched(1), lines: lines});
			}
			lines.push(line);
		}

		return found;
	}

	public static function getFields(lines:Array<String>):Array<Field>
	{
		final fields:Map<String, Field> = [];
		final start:EReg = ~/^\t((?:(?:public|private|static|inline|final|dynamic|override|extern|overload|#if [^\n]*? #end) )*)(var|final|function) (\w+)/;
		for (i => line in lines)
		{
			if (!start.match(line))
				continue;

			final name:String = start.matched(3);
			if (name == 'new' || ~/^[gs]et_/.match(name))
				continue;

			// Arguments can go on for more lines
			final code:String = lines.slice(i, i + 20).join('\n');
			var rest:Int = start.matchedPos().len;
			final field:Field = {name: name, isStatic: start.matched(1).contains('static')};
			if (start.matched(2) == 'function')
			{
				final open:Int = code.indexOf('(', rest);
				final args:String = getInside(code, open);
				field.args = ~/\s+/g.replace(args, ' ').trim();
				rest = open + args.length + 2;
			}
			else if (code.charAt(rest) == '(')
				rest = code.indexOf(')', rest) + 1;

			if (code.charAt(rest) == ':')
				field.type = simplify(readType(code, rest + 1));
			fields.set(name, field);
		}

		final sorted:Array<Field> = [for (field in fields) field];
		sorted.sort((a, b) -> Reflect.compare(a.name, b.name));

		return sorted;
	}

	/**
	 * Until what ends it, which isn't inside of <> or {}.
	 */
	static function readType(code:String, start:Int):String
	{
		var depth:Int = 0;
		for (i in start...code.length)
		{
			switch (code.charAt(i))
			{
				case '<' | '(' | '{' if (i == start || code.charAt(i) != '{' || depth > 0): depth++;
				case '>' if (code.charAt(i - 1) != '-'): depth--;
				case ')' | '}': depth--;
				case ';' | '=' | '{' | ' ' if (depth <= 0): return code.substring(start, i);
			}
		}

		return '';
	}

	/**
	 * @return Null for what can be anything.
	 */
	public static function simplify(type:String):Null<String>
	{
		final optional:EReg = ~/^Null<(.*)>$/;
		type = type.trim();
		while (optional.match(type))
			type = optional.matched(1);

		return ~/^(Dynamic|Any|T|Void)?$/.match(type) || type.contains('->') || type.contains('{') ? null : type;
	}

	/**
	 * What's between the bracket there and the one that closes it.
	 */
	public static function getInside(code:String, open:Int):String
	{
		var depth:Int = 0;
		for (i in open...code.length)
		{
			switch (code.charAt(i))
			{
				case '(' | '[' | '{':
					depth++;
				case ')' | ']' | '}':
					if (--depth == 0)
						return code.substring(open + 1, i);
			}
		}

		return '';
	}
}
