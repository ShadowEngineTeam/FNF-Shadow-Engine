package backend;

#if FEATURE_GAMEPAD_LED
import flixel.input.gamepad.FlxGamepad;
import flixel.util.FlxColor;

/**
 * Fades the LED of the last used gamepad towards a color.
 *
 * Only gamepads with an RGB LED are touched. On the web Lime requests WebHID permission
 * through a browser button for supported controllers.
 *
 * Based on `funkin.gamepad.GamepadLEDHandler`.
 */
class GamepadLEDHandler
{
	/**
	 * A singleton instance of `GamepadLEDHandler`.
	 */
	public static var instance(get, never):GamepadLEDHandler;

	static var _instance:GamepadLEDHandler = null;

	static function get_instance():GamepadLEDHandler
	{
		if (_instance == null)
			_instance = new GamepadLEDHandler();

		return _instance;
	}

	/**
	 * Target gamepad that is used for LED changes.
	 */
	public var primaryGamepad(get, never):Null<FlxGamepad>;

	function get_primaryGamepad():Null<FlxGamepad>
		return FlxG.gamepads.lastActive;

	/**
	 * Current color that is set for the gamepad's LED.
	 */
	public var currentLEDColor(get, set):FlxColor;

	var _currentLEDColor:FlxColor = FlxColor.BLACK;

	/**
	 * The gamepad that the current color was last sent to, so a different one gets it too.
	 */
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

	/**
	 * Target color that should be set for the gamepad's LED.
	 */
	public var targetLEDColor:FlxColor = FlxColor.WHITE;

	public function new()
	{
		FlxG.signals.postUpdate.add(updateLED);
	}

	/**
	 * Fades the LED towards `targetColor`, or sets it right away if `instant` is true.
	 */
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

		// A gamepad that was picked up after the color changed has to be given it as well
		if (gamepad != _appliedGamepad)
			currentLEDColor = _currentLEDColor;

		if (_currentLEDColor == targetLEDColor)
			return;

		final next:FlxColor = FlxColor.interpolate(_currentLEDColor, targetLEDColor, Math.min(1, FlxG.elapsed * 12));

		// Rounding can stop the fade a step short of the target
		currentLEDColor = next == _currentLEDColor ? targetLEDColor : next;
	}
}
#end
