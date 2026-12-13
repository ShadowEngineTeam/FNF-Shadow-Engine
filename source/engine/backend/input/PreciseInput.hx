package backend.input;

import flixel.input.FlxPointer;
import flixel.input.gamepad.FlxGamepad;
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

/**
 * Keys, gamepad buttons and touches, sent the moment their native event arrives instead of when the next frame
 * reads them, with the time they happened in `System.getTimer()` milliseconds.
 */
class PreciseInput
{
	/** A key went down. Repeats are not sent. */
	public static final onKeyDown:FlxTypedSignal<FlxKey->Float->Void> = new FlxTypedSignal<FlxKey->Float->Void>();

	/** A key went up. */
	public static final onKeyUp:FlxTypedSignal<FlxKey->Float->Void> = new FlxTypedSignal<FlxKey->Float->Void>();

	/** A gamepad button went down, or a trigger or stick went past the dead zone, named as flixel names it. */
	public static final onGamepadDown:FlxTypedSignal<FlxGamepadInputID->Float->Void> = new FlxTypedSignal<FlxGamepadInputID->Float->Void>();

	/** A gamepad button went up, or a trigger or stick came back inside the dead zone. */
	public static final onGamepadUp:FlxTypedSignal<FlxGamepadInputID->Float->Void> = new FlxTypedSignal<FlxGamepadInputID->Float->Void>();

	/** A touch began. The pointer is at the touch only while the signal is dispatched. */
	public static final onTouchDown:FlxTypedSignal<Int->FlxPointer->Float->Void> = new FlxTypedSignal<Int->FlxPointer->Float->Void>();

	/** A touch ended. */
	public static final onTouchUp:FlxTypedSignal<Int->Float->Void> = new FlxTypedSignal<Int->Float->Void>();

	// A press is extrapolated from the song position by at most this much, in case a timestamp is off
	static inline final MAX_EXTRAPOLATION:Float = 250;

	// flixel reads a GameInput device as its 6 axes, then its 15 buttons
	static inline final GAMEINPUT_AXES:Int = 6;
	static inline final GAMEINPUT_BUTTONS:Int = 15;

	// lime's GamepadButton, in order, as flixel's default mapping names them
	static final BUTTON_IDS:Array<FlxGamepadInputID> = [
		A, B, X, Y, BACK, GUIDE, START, LEFT_STICK_CLICK, RIGHT_STICK_CLICK, LEFT_SHOULDER, RIGHT_SHOULDER, DPAD_UP, DPAD_DOWN, DPAD_LEFT, DPAD_RIGHT
	];

	static var initialized:Bool = false;

	static var songStamp:Float = 0;
	static var songStampPosition:Float = Math.NaN;

	#if !FLX_TOUCH
	static final touchPointer:FlxPointer = new FlxPointer();
	static final touchPoint:openfl.geom.Point = new openfl.geom.Point();
	#end

