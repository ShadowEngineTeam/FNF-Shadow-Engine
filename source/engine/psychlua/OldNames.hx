package psychlua;

/** Finds what scripts made for older Psych Engine versions ask for, which moved since then. */
class OldNames
{
	// Classes had no package before 0.7
	static final PACKAGES:Array<String> = ['backend', 'states', 'objects', 'substates', 'cutscenes', 'psychlua', 'shaders', 'options', 'states.editors'];

	/** The class with this name, or the one that has it as its last part if there is none. */
	public static function findClass(name:String):Class<Dynamic>
	{
		final found:Class<Dynamic> = Type.resolveClass(#if FEATURE_HSCRIPT hscript.Interp.getTypedef(name) #else name #end);
		if (found != null || name == null)
			return found;

		final shortName:String = name.substr(name.lastIndexOf('.') + 1);
		for (pack in PACKAGES)
		{
			final moved:Class<Dynamic> = Type.resolveClass('$pack.$shortName');
			if (moved != null)
				return moved;
		}
		return shortName == 'Boyfriend' ? objects.Character : null;
	}
}

/** `camFollowPos` was an object the camera is locked to, so its position is the middle of the screen. */
class CamFollowPos
{
	public var x(get, set):Float;
	public var y(get, set):Float;

	public function new() {}

	public function setPosition(x:Float = 0, y:Float = 0):Void
	{
		this.x = x;
		this.y = y;
	}

	function get_x():Float
		return FlxG.camera.scroll.x + FlxG.width / 2;

	function set_x(value:Float):Float
	{
		FlxG.camera.scroll.x = value - FlxG.width / 2;
		return value;
	}

	function get_y():Float
		return FlxG.camera.scroll.y + FlxG.height / 2;

	function set_y(value:Float):Float
	{
		FlxG.camera.scroll.y = value - FlxG.height / 2;
		return value;
	}
}
