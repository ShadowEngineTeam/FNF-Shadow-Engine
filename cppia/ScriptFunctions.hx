import haxe.Json;
import sys.FileSystem;
import sys.io.File;

using StringTools;

typedef ScriptName =
{
	name:String,
	/**
	 * Null for variables.
	 */
	?args:String,
	?deprecated:Bool
}

typedef ScriptCallback =
{
	name:String,
	?lua:String,
	?hscript:String
}

/**
 * What Lua and HScript can use, read from the code that gives it to them. Shadow Code suggests these.
 */
class ScriptFunctions
{
	static final SOURCE:String = 'source/engine';
	static final STUBS:String = 'cppia/stubs/src';

	/**
	 * The packages with states, `game` can be any of them.
	 */
	static final STATES:Array<String> = ['states', 'substates', 'options', 'psychlua'];

	/**
	 * The file of each class in HScript.
	 */
	static final classes:Map<String, String> = [];

	public static function toJson():String
	{
		final lua:Map<String, ScriptName> = [];
		final hscript:Map<String, ScriptName> = [];
		final callbacks:Map<String, ScriptCallback> = [];

		for (file in findFiles(SOURCE))
		{
			final code:String = File.getContent(file);
			switch (file.split('/').pop())
			{
				case 'FunkinLua.hx':
					findNames(code, ~/\b(?:set|addLocalCallback)\(['"](\w+)['"]( \+ i)?,\s*/, lua, false);
				case 'HScript.hx':
					findNames(code, ~/funk\.(?:set|addLocalCallback)\(['"](\w+)['"]( \+ i)?,\s*/, lua, false);
					findNames(code, ~/(?<![.\w])(?:set|setGlobal)\(['"](\w+)['"]( \+ i)?,\s*/, hscript, false);
					findClasses(code, hscript);
				default:
					findLoops(code, lua);
					findNames(code, ~/(?:\b(?:funk|lua)\.(?:set|addLocalCallback)\(|Lua_helper\.add_callback\(lua, |Convert\.addCallback\(lua, )['"](\w+)['"]( \+ i)?,\s*/, lua, file.endsWith('DeprecatedFunctions.hx'));
			}
			findCallbacks(code, callbacks);
			// Set while the game runs
			findNames(code, ~/\bsetOn(?:Scripts|Luas)\(['"](\w+)['"]( \+ i)?,\s*/, lua, false);
		}
		findClasses(File.getContent('source/library_shadows/compatibility/hscript/SScript.hx'), hscript);

		final members:Dynamic = {};
		for (name => path in classes)
		{
			final fields:Array<ScriptName> = findFields('$STUBS/${path.replace('.', '/')}.hx', true);
			if (fields.length > 0)
				Reflect.setField(members, name, fields);
		}
		Reflect.setField(members, 'game', findStateFields());

		return Json.stringify({lua: sort(lua), hscript: sort(hscript), callbacks: sort(callbacks), members: members});
	}

	/**
	 * Everything that states and the classes they extend have.
	 */
	static function findStateFields():Array<ScriptName>
	{
		final fields:Map<String, ScriptName> = [];
		final done:Map<String, Bool> = [];
		function add(file:String):Void
		{
			if (done.exists(file) || !FileSystem.exists(file))
				return;

			done.set(file, true);
			for (field in findFields(file, false))
				if (!fields.exists(field.name))
					fields.set(field.name, field);

			final parent:EReg = ~/\bextends ([\w.]+)/;
			final code:String = File.getContent(file);
			each(code, parent, (_) ->
			{
				// Only a file when it's not one of several classes in another one
				final path:String = '$STUBS/${parent.matched(1).replace('.', '/')}';
				add(FileSystem.exists('$path.hx') ? '$path.hx' : '${path.substring(0, path.lastIndexOf('/'))}.hx');
			});
		}

		for (pack in STATES)
			for (file in findFiles('$STUBS/$pack'))
				if (~/(State|Substate|SubState|Menu)\.hx$/.match(file))
					add(file);

		return sort(fields);
	}

	static function findFields(file:String, isStatic:Bool):Array<ScriptName>
	{
		if (!FileSystem.exists(file))
			return [];

		final code:String = File.getContent(file);
		final fields:Map<String, ScriptName> = [];
		final field:EReg = ~/\n\t((?:(?:public|private|static|inline|final|dynamic|override|extern|overload|#if [^\n]*? #end) )*)(var|final|function) (\w+)/;
		each(code, field, (end) ->
		{
			final name:String = field.matched(3);
			// Constants can be final without var
			if (name == 'new' || field.matched(1).contains('static') != isStatic || ~/^[gs]et_/.match(name))
				return;

			final entry:ScriptName = {name: name};
			if (field.matched(2) == 'function')
				entry.args = clean(getInside(code, code.indexOf('(', end)));
			fields.set(name, entry);
		});

		return sort(fields);
	}

	static function findNames(code:String, call:EReg, names:Map<String, ScriptName>, deprecated:Bool):Void
	{
		each(code, call, (end) ->
		{
			final args:Null<String> = getArguments(code, end);
			// The ones with a number are for each note direction
			final all:Array<String> = call.matched(2) == null ? [call.matched(1)] : [for (i in 0...4) call.matched(1) + i];
			for (name in all)
			{
				if (names.exists(name) && !names[name].deprecated)
					continue;

				final entry:ScriptName = {name: name};
				final type:EReg = ~/^((?:\w+\.)*[A-Z]\w*(?:\.[A-Z]\w*)?)\);/;
				if (type.match(code.substr(end, 100)))
					classes.set(name, type.matched(1));
				if (args != null)
					entry.args = args;
				if (deprecated)
					entry.deprecated = true;
				names.set(name, entry);
			}
		});
	}

	/**
	 * Like `for (name in ['a', 'b']) funk.set(name, ...)`.
	 */
	static function findLoops(code:String, names:Map<String, ScriptName>):Void
	{
		final loop:EReg = ~/for \(name in \[([^\]]+)\]\)\s*funk\.set\(name, */;
		each(code, loop, (end) ->
		{
			final args:Null<String> = getArguments(code, end);
			for (name in loop.matched(1).split(','))
				names.set(name.trim().substr(1, name.trim().length - 2), {name: name.trim().substr(1, name.trim().length - 2), args: args, deprecated: true});
		});
	}

	static function findClasses(code:String, names:Map<String, ScriptName>):Void
	{
		final call:EReg = ~/(?<![.\w])setClass\(((?:\w+\.)*)(\w+)\)/;
		each(code, call, (_) ->
		{
			names.set(call.matched(2), {name: call.matched(2)});
			classes.set(call.matched(2), call.matched(1) + call.matched(2));
		});
	}

	static function findCallbacks(code:String, callbacks:Map<String, ScriptCallback>):Void
	{
		final call:EReg = ~/\b(callOnScripts|callOnLuas|callOnHScript|call)\(['"]([a-z]\w+)['"](, *(\[|\w+))?/;
		each(code, call, (end) ->
		{
			final name:String = call.matched(2);
			final callback:ScriptCallback = callbacks[name] ?? {name: name};
			callbacks.set(name, callback);

			var args:String = '';
			if (call.matched(4) == '[')
				args = getInside(code, end - 1);
			else if (call.matched(4) != null)
			{
				// Made right before the call
				final start:Int = code.lastIndexOf('${call.matched(4)}:Array<Dynamic> = [', end);
				if (start >= 0)
					args = getInside(code, code.indexOf('[', start));
			}
			final names:Array<String> = [];
			for (value in split(args))
			{
				final name:String = toName(value);
				names.push(names.contains(name) ? name + (names.length + 1) : name);
			}
			args = names.join(', ');

			final target:String = call.matched(1);
			if (target != 'callOnHScript' && (callback.lua == null || callback.lua == ''))
				callback.lua = args;
			if (target != 'callOnLuas' && (callback.hscript == null || callback.hscript == ''))
				callback.hscript = args;
		});
	}

	/**
	 * Like `noteData` for `Math.abs(note.noteData)`.
	 */
	static function toName(value:String):String
	{
		if (value.contains('.indexOf('))
			return 'index';

		final name:EReg = ~/(\w+)\W*$/;
		if (value.contains('?') || value.contains("'") || !name.match(value) || ~/^\d/.match(name.matched(1)))
			return 'value';

		// daNote, dunceNote
		return ~/^d[a-z]+Note$/.match(name.matched(1)) ? 'note' : name.matched(1);
	}

	/**
	 * @return Null when the value isn't a function.
	 */
	static function getArguments(code:String, start:Int):Null<String>
	{
		final value:String = code.substr(start, 200);
		final reference:EReg = ~/^(?:LuaUtils|PlayState\.instance)\.(\w+)\)/;
		if (reference.match(value))
		{
			final owner:String = File.getContent(value.startsWith('LuaUtils') ? '$SOURCE/psychlua/LuaUtils.hx' : '$SOURCE/states/PlayState.hx');
			final method:Int = owner.indexOf('function ${reference.matched(1)}(');

			return method < 0 ? null : clean(getInside(owner, owner.indexOf('(', method)));
		}
		if (~/^function *\(/.match(value))
			return clean(getInside(code, code.indexOf('(', start)));
		if (value.startsWith('('))
		{
			final args:String = getInside(code, start);
			if (code.substr(start + args.length + 2, 4).ltrim().startsWith('->'))
				return clean(args);
		}

		return null;
	}

	static function clean(args:String):String
	{
		return ~/\s+/g.replace(args, ' ').trim();
	}

	/**
	 * What's between the bracket there and the one that closes it.
	 */
	static function getInside(code:String, open:Int):String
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

	static function split(values:String):Array<String>
	{
		final parts:Array<String> = [];
		var depth:Int = 0;
		var start:Int = 0;
		for (i in 0...values.length)
		{
			switch (values.charAt(i))
			{
				case '(' | '[' | '{':
					depth++;
				case ')' | ']' | '}':
					depth--;
				case ',' if (depth == 0):
					parts.push(values.substring(start, i));
					start = i + 1;
			}
		}
		parts.push(values.substr(start));

		return parts.filter((part) -> part.trim() != '');
	}

	static function each(code:String, pattern:EReg, found:Int->Void):Void
	{
		var position:Int = 0;
		while (pattern.matchSub(code, position))
		{
			final match:{pos:Int, len:Int} = pattern.matchedPos();
			position = match.pos + match.len;
			final line:String = code.substring(code.lastIndexOf('\n', match.pos) + 1, match.pos);
			if (!line.ltrim().startsWith('//'))
				found(position);
		}
	}

	static function findFiles(folder:String):Array<String>
	{
		final files:Array<String> = [];
		for (name in FileSystem.readDirectory(folder))
		{
			final path:String = '$folder/$name';
			if (FileSystem.isDirectory(path))
				for (file in findFiles(path))
					files.push(file);
			else if (name.endsWith('.hx'))
				files.push(path);
		}
		files.sort(Reflect.compare);

		return files;
	}

	static function sort<T:{name:String}>(names:Map<String, T>):Array<T>
	{
		final sorted:Array<T> = [for (value in names) value];
		sorted.sort((a, b) -> Reflect.compare(a.name, b.name));

		return sorted;
	}
}