	public static function init():Void
	{
		if (initialized)
			return;
		initialized = true;

		FlxG.stage.window.onKeyDownPrecise.add(onLimeKeyDown);
		FlxG.stage.window.onKeyUpPrecise.add(onLimeKeyUp);

		for (gamepad in Gamepad.devices)
			addGamepad(gamepad);
		Gamepad.onConnect.add(addGamepad);

		// OpenFL sends these from inside Lime's touch callbacks.
		FlxG.stage.addEventListener(TouchEvent.TOUCH_BEGIN, onTouchBegin);
		FlxG.stage.addEventListener(TouchEvent.TOUCH_END, onTouchEnd);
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

	static inline function nanosToMillis(nanos:Int64):Float
	{
		var low:Float = nanos.low;
		if (low < 0)
			low += 4294967296.0;
		return (nanos.high * 4294967296.0 + low) / 1e6;
	}

	// A timestamp of 0 means the platform has none
	public static inline function eventTime(nanos:Int64):Float
		return nanos == 0 ? now() : nanosToMillis(nanos);

	static function onLimeKeyDown(keyCode:KeyCode, modifier:KeyModifier, timestamp:Int64):Void
		dispatchKeyDown(@:privateAccess openfl.ui.Keyboard.__convertKeyCode(keyCode), eventTime(timestamp));

	static function onLimeKeyUp(keyCode:KeyCode, modifier:KeyModifier, timestamp:Int64):Void
		onKeyUp.dispatch(@:privateAccess openfl.ui.Keyboard.__convertKeyCode(keyCode), eventTime(timestamp));

	static function dispatchKeyDown(key:FlxKey, time:Float):Void
	{
		// flixel has seen the key by now, and only the first press of a held key is just pressed
		@:privateAccess if (!FlxG.keys._keyListMap.exists(key))
			return;
		if (FlxG.keys.checkStatus(key, JUST_PRESSED))
			onKeyDown.dispatch(key, time);
	}

	static function getFlxGamepad(gamepad:Gamepad):Null<FlxGamepad>
	{
		#if FLX_GAMEINPUT_API
		for (flxGamepad in FlxG.gamepads.getActiveGamepads())
			@:privateAccess if (flxGamepad._device != null && flxGamepad._device.getLimeGamepad() == gamepad)
				return flxGamepad;
		#end
		return null;
	}

	// The button as flixel names it for this pad, so a Switch or PlayStation layout lands where flixel puts it
	static function getButtonID(gamepad:Gamepad, button:Int):FlxGamepadInputID
	{
		if (button < 0 || button >= GAMEINPUT_BUTTONS)
			return NONE;

		final flxGamepad:Null<FlxGamepad> = getFlxGamepad(gamepad);
		if (flxGamepad != null && flxGamepad.mapping != null)
			return flxGamepad.mapping.getID(GAMEINPUT_AXES + button);

		return BUTTON_IDS[button];
	}

	static function addGamepad(gamepad:Gamepad):Void
	{
		gamepad.onButtonDownPrecise.add((button:GamepadButton, timestamp:Int64) ->
		{
			final id:FlxGamepadInputID = getButtonID(gamepad, button);
			if (id != NONE)
				onGamepadDown.dispatch(id, eventTime(timestamp));
		});
		gamepad.onButtonUpPrecise.add((button:GamepadButton, timestamp:Int64) ->
		{
			final id:FlxGamepadInputID = getButtonID(gamepad, button);
			if (id != NONE)
				onGamepadUp.dispatch(id, eventTime(timestamp));
		});

		final axes:Array<Float> = [for (_ in 0...GAMEINPUT_AXES) 0];
		gamepad.onAxisMovePrecise.add((axis:GamepadAxis, value:Float, timestamp:Int64) ->
		{
			final index:Int = axis;
			if (index < 0 || index >= axes.length)
				return;

			final last:Float = axes[index];
			axes[index] = value;

			final flxGamepad:Null<FlxGamepad> = getFlxGamepad(gamepad);
			final deadZone:Float = flxGamepad != null ? flxGamepad.deadZone : 0.15;
			final time:Float = eventTime(timestamp);
			inline function cross(id:FlxGamepadInputID, was:Bool, is:Bool):Void
			{
				if (is && !was)
					onGamepadDown.dispatch(id, time);
				else if (was && !is)
					onGamepadUp.dispatch(id, time);
			}

			switch (axis)
			{
				case LEFT_X:
					cross(LEFT_STICK_DIGITAL_LEFT, last < -deadZone, value < -deadZone);
					cross(LEFT_STICK_DIGITAL_RIGHT, last > deadZone, value > deadZone);
				case LEFT_Y:
					cross(LEFT_STICK_DIGITAL_UP, last < -deadZone, value < -deadZone);
					cross(LEFT_STICK_DIGITAL_DOWN, last > deadZone, value > deadZone);
				case RIGHT_X:
					cross(RIGHT_STICK_DIGITAL_LEFT, last < -deadZone, value < -deadZone);
					cross(RIGHT_STICK_DIGITAL_RIGHT, last > deadZone, value > deadZone);
				case RIGHT_Y:
					cross(RIGHT_STICK_DIGITAL_UP, last < -deadZone, value < -deadZone);
					cross(RIGHT_STICK_DIGITAL_DOWN, last > deadZone, value > deadZone);
				default:
					final id:FlxGamepadInputID = flxGamepad != null && flxGamepad.mapping != null ? flxGamepad.mapping.getID(index) : (axis == TRIGGER_LEFT ? LEFT_TRIGGER : RIGHT_TRIGGER);
					cross(id, last > deadZone, value > deadZone);
			}
		});
	}

	static function onTouchBegin(event:TouchEvent):Void
	{
		#if FLX_TOUCH
		// FlxTouchManager registers before InitState and has already converted stage coordinates.
		final touch:Null<flixel.input.touch.FlxTouch> = FlxG.touches.getByID(event.touchPointID);
		if (touch != null)
			onTouchDown.dispatch(event.touchPointID, touch, eventTime(event.timestamp));
		#else
		touchPoint.setTo(Std.int(event.stageX), Std.int(event.stageY));
		final local:openfl.geom.Point = FlxG.game.globalToLocal(touchPoint);
		touchPointer.setRawPositionUnsafe(local.x, local.y);
		onTouchDown.dispatch(event.touchPointID, touchPointer, eventTime(event.timestamp));
		#end
	}

	static function onTouchEnd(event:TouchEvent):Void
		onTouchUp.dispatch(event.touchPointID, eventTime(event.timestamp));
}
