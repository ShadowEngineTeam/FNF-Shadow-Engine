package mobile.backend;

#if FEATURE_MOBILE_CONTROLS
#if emscripten
@:cppFileCode('#include <emscripten.h>

EM_JS(int, shadow_web_touch_device, (), {
	var state = Module.shadowTouchState;

	if (!state)
	{
		var coarse = !!(window.matchMedia && window.matchMedia("(pointer: coarse)").matches);
		var tabletMac = navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1;
		var mobileAgent = /Android|iPhone|iPad|iPod|Mobile/i.test(navigator.userAgent);

		state = Module.shadowTouchState = { device: coarse || tabletMac || mobileAgent, seen: false };

		window.addEventListener("touchstart", function() { state.seen = true; }, { passive: true, capture: true });
	}

	return (state.device || state.seen) ? 1 : 0;
});')
#end
/**
 * Tells whether the touch controls should be used.
 *
 * Mobile targets always use them, the web build uses them on a phone or tablet,
 * or as soon as a touch is seen on any other device.
 */
class MobileDevice
{
	/**
	 * `FlxG.onMobile` on the mobile targets, detected while running on the web build.
	 */
	public static var onMobile(get, never):Bool;

	/**
	 * Starts watching for touches on the web build, so one made before the first
	 * touch control is shown is not missed.
	 */
	public static function init():Void
	{
		detect();
	}

	@:noCompletion
	static inline function get_onMobile():Bool
	{
		return detect();
	}

	static function detect():Bool
	{
		#if emscripten
		var value:Int = untyped __cpp__('shadow_web_touch_device()');
		return value != 0;
		#else
		return FlxG.onMobile;
		#end
	}
}
#end
