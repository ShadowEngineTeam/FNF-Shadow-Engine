package psychlua;

import lime.system.Clipboard;
import lime.system.PowerState;
import lime.system.Sensor;
import lime.system.SensorType;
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
		funk.set("vibrateRamp", (startAmplitude:Float, targetAmplitude:Float, ?duration:Float = 1) ->
			HapticUtil.increasingVibrate(startAmplitude, targetAmplitude, duration));

		funk.set("getDeviceModel", () -> LimeSystem.deviceModel ?? '');
		funk.set("getPlatformName", () -> LimeSystem.platformName ?? '');
		funk.set("getDeviceFormFactor", () -> LimeSystem.deviceFormFactor.toString());
		funk.set("isChromebook", () -> LimeSystem.isChromebook());
		funk.set("isDeXMode", () -> LimeSystem.isDeXMode());
		funk.set("isGooglePlayOnPC", () -> LimeSystem.isGooglePlayOnPC());
		funk.set("getSystemLanguage", function():String
		{
			final locale:Null<lime.system.Locale> = LimeSystem.getPreferredLocales()[0];
			if (locale == null || locale.language == null)
				return '';
			return locale.country == null || locale.country.length == 0 ? locale.language : '${locale.language}-${locale.country}';
		});

		// What it was comes back with the next state
		funk.set("setScreenTimeout", function(allow:Bool):Void
		{
			if (screenTimeoutBefore == null)
			{
				screenTimeoutBefore = LimeSystem.allowScreenTimeout;
				FlxG.signals.preStateSwitch.addOnce(() ->
				{
					LimeSystem.allowScreenTimeout = screenTimeoutBefore == true;
					screenTimeoutBefore = null;
				});
			}
			LimeSystem.allowScreenTimeout = allow;
		});

		// Without a color the light follows the game again
		funk.set("setGamepadLight", function(?color:String):Bool
		{
			#if FEATURE_GAMEPAD_LED
			backend.GamepadLEDHandler.instance.scriptColor = color == null ? null : CoolUtil.colorFromString(color);
			FlxG.signals.preStateSwitch.addOnce(() -> backend.GamepadLEDHandler.instance.scriptColor = null);
			return true;
			#else
			return false;
			#end
		});

		// Only web pages: a mod must not open files or other apps
		funk.set("openURL", function(url:String):Bool
		{
			if (url == null || !~/^https?:\/\//i.match(url))
				return false;
			CoolUtil.browserLoad(url);
			return true;
		});

		funk.set("getSensorData", function(?type:String = 'accelerometer'):Null<Array<Float>>
			return readSensor(type.toLowerCase().startsWith('gyro') ? SensorType.GYRO : SensorType.ACCEL));

		funk.set("getSystemTheme", function():String
		{
			return switch (LimeSystem.getTheme())
			{
				case LIGHT: 'light';
				case DARK: 'dark';
				default: 'unknown';
			}
		});
		funk.set("getPreferredLanguages", () -> [
			for (locale in LimeSystem.getPreferredLocales())
				locale.country == null || locale.country.length == 0 ? locale.language : '${locale.language}-${locale.country}'
		]);
		funk.set("getPlatformVersion", () -> LimeSystem.platformVersion);
		funk.set("getDeviceVendor", () -> LimeSystem.deviceVendor);

		// Strengths go from 0 to 1, the duration is in milliseconds
		funk.set("gamepadRumble", function(id:Int, low:Float, high:Float, ?duration:Int = 200):Bool
			return FlxG.gamepads.getByID(id)?.rumble(low, high, duration) ?? false);
		funk.set("gamepadRumbleTriggers", function(id:Int, left:Float, right:Float, ?duration:Int = 200):Bool
			return FlxG.gamepads.getByID(id)?.rumbleTriggers(left, right, duration) ?? false);

		funk.set("getClipboard", () -> Clipboard.text ?? '');
		funk.set("setClipboard", (text:String) -> Clipboard.text = text);
	}

	// The sensors a script asked for, with their last reading
	static final sensors:Map<Int, {sensor:Sensor, data:Array<Float>}> = [];

	/** Opens the sensor on the first call. Null if the device has none. */
	static function readSensor(type:SensorType):Null<Array<Float>>
	{
		var entry:Null<{sensor:Sensor, data:Array<Float>}> = sensors.get(type);
		if (entry == null)
		{
			final sensor:Null<Sensor> = Sensor.getSensors(type)[0];
			if (sensor == null || !sensor.open())
				return null;

			final data:Array<Float> = [0, 0, 0];
			sensor.onUpdate.add((x:Float, y:Float, z:Float) ->
			{
				data[0] = x;
				data[1] = y;
				data[2] = z;
			});
			sensors.set(type, entry = {sensor: sensor, data: data});

			FlxG.signals.preStateSwitch.addOnce(() ->
			{
				sensor.onUpdate.removeAll();
				sensor.close();
				sensors.remove(type);
			});
		}
		return entry.data.copy();
	}

	static var screenTimeoutBefore:Null<Bool>;

	static var window(get, never):Window;

	static function get_window():Window
		return FlxG.stage.window;
}
