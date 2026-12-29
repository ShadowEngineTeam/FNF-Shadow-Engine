package psychlua;

/** Finds what scripts made for older Psych Engine versions ask for, which moved since then. */
class OldNames
{
	// Classes had no package before 0.7
	static final PACKAGES:Array<String> = ['backend', 'states', 'objects', 'substates', 'cutscenes', 'psychlua', 'shaders', 'options', 'states.editors'];

	static final SETTINGS:Array<String> = Type.getInstanceFields(backend.ClientPrefs.SaveVariables);

	/** The class with this name, or the one that has it as its last part if there is none. */
	public static function findClass(name:String):Class<Dynamic>
	{
		final found:Class<Dynamic> = Type.resolveClass(name);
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

	/** Settings were static variables of ClientPrefs before 0.7, and are in its `data` now. */
	public static function settingPath(myClass:Class<Dynamic>, variable:String):String
	{
		if (myClass != ClientPrefs)
			return variable;

		final name:String = switch (variable)
		{
			case 'globalAntialiasing': 'antialiasing';
			case 'cursing' | 'violence': 'naughtyness';
			default: variable;
		}
		return SETTINGS.contains(name) ? 'data.$name' : variable;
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
