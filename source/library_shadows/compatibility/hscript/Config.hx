package hscript;

class Config {
	// Runs support for custom classes in these
	public static final ALLOWED_CUSTOM_CLASSES = [
		"flixel",
		"openfl",
		"animate",
		"haxe",
		#if FEATURE_VIDEOS
		"hxffmpeg.flixel",
		#end
		"backend",
		"cutscenes",
		"debug",
		"mobile",
		"objects",
		"options",
		"psychlua",
		"shaders",
		"states",
		"substates",
	];

	// Runs support for abstract support in these
	public static final ALLOWED_ABSTRACT_AND_ENUM = [
		"flixel",
		"openfl",
		"lime",
		"hxffmpeg",
		"haxe",
		"animate",
		"backend",
		"cutscenes",
		"debug",
		"mobile",
		"objects",
		"options",
		"psychlua",
		"shaders",
		"states",
		"substates",
	];

	// Incase any of your files fail
	// These are the module names
	public static final DISALLOW_CUSTOM_CLASSES = [

	];

	// Incase any of your files fail
	// These are the module names
	public static final DISALLOW_ABSTRACT_AND_ENUM = [

	];

	// Incase any of your files fail
	// These are the module names
	@:unreflective
	public static final IMPORT_BLACKLIST:Array<String> = [

	];
}