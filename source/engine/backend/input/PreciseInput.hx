package backend.input;

import flixel.input.gamepad.FlxGamepadInputID;
import flixel.input.keyboard.FlxKey;
import flixel.util.FlxSignal.FlxTypedSignal;
import haxe.Int64;
import lime.system.System;
import lime.ui.Gamepad;
import lime.ui.GamepadAxis;
import lime.ui.GamepadButton;
import lime.ui.KeyCode;
import lime.ui.KeyModifier;
import openfl.events.TouchEvent;
#if !lime_cffi
import openfl.events.KeyboardEvent;
#end

/**
 * Input with the time it happened, in `System.getTimer()` milliseconds, instead of the time the frame got to it.
 * Keys are dispatched as soon as their event arrives; gamepad buttons and touches are still read by frame, and
 * their times are looked up here.
 */
class PreciseInput
{
	/** A key went down, with the time it was pressed. Repeats are not sent. */
	public static final onKeyDown:FlxTypedSignal<FlxKey->Float->Void> = new FlxTypedSignal<FlxKey->Float->Void>();

	/** A key went up, with the time it was released. */
	public static final onKeyUp:FlxTypedSignal<FlxKey->Float->Void> = new FlxTypedSignal<FlxKey->Float->Void>();

	// A press is extrapolated from the song position by at most this much, in case a timestamp is off
	static inline final MAX_EXTRAPOLATION:Float = 250;

	// lime's GamepadButton, in order, as flixel names them
	static final BUTTON_IDS:Array<FlxGamepadInputID> = [
		A, B, X, Y, BACK, GUIDE, START, LEFT_STICK_CLICK, RIGHT_STICK_CLICK, LEFT_SHOULDER, RIGHT_SHOULDER, DPAD_UP, DPAD_DOWN, DPAD_LEFT, DPAD_RIGHT
	];

	static var initialized:Bool = false;

	static var songStamp:Float = 0;
	static var songStampPosition:Float = Math.NaN;

	static var frameTime:Float = 0;
	static var lastFrameTime:Float = 0;

	static final gamepadDownTimes:Map<Int, Float> = [];
	static var lastGamepadDownTime:Float = Math.NaN;

	static final touchBeginTimes:Map<Int, Float> = [];

