package psychlua;

import lime.system.Clipboard;
import lime.system.PowerState;
import lime.system.System as LimeSystem;
import lime.ui.Window;

/** The window and the device. */
class SystemFunctions
{
	public static function implement(funk:FunkinLua)
	{
		funk.set("setWindowTitle", (title:String) -> window.title = title);
		funk.set("getWindowTitle", () -> window.title);
		funk.set("setWindowPosition", (x:Int, y:Int) -> window.move(x, y));
		funk.set("getWindowX", () -> window.x);
		funk.set("getWindowY", () -> window.y);
		funk.set("setWindowSize", (width:Int, height:Int) -> window.resize(width, height));
		funk.set("getWindowWidth", () -> window.width);
		funk.set("getWindowHeight", () -> window.height);
		funk.set("setWindowFullscreen", (fullscreen:Bool) -> FlxG.fullscreen = fullscreen);
		funk.set("isWindowFullscreen", () -> FlxG.fullscreen);
		funk.set("setWindowBorderless", (borderless:Bool) -> window.borderless = borderless);
		funk.set("getScreenResolutionX", () -> Std.int(window.display?.bounds.width ?? 0));
		funk.set("getScreenResolutionY", () -> Std.int(window.display?.bounds.height ?? 0));

		funk.set("vibrate", (?duration:Float = 0.1, ?amplitude:Float = 0.5, ?sharpness:Float = 1, ?period:Float = 0) ->
			HapticUtil.vibrate(period, duration, amplitude, sharpness));
		funk.set("vibratePattern", (durations:Array<Float>, amplitudes:Array<Float>, ?sharpnesses:Array<Float>) ->
			HapticUtil.vibratePattern(durations, amplitudes, sharpnesses));

		funk.set("getBatteryPercent", () -> LimeSystem.getPowerInfo()?.percent ?? -1);
		funk.set("isCharging", function():Bool
		{
			final state:Null<PowerState> = LimeSystem.getPowerInfo()?.state;
			return state == PowerState.CHARGING || state == PowerState.CHARGED;
		});
		funk.set("getClipboard", () -> Clipboard.text ?? '');
		funk.set("setClipboard", (text:String) -> Clipboard.text = text);
	}

	static var window(get, never):Window;

	static function get_window():Window
		return FlxG.stage.window;
}
