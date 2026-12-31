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
	/**
	 * The code of files that others use the functions of.
	 */
	static final helpers:Map<String, String> = [];

	/**
	 * The file of each class in HScript.
	 */
	static final classes:Map<String, String> = [];

	public static function toJson():String
	{
		final lua:Map<String, ScriptName> = [];
		final hscript:Map<String, ScriptName> = [];
		final callbacks:Map<String, ScriptCallback> = [];

		final files:Array<String> = [for (folder in ScriptTypes.engine.sources) for (file in findFiles(folder)) file];
		for (file in files)
			if (file.endsWith('/LuaUtils.hx') || file.endsWith('/PlayState.hx'))
				helpers.set(file.split('/').pop(), File.getContent(file));

		for (file in files)
		{
			final code:String = File.getContent(file);
			switch (file.split('/').pop())
			{
				case 'SScript.hx':
					findClasses(code, hscript);
				// Codename Engine
				case 'Script.hx':
					findMap(code, hscript);
				// V-Slice
				case 'PolymodHandler.hx':
					findImports(code, hscript);
				case 'IScriptedClass.hx':
					findMethods(code, callbacks);
				case 'FunkinLua.hx':
					// Older ones have HScript in there too
					findNames(code, ~/\bvariables\.set\(['"](\w+)['"]( \+ i)?,\s*/, hscript, false);
					findNames(code, ~/(?<!variables\.)\b(?:set\(|addLocalCallback\(|Lua_helper\.add_callback\(lua, )['"](\w+)['"]( \+ i)?,\s*/, lua, false);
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

		final names:Array<String> = ScriptTypes.getNames();
		final short:Dynamic = {};
		for (name => path in classes)
		{
			final target:Null<String> = ScriptTypes.resolve(path);
			if (target != null)
				Reflect.setField(short, name, target);
		}
		final types:Dynamic = {};
		for (path => info in ScriptTypes.collectAll(names))
			Reflect.setField(types, path, info);
		final aliases:Dynamic = {};
		for (name in names)
		{
			final target:Null<String> = ScriptTypes.resolve(name);
			if (target != null && target != name && Reflect.hasField(types, target))
				Reflect.setField(aliases, name, target);
		}

		final states:Array<String> = names.filter((name) -> ~/(State|Substate|SubState|Menu)$/.match(name) && ScriptTypes.isOwn(name));
		// The one that most scripts are for
		final game:Null<String> = Lambda.find(states, (name) -> ~/(^|\.)PlayState$/.match(name));

		return Json.stringify({
			engine: ScriptTypes.engine.name,
			// The others have LuaJIT, with more in its libraries
			isLuau: names.contains('hxluau.Lua'),
			lua: sort(lua),
			hscript: sort(hscript),
			callbacks: sort(callbacks),
			classes: short,
			states: game == null ? states : [game].concat(states.filter((name) -> name != game)),
			types: types,
			aliases: aliases,
			names: names
		});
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

	/**
	 * Like `"FlxG" => flixel.FlxG` in what every script starts with.
	 */
	static function findMap(code:String, names:Map<String, ScriptName>):Void
	{
		final start:Int = code.indexOf('function buildDefaultVariables') >= 0 ? code.indexOf('function buildDefaultVariables') : code.indexOf('function getDefaultVariables');
		if (start < 0)
			return;

		final entry:EReg = ~/["'](\w+)["'] *=> *(?:[\w.]+\(["'])?((?:\w+\.)*[A-Z]\w*)?/;
		final list:String = ScriptTypes.getInside(code, code.indexOf('[', code.indexOf('return', start)));
		each(list, entry, (_) ->
		{
			names.set(entry.matched(1), {name: entry.matched(1)});
			if (entry.matched(2) != null)
				classes.set(entry.matched(1), entry.matched(2));
		});
	}

	/**
	 * What V-Slice imports in every script.
	 */
	static function findImports(code:String, names:Map<String, ScriptName>):Void
	{
		final list:EReg = ~/DEFAULT_IMPORTS[^=]*= *\[([^\]]*)\]/;
		if (!list.match(code))
			return;

		for (path in list.matched(1).split(','))
		{
			final name:String = path.trim().split('.').pop();
			names.set(name, {name: name});
			classes.set(name, path.trim());
		}
	}

	/**
	 * What V-Slice calls in the classes of scripts.
	 */
	static function findMethods(code:String, callbacks:Map<String, ScriptCallback>):Void
	{
		final method:EReg = ~/\bfunction (on[A-Z]\w*)\(([^)]*)\)/;
		each(code, method, (_) -> callbacks.set(method.matched(1), {name: method.matched(1), hscript: method.matched(2)}));
	}

	static function findCallbacks(code:String, callbacks:Map<String, ScriptCallback>):Void
	{
		final call:EReg = ~/\b(callOnScripts|callOnLuas|callOnHScript|call|callOne|dispatch|gameAndChars(?:Call|Event)|event|callScriptOnNote)\(['"]([a-z]\w+)['"](, *(\[|\w+))?/;
		each(code, call, (end) ->
		{
			final name:String = call.matched(2);
			final callback:ScriptCallback = ScriptTypes.or(callbacks[name], {name: name});
			callbacks.set(name, callback);

			var args:String = '';
			if (call.matched(4) == '[')
				args = ScriptTypes.getInside(code, end - 1);
			else if (call.matched(4) != null)
			{
				// Made right before the call
				final start:Int = code.lastIndexOf('${call.matched(4)}:Array<Dynamic> = [', end);
				if (start >= 0)
					args = ScriptTypes.getInside(code, code.indexOf('[', start));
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

		// Like `for (name => event in ["onA" => a, "onB" => b]) event.add(... dispatch(name, [...]))`
		final loop:EReg = ~/for \(name => \w+ in \[([^\]]+)\]\)[^;]*?\bdispatch\(name, *\[/;
		each(code, loop, (end) ->
		{
			final args:String = [for (value in split(ScriptTypes.getInside(code, end - 1))) toName(value)].join(', ');
			final names:EReg = ~/['"](\w+)['"] *=>/;
			each(loop.matched(1), names, (_) -> callbacks.set(names.matched(1), {name: names.matched(1), lua: args, hscript: args}));
		});
	}

	/**
	 * Like `noteData` for `Math.abs(note.noteData)`.
	 */
	static function toName(value:String):String
	{
		if (value.contains('.indexOf('))
			return 'index';

		value = value.replace('.toLowerCase()', '');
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
		final reference:EReg = ~/^(?:(LuaUtils|PlayState\.instance)\.)?([a-z]\w*)\)/;
		if (reference.match(value))
		{
			final owner:String = reference.matched(1) == null ? code : ScriptTypes.or(helpers[value.startsWith('LuaUtils') ? 'LuaUtils.hx' : 'PlayState.hx'], '');
			final method:Int = owner.indexOf('function ${reference.matched(2)}(');

			return method < 0 ? null : clean(ScriptTypes.getInside(owner, owner.indexOf('(', method)));
		}
		if (~/^function *\(/.match(value))
			return clean(ScriptTypes.getInside(code, code.indexOf('(', start)));
		if (value.startsWith('('))
		{
			final args:String = ScriptTypes.getInside(code, start);
			if (code.substr(start + args.length + 2, 4).ltrim().startsWith('->'))
				return clean(args);
		}

		return null;
	}

	static function clean(args:String):String
	{
		return ~/\s+/g.replace(args, ' ').trim();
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