	public static function init():Void
	{
		if (initialized)
			return;
		initialized = true;

		#if lime_cffi
		FlxG.stage.window.onKeyDownPrecise.add(onLimeKeyDown);
		FlxG.stage.window.onKeyUpPrecise.add(onLimeKeyUp);
		#else
		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, (event:KeyboardEvent) -> dispatchKeyDown(event.keyCode, now()));
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, (event:KeyboardEvent) -> onKeyUp.dispatch(event.keyCode, now()));
		#end

		for (gamepad in Gamepad.devices)
			addGamepad(gamepad);
		Gamepad.onConnect.add(addGamepad);

		FlxG.stage.addEventListener(TouchEvent.TOUCH_BEGIN, onTouchBegin);

		FlxG.signals.preUpdate.add(() ->
		{
			lastFrameTime = frameTime;
			frameTime = now();
		});
	}

	public static inline function now():Float
		return System.getTimer();

	/**
	 * Call whenever the song position is set, so presses after it can be judged by how long after it they happened.
	 */
	public static function stampSong():Void
	{
		songStamp = now();
		songStampPosition = Conductor.songPosition;
	}

	/**
	 * The song position at `time`, worked out from the last stamped position. Falls back to the current position
	 * when `time` is unknown or the position was set without a stamp.
	 */
	public static function songTimeAt(time:Null<Float>, playbackRate:Float = 1):Float
	{
		if (time == null || Math.isNaN(time) || songStampPosition != Conductor.songPosition)
			return Conductor.songPosition;

		return Conductor.songPosition + FlxMath.bound(time - songStamp, -MAX_EXTRAPOLATION, MAX_EXTRAPOLATION) * playbackRate;
	}

	/**
	 * When one of `ids` went down on a gamepad since the last frame, or NaN.
	 */
	public static function gamepadPressTime(ids:Array<FlxGamepadInputID>):Float
	{
		var time:Float = Math.NaN;
		if (ids != null)
			for (id in ids)
			{
				final t:Null<Float> = gamepadDownTimes.get(id);
				if (t != null && t > lastFrameTime && (Math.isNaN(time) || t > time))
					time = t;
			}

		// The pad may name its buttons differently from flixel; then the latest press is the best guess
		if (Math.isNaN(time) && lastGamepadDownTime > lastFrameTime)
			time = lastGamepadDownTime;

		return time;
	}

	/**
	 * When the touch with this ID began, or NaN.
	 */
	public static function touchBeginTime(touchPointID:Int):Float
	{
		final time:Null<Float> = touchBeginTimes.get(touchPointID);
		return time != null ? time : Math.NaN;
	}

	static inline function nanosToMillis(nanos:Int64):Float
	{
		var low:Float = nanos.low;
		if (low < 0)
			low += 4294967296.0;
		return (nanos.high * 4294967296.0 + low) / 1e6;
	}

	// A timestamp of 0 means the platform has none
	static inline function eventTime(nanos:Int64):Float
		return nanos == 0 ? now() : nanosToMillis(nanos);

	#if lime_cffi
	static function onLimeKeyDown(keyCode:KeyCode, modifier:KeyModifier, timestamp:Int64):Void
		dispatchKeyDown(@:privateAccess openfl.ui.Keyboard.__convertKeyCode(keyCode), eventTime(timestamp));

	static function onLimeKeyUp(keyCode:KeyCode, modifier:KeyModifier, timestamp:Int64):Void
		onKeyUp.dispatch(@:privateAccess openfl.ui.Keyboard.__convertKeyCode(keyCode), eventTime(timestamp));
	#end

	static function dispatchKeyDown(key:FlxKey, time:Float):Void
	{
		// flixel has seen the key by now, and only the first press of a held key is just pressed
		@:privateAccess if (!FlxG.keys._keyListMap.exists(key))
			return;
		if (FlxG.keys.checkStatus(key, JUST_PRESSED))
			onKeyDown.dispatch(key, time);
	}

	static function addGamepad(gamepad:Gamepad):Void
	{
		gamepad.onButtonDownPrecise.add((button:GamepadButton, timestamp:Int64) ->
		{
			final time:Float = eventTime(timestamp);
			final index:Int = button;
			if (index >= 0 && index < BUTTON_IDS.length)
				gamepadDownTimes.set(BUTTON_IDS[index], time);
			lastGamepadDownTime = time;
		});

		final axes:Array<Float> = [for (_ in 0...6) 0];
		gamepad.onAxisMovePrecise.add((axis:GamepadAxis, value:Float, timestamp:Int64) ->
		{
			final index:Int = axis;
			if (index < 0 || index >= axes.length)
				return;

			final threshold:Float = FlxG.gamepads.globalDeadZone != null ? FlxG.gamepads.globalDeadZone : 0.15;
			final last:Float = axes[index];
			axes[index] = value;

			final time:Float = eventTime(timestamp);
			inline function crossed(id:FlxGamepadInputID, was:Bool, is:Bool):Void
			{
				if (is && !was)
				{
					gamepadDownTimes.set(id, time);
					lastGamepadDownTime = time;
				}
			}

			switch (axis)
			{
				case LEFT_X:
					crossed(LEFT_STICK_DIGITAL_LEFT, last < -threshold, value < -threshold);
					crossed(LEFT_STICK_DIGITAL_RIGHT, last > threshold, value > threshold);
				case LEFT_Y:
					crossed(LEFT_STICK_DIGITAL_UP, last < -threshold, value < -threshold);
					crossed(LEFT_STICK_DIGITAL_DOWN, last > threshold, value > threshold);
				case RIGHT_X:
					crossed(RIGHT_STICK_DIGITAL_LEFT, last < -threshold, value < -threshold);
					crossed(RIGHT_STICK_DIGITAL_RIGHT, last > threshold, value > threshold);
				case RIGHT_Y:
					crossed(RIGHT_STICK_DIGITAL_UP, last < -threshold, value < -threshold);
					crossed(RIGHT_STICK_DIGITAL_DOWN, last > threshold, value > threshold);
				case TRIGGER_LEFT:
					crossed(LEFT_TRIGGER, last > threshold, value > threshold);
				case TRIGGER_RIGHT:
					crossed(RIGHT_TRIGGER, last > threshold, value > threshold);
				default:
			}
		});
	}

	static function onTouchBegin(event:TouchEvent):Void
		touchBeginTimes.set(event.touchPointID, eventTime(event.timestamp));
}
