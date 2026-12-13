package shaders;

class ShaderSourceFiles
{
	static final fragmentSuffixes:Array<String> = ['.frag', '.frag.glsl', '.glsl.frag', '.fs', '.fsh'];
	static final vertexSuffixes:Array<String> = ['.vert', '.vert.glsl', '.glsl.vert', '.vs', '.vsh'];

	public static function getName(file:String):Null<String>
	{
		final lower:String = file.toLowerCase();
		var suffixLength:Int = 0;
		for (suffix in fragmentSuffixes)
			if (suffix.length > suffixLength && lower.endsWith(suffix))
				suffixLength = suffix.length;

		for (suffix in vertexSuffixes)
			if (suffix.length > suffixLength && lower.endsWith(suffix))
				suffixLength = suffix.length;

		return suffixLength == 0 ? null : file.substr(0, file.length - suffixLength);
	}

	public static function normalizeName(name:String):String
	{
		name = name.replace('\\', '/');
		if (name.startsWith('shaders/'))
			name = name.substr('shaders/'.length);
		return getName(name) ?? name;
	}

	public static function read(basePath:String):ShaderFiles
	{
		return {
			fragment: readStage(basePath, fragmentSuffixes),
			vertex: readStage(basePath, vertexSuffixes)
		};
	}

	static function readStage(basePath:String, suffixes:Array<String>):Null<String>
	{
		final path:Null<String> = findStage(basePath, suffixes);
		return path == null ? null : File.getContent(path);
	}

	public static function findAssetPath(key:String, vertex:Bool, ?library:String):String
	{
		final basePath:String = 'shaders/' + normalizeName(key);
		final suffixes:Array<String> = vertex ? vertexSuffixes : fragmentSuffixes;
		final path:Null<String> = findStage(basePath, suffixes, path -> Paths.getPath(path, TEXT, library));
		return path ?? Paths.getPath(basePath + suffixes[0], TEXT, library);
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
