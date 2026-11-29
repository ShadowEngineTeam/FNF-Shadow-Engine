package mobile.backend;

import flixel.FlxObject;
import flixel.input.touch.FlxTouch;

#if emscripten
@:cppFileCode('#include <emscripten.h>

EM_JS(int, shadow_web_touch_detected, (), {
	var state = Module.shadowTouchState;

	if (!state)
	{
		var device = navigator.maxTouchPoints > 0
			|| "ontouchstart" in window
			|| !!(window.matchMedia && window.matchMedia("(any-pointer: coarse)").matches);

		state = Module.shadowTouchState = { device: device, seen: false };

		window.addEventListener("touchstart", function() { state.seen = true; }, { passive: true, capture: true });
		window.addEventListener("pointerdown", function(event) { if (event.pointerType === "touch") state.seen = true; }, { passive: true, capture: true });
	}

	return (state.device || state.seen) ? 1 : 0;
});')
#end
/**
 * ...
 * @author: Karim Akra
 */
class TouchUtil
{
	/**
	 * Whether touch input or a touch device was detected, so the touch controls should be used.
	 *
	 * Mobile targets always have it. The web build has it on any device with a touch screen,
	 * or as soon as a touch is seen, so a desktop browser without one does not show the controls.
	 */
	public static var detected(get, never):Bool;

	/**
	 * Starts watching for touches on the web build, so one made before the first
	 * touch control is shown is not missed.
	 */
	public static function init():Void
	{
		detect();
	}

	public static var pressed(get, never):Bool;
	public static var justPressed(get, never):Bool;
	public static var justReleased(get, never):Bool;
	public static var released(get, never):Bool;
	public static var touch(get, never):FlxTouch;

	public static function overlaps(object:FlxObject, ?camera:FlxCamera):Bool
	{
		for (touch in FlxG.touches.list)
			if (touch.overlaps(object, camera ?? object.camera))
				return true;

		return false;
	}

	public static function overlapsComplex(object:FlxObject, ?camera:FlxCamera):Bool
	{
		if (camera == null)
			for (camera in object.cameras)
				for (touch in FlxG.touches.list)
					@:privateAccess
					if (object.overlapsPoint(touch.getWorldPosition(camera, object._point), true, camera))
						return true;
					else
						@:privateAccess
						if (object.overlapsPoint(touch.getWorldPosition(camera, object._point), true, camera))
							return true;

		return false;
	}

	@:noCompletion
	private static inline function get_detected():Bool
	{
		return detect();
	}

	private static function detect():Bool
	{
		#if emscripten
		var value:Int = untyped __cpp__('shadow_web_touch_detected()');
		return value != 0;
		#else
		return FlxG.onMobile;
		#end
	}

	@:noCompletion
	private static function get_pressed():Bool
	{
		for (touch in FlxG.touches.list)
			if (touch.pressed)
				return true;

		return false;
	}

	@:noCompletion
	private static function get_justPressed():Bool
	{
		for (touch in FlxG.touches.list)
			if (touch.justPressed)
				return true;

		return false;
	}

	@:noCompletion
	private static function get_justReleased():Bool
	{
		for (touch in FlxG.touches.list)
			if (touch.justReleased)
				return true;

		return false;
	}

	@:noCompletion
	private static function get_released():Bool
	{
		for (touch in FlxG.touches.list)
			if (touch.released)
				return true;

		return false;
	}

	@:noCompletion
	private static function get_touch():FlxTouch
	{
		for (touch in FlxG.touches.list)
			if (touch != null)
				return touch;

		return FlxG.touches.getFirst();
	}
}
