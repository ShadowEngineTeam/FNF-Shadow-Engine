package backend;

class EaseUtil
{
	/** Approach the target with a fraction of the initial distance left after duration seconds. */
	public static function smoothLerpPrecision(base:Float, target:Float, elapsed:Float, duration:Float, precision:Float = 0.01):Float
	{
		if (elapsed == 0 || base == target)
			return base;
		if (duration <= 0)
			return target;
		return FlxMath.lerp(target, base, Math.pow(precision, elapsed / duration));
	}

	public static inline function stepped(steps:Int):Float->Float
	{
		return function(t:Float):Float
		{
			return Math.floor(t * steps) / steps;
		}
	}
}
