package backend;

#if FEATURE_GAMEPAD_LED
import flixel.input.gamepad.FlxGamepad;
import flixel.util.FlxColor;

// Based on funkin.gamepad.GamepadLEDHandler.
class GamepadLEDHandler
{
	public static var instance(get, never):GamepadLEDHandler;

	static var _instance:GamepadLEDHandler = null;

	static function get_instance():GamepadLEDHandler
	{
		if (_instance == null)
			_instance = new GamepadLEDHandler();

		return _instance;
	}

	public var primaryGamepad(get, never):Null<FlxGamepad>;

	function get_primaryGamepad():Null<FlxGamepad>
		return FlxG.gamepads.lastActive;

	public var currentLEDColor(get, set):FlxColor;

	var _currentLEDColor:FlxColor = FlxColor.BLACK;

	var _appliedGamepad:Null<FlxGamepad>;

	function get_currentLEDColor():FlxColor
		return _currentLEDColor;

	function set_currentLEDColor(color:FlxColor):FlxColor
	{
		final gamepad:Null<FlxGamepad> = primaryGamepad;

		if (gamepad != null && gamepad.hasRGBLED())
			gamepad.setLED(color);

		_appliedGamepad = gamepad;

		return _currentLEDColor = color;
	}

	public var targetLEDColor:FlxColor = FlxColor.WHITE;

	/** Takes the place of `targetLEDColor` while a script holds the light. */
	public var scriptColor:Null<FlxColor>;

	public function new()
	{
		FlxG.signals.postUpdate.add(updateLED);
	}

	public function setLEDColor(targetColor:FlxColor, instant:Bool = false):Void
	{
		targetLEDColor = targetColor;

		if (instant)
			currentLEDColor = targetColor;
	}

	public function updateLED():Void
	{
		final gamepad:Null<FlxGamepad> = primaryGamepad;

		if (gamepad == null)
			return;

		if (gamepad != _appliedGamepad)
			currentLEDColor = _currentLEDColor;

		final target:FlxColor = scriptColor ?? targetLEDColor;
		if (_currentLEDColor == target)
			return;

		final next:FlxColor = FlxColor.interpolate(_currentLEDColor, target, Math.min(1, FlxG.elapsed * 12));

		// Rounding can stop the fade a step short of the target
		currentLEDColor = next == _currentLEDColor ? target : next;
	}
}
#end
