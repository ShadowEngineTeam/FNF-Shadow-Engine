package backend;

import flixel.tweens.FlxTween;

#if FEATURE_HAPTICS
import extension.haptics.Haptic;
#end

/** Device vibration and gamepad rumble. */
class HapticUtil
{
	public static inline final DEFAULT_VIBRATION_PERIOD:Float = 0.1;
	public static inline final MIN_VIBRATION_AMPLITUDE:Float = 0.25;
	public static inline final DEFAULT_VIBRATION_DURATION:Float = 0.1;
	public static inline final DEFAULT_VIBRATION_AMPLITUDE:Float = 0.5;
	public static inline final MAX_VIBRATION_AMPLITUDE:Float = 1;
	public static inline final DEFAULT_VIBRATION_SHARPNESS:Float = 1;

	public static var amplitudeTween:FlxTween;

	public static var hapticsAvailable(get, never):Bool;

	/** Period and duration are seconds. Amplitude and sharpness range from 0 to 1. */
	public static function vibrate(period:Float = DEFAULT_VIBRATION_PERIOD, duration:Float = DEFAULT_VIBRATION_DURATION,
			amplitude:Float = DEFAULT_VIBRATION_AMPLITUDE, sharpness:Float = DEFAULT_VIBRATION_SHARPNESS, type:VibrationType = GAMEPLAY):Void
	{
		if (!isEnabled(type))
			return;

		final amplitudeValue:Float = Math.max(0, Math.min(MAX_VIBRATION_AMPLITUDE, amplitude));
		rumbleGamepads(duration, amplitudeValue, sharpness);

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

	/** Several vibrations after each other. An amplitude of 0 is a pause. */
	public static function vibratePattern(durations:Array<Float>, amplitudes:Array<Float>, ?sharpnesses:Array<Float>, type:VibrationType = GAMEPLAY):Void
	{
		if (!isEnabled(type) || durations.length == 0)
			return;

		sharpnesses ??= [for (_ in durations) DEFAULT_VIBRATION_SHARPNESS];
		rumbleGamepads(durations[0], amplitudes[0], sharpnesses[0]);
		#if FEATURE_HAPTICS
		Haptic.vibratePattern(durations, amplitudes, sharpnesses);
		#end
	}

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

	public static function vibrateByPreset(?vibrationPreset:VibrationPreset):Void
	{
		if (!hapticsAvailable)
			return;

		if (vibrationPreset == null)
			vibrate();
		else
			vibrate(vibrationPreset.period, vibrationPreset.duration, vibrationPreset.amplitude, vibrationPreset.sharpness);
	}

	/** Ramps intensity, then finishes with a stronger pulse. */
	public static function increasingVibrate(startAmplitude:Float, targetAmplitude:Float, tweenDuration:Float = 1):Void
	{
		if (!hapticsAvailable)
			return;

		amplitudeTween?.cancel();
		amplitudeTween = FlxTween.num(startAmplitude, targetAmplitude, tweenDuration, {
			onComplete: (_) -> vibrate(DEFAULT_VIBRATION_PERIOD, DEFAULT_VIBRATION_DURATION, targetAmplitude * 2)
		}, (currentAmplitude:Float) -> vibrate(0, DEFAULT_VIBRATION_DURATION / 10, currentAmplitude));
	}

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

typedef VibrationPreset =
{
	var period:Float;
	var duration:Float;
	var amplitude:Float;
	var sharpness:Float;
}

enum abstract VibrationType(Int) from Int to Int
{
	var GAMEPLAY = 0;

	var MENU = 1;

	var NOTES = 2;
}
