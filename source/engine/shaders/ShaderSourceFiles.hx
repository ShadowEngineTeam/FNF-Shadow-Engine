package shaders;

import openfl.display.HLSLShaderSource;

class ShaderSourceFiles
{
	static final fragmentSuffixes:Array<String> = ['.frag', '.frag.glsl', '.glsl.frag', '.fs', '.fsh', '.frag.hlsl', '.ps.hlsl', '.hlsl'];
	static final vertexSuffixes:Array<String> = ['.vert', '.vert.glsl', '.glsl.vert', '.vs', '.vsh', '.vert.hlsl', '.vs.hlsl'];

	public static function getName(file:String):Null<String>
	{
		final suffix:Null<String> = getSuffix(file);
		return suffix == null ? null : file.substr(0, file.length - suffix.length);
	}

	static function getSuffix(file:String):Null<String>
	{
		final lower:String = file.toLowerCase();
		var match:Null<String> = null;
		for (suffix in fragmentSuffixes)
			if ((match == null || suffix.length > match.length) && lower.endsWith(suffix))
				match = suffix;

		for (suffix in vertexSuffixes)
			if ((match == null || suffix.length > match.length) && lower.endsWith(suffix))
				match = suffix;

		return match;
	}

	public static function normalizeName(name:String):String
	{
		name = normalizePath(name);
		return getName(name) ?? name;
	}

	public static function normalizePath(path:String):String
	{
		path = path.replace('\\', '/');
		return path.startsWith('shaders/') ? path.substr('shaders/'.length) : path;
	}

	public static function read(basePath:String, ?requestedFile:String):ShaderFiles
	{
		final suffix:Null<String> = requestedFile == null ? null : getSuffix(requestedFile);
		return {
			fragment: readStage(basePath, false, suffix),
			vertex: readStage(basePath, true, suffix)
		};
	}

	static function readStage(basePath:String, vertex:Bool, suffix:Null<String>):Null<String>
	{
		final suffixes:Array<String> = vertex ? vertexSuffixes : fragmentSuffixes;
		final path:Null<String> = findStage(basePath, prioritizeSuffix(suffixes, suffix));
		return path == null ? null : readSource(path, vertex);
	}

	public static function readSource(path:String, vertex:Bool):String
	{
		final source:String = File.getContent(path);
		if (!path.toLowerCase().endsWith('.hlsl'))
			return source;

		try
		{
			return vertex ? HLSLShaderSource.vertex(source) : HLSLShaderSource.fragment(source);
		}
		catch (e:haxe.Exception)
		{
			throw new haxe.Exception('$path: ${e.message}');
		}
	}

	public static function findAssetPath(key:String, vertex:Bool, ?library:String):String
	{
		final basePath:String = 'shaders/' + normalizeName(key);
		final suffixes:Array<String> = vertex ? vertexSuffixes : fragmentSuffixes;
		final path:Null<String> = findStage(basePath, prioritizeSuffix(suffixes, getSuffix(key)), path -> Paths.getPath(path, TEXT, library));
		return path ?? Paths.getPath(basePath + suffixes[0], TEXT, library);
	}

	static function prioritizeSuffix(suffixes:Array<String>, suffix:Null<String>):Array<String>
	{
		if (suffix == null || !suffixes.contains(suffix) || suffixes[0] == suffix)
			return suffixes;
		return [suffix].concat([for (candidate in suffixes) if (candidate != suffix) candidate]);
	}

	static function findStage(basePath:String, suffixes:Array<String>, ?resolve:String->String):Null<String>
	{
		for (suffix in suffixes)
		{
			var path:String = basePath + suffix;
			if (resolve != null)
				path = resolve(path);
			if (FileSystem.exists(path) && !FileSystem.isDirectory(path))
				return path;
		}
		return null;
	}
}

typedef ShaderFiles =
{
	var fragment:Null<String>;
	var vertex:Null<String>;
}
