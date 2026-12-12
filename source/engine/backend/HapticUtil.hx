package backend;

import flixel.tweens.FlxTween;

#if FEATURE_HAPTICS
import extension.haptics.Haptic;
#end

#if emscripten
@:cppFileCode('#include <emscripten.h>

EM_JS(int, shadow_web_vibrate, (int on, int off, int cycles), {
	if (typeof navigator.vibrate !== "function")
		return 0;

	// Browsers ignore vibrate() until the page has been interacted with, and complain about every call
	if (navigator.userActivation && !navigator.userActivation.hasBeenActive)
		return 0;

	var pattern = [];

	for (var i = 0; i < cycles; i++)
	{
		pattern.push(on);

		if (off > 0)
			pattern.push(off);
	}

	return navigator.vibrate(pattern) ? 1 : 0;
});')
#end
/**
 * Utility class for extra vibration functions.
 *
 * On the web a phone is vibrated with `navigator.vibrate`, which Chrome and the browsers built on it have on Android.
 * Firefox and Safari have no vibration, and gamepads only rumble in browsers with the Gamepad API's `vibrationActuator`
 * (Chrome, Edge and Safari 16.4 and later, not Firefox).
 */
class HapticUtil
{
	public static inline final DEFAULT_VIBRATION_PERIOD:Float = 0.1;
	public static inline final MIN_VIBRATION_AMPLITUDE:Float = 0.25;
	public static inline final DEFAULT_VIBRATION_DURATION:Float = 0.1;
	public static inline final DEFAULT_VIBRATION_AMPLITUDE:Float = 0.5;
	public static inline final MAX_VIBRATION_AMPLITUDE:Float = 1;
	public static inline final DEFAULT_VIBRATION_SHARPNESS:Float = 1;

	/**
	 * Tween that is used in increasingVibrate function for tweening vibration amplitude.
	 */
	public static var amplitudeTween:FlxTween;

	/**
	 * Indicates if haptics are available.
	 */
	public static var hapticsAvailable(get, never):Bool;

	/**
	 * Triggers vibration.
	 *
	 * @param period The time for one complete vibration in seconds.
	 * @param duration The time taken for a complete cycle in seconds.
	 * @param amplitude The intensity of the vibration (0.0 to 1.0).
	 * @param sharpness Controls the feel of vibration.
	 * @param type Which option turns this vibration on or off.
	 */
	public static function vibrate(period:Float = DEFAULT_VIBRATION_PERIOD, duration:Float = DEFAULT_VIBRATION_DURATION,
			amplitude:Float = DEFAULT_VIBRATION_AMPLITUDE, sharpness:Float = DEFAULT_VIBRATION_SHARPNESS, type:VibrationType = GAMEPLAY):Void
	{
		if (!isEnabled(type))
			return;

		final amplitudeValue:Float = Math.max(0, Math.min(MAX_VIBRATION_AMPLITUDE, amplitude));
		rumbleGamepads(duration, amplitudeValue, sharpness);

		#if emscripten
		vibrateWeb(duration, amplitudeValue);
		#end

		#if FEATURE_HAPTICS

		if (period > 0)
		{
			final durations:Array<Float> = [];
			final amplitudes:Array<Float> = [];
			final sharpnesses:Array<Float> = [];

			final durationPeriod:Float = period / 2;
			for (i in 0...Math.ceil(duration / durationPeriod))
			{
				durations[i] = durationPeriod;
				amplitudes[i] = amplitudeValue;
				sharpnesses[i] = sharpness;
			}

			Haptic.vibratePattern(durations, amplitudes, sharpnesses);
		}
		else
		{
			Haptic.vibrateOneShot(duration, amplitudeValue, sharpness);
		}
		#end
	}

	/**
	 * Rumbles the gamepads while one is being played with, for `duration` seconds. The low frequency motor follows
	 * `amplitude`, and the high frequency one is scaled by `sharpness` too.
	 */
	static function rumbleGamepads(duration:Float, amplitude:Float, sharpness:Float):Void
	{
		if (Controls.instance == null || !Controls.instance.controllerMode || amplitude <= 0)
			return;

		final milliseconds:Int = Math.ceil(duration * 1000);
		final high:Float = amplitude * Math.max(0, Math.min(1, sharpness));
		for (gamepad in FlxG.gamepads.getActiveGamepads())
		{
			if (gamepad.hasRumble())
				gamepad.rumble(amplitude, high, milliseconds);
		}
	}

	#if emscripten
	/**
	 * The shortest a cycle of pulses is, in milliseconds.
	 */
	static inline final WEB_PULSE_CYCLE:Int = 20;

	/**
	 * The shortest time the motor is switched on for, in milliseconds. Shorter than this is hardly felt.
	 */
	static inline final WEB_PULSE_MIN:Int = 5;

	/**
	 * Browsers take at most 99 values in a vibration pattern, so a cycle is on and off at most this many times.
	 */
	static inline final WEB_PULSE_MAX_CYCLES:Int = 49;

	/**
	 * Vibrates the device through the browser, which has no way to vary the strength of a vibration. The
	 * amplitude becomes how much of every short cycle the motor is switched on for instead.
	 */
	static function vibrateWeb(duration:Float, amplitude:Float):Void
	{
		final pulses:{on:Int, off:Int, cycles:Int} = webPulses(duration, amplitude);

		if (pulses.cycles > 0)
			untyped __cpp__('shadow_web_vibrate({0}, {1}, {2})', pulses.on, pulses.off, pulses.cycles);
	}

	/**
	 * Splits a vibration into pulses for the browser.
	 *
	 * @param duration How long to vibrate for, in seconds.
	 * @param amplitude The intensity of the vibration (0.0 to 1.0).
	 * @return How many milliseconds the motor is `on` and `off` in a cycle, and the number of `cycles`, which is 0 for nothing.
	 */
	@:noCompletion
	public static function webPulses(duration:Float, amplitude:Float):{on:Int, off:Int, cycles:Int}
	{
		final total:Int = Math.ceil(duration * 1000);
		final level:Float = Math.max(0, Math.min(1, amplitude));

		if (total <= 0 || level <= 0)
			return {on: 0, off: 0, cycles: 0};

		// Too short to cycle, so it is shortened instead
		if (total <= WEB_PULSE_CYCLE)
			return {on: Std.int(Math.max(Math.min(total, WEB_PULSE_MIN), Math.round(total * level))), off: 0, cycles: 1};

		final cycle:Int = Std.int(Math.max(WEB_PULSE_CYCLE, Math.ceil(total / WEB_PULSE_MAX_CYCLES)));
		final on:Int = Std.int(Math.max(1, Math.round(cycle * level)));

		// Switched on the whole time
		if (on >= cycle)
			return {on: total, off: 0, cycles: 1};

		return {on: on, off: cycle - on, cycles: Math.ceil(total / cycle)};
	}
	#end

	/**
	 * Triggers vibration using a preset.
	 *
	 * @param vibrationPreset Vibration's data.
	 */
	public static function vibrateByPreset(?vibrationPreset:VibrationPreset):Void
	{
		if (!hapticsAvailable)
			return;

		if (vibrationPreset == null)
			vibrate();
		else
			vibrate(vibrationPreset.period, vibrationPreset.duration, vibrationPreset.amplitude, vibrationPreset.sharpness);
	}

	/**
	 * Triggers a queue of small vibrations with increasing amplitude.
	 * When the amplitudeTween is finished, triggers a single strong vibration.
	 * @param startAmplitude Start amplitude value.
	 * @param targetAmplitude Target amplitude value.
	 * @param tweenDuration Duration of the tween.
	 */
	public static function increasingVibrate(startAmplitude:Float, targetAmplitude:Float, tweenDuration:Float = 1):Void
	{
		if (!hapticsAvailable)
			return;

		amplitudeTween?.cancel();
		amplitudeTween = FlxTween.num(startAmplitude, targetAmplitude, tweenDuration, {
			onComplete: (_) -> vibrate(DEFAULT_VIBRATION_PERIOD, DEFAULT_VIBRATION_DURATION, targetAmplitude * 2)
		}, (currentAmplitude:Float) -> vibrate(0, DEFAULT_VIBRATION_DURATION / 10, currentAmplitude));
	}

	/**
	 * Whether vibrations of this type are turned on.
	 */
	public static function isEnabled(type:VibrationType):Bool
	{
		return switch (type)
		{
			case MENU: ClientPrefs.data.menuVibration;
			case NOTES: ClientPrefs.data.noteVibration;
			default: ClientPrefs.data.vibration;
		}
	}

	static function get_hapticsAvailable():Bool
		return isEnabled(GAMEPLAY);
}

/**
 * A typedef containing data needed for vibrate function call.
 */
typedef VibrationPreset =
{
	var period:Float;
	var duration:Float;
	var amplitude:Float;
	var sharpness:Float;
}

/**
 * Which option a vibration belongs to.
 */
enum abstract VibrationType(Int) from Int to Int
{
	/**
	 * Game over and in-game events, like explosions or a passing train.
	 */
	var GAMEPLAY = 0;

	/**
	 * Menus, the pause menu and touch buttons.
	 */
	var MENU = 1;

	/**
	 * Hitting notes.
	 */
	var NOTES = 2;
}
