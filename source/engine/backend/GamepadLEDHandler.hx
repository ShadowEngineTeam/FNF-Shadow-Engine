package backend;

#if FEATURE_GAMEPAD_LED
import flixel.input.gamepad.FlxGamepad;
import flixel.util.FlxColor;

/**
 * Fades the LED of the last used gamepad towards a color.
 *
 * From FunkinCrew/Funkin's `preview/public-playtest`.
 */
class GamepadLEDHandler
{
	static var current:FlxColor = FlxColor.WHITE;
	static var target:FlxColor = FlxColor.WHITE;
	static var initialized:Bool = false;

	public static function setColor(color:FlxColor, instant:Bool = false):Void
	{
		if (!initialized)
		{
			initialized = true;
			FlxG.signals.postUpdate.add(update);
		}

		target = color;

		if (instant)
			apply(color);
	}

	static function update():Void
	{
		if (current == target)
			return;

		final next:FlxColor = FlxColor.interpolate(current, target, Math.min(1, FlxG.elapsed * 12));

		// Rounding can stop the fade a step short of the target
		apply(next == current ? target : next);
	}

	static function apply(color:FlxColor):Void
	{
		current = color;

		final gamepad:Null<FlxGamepad> = FlxG.gamepads.lastActive;
		if (gamepad != null)
			gamepad.setLED(color);
	}
}
#end
