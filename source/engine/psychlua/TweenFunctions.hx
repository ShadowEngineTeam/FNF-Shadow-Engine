package psychlua;

import flixel.FlxObject;
import flixel.effects.FlxFlicker;
import flixel.tweens.FlxTween;
import flixel.util.FlxAxes;
import flixel.util.FlxTimer;
import flixel.util.FlxColor;
import psychlua.LuaUtils.LuaTweenOptions;

class TweenFunctions
{
	private static var game(get, never):backend.IMusicState;

	inline private static function get_game()
		return FunkinLua.getCurrentMusicState();

	public static function implement(funk:FunkinLua)
	{
		// gay ass tweens
		funk.set("startTween", function(tag:String, vars:String, values:Any = null, duration:Float, options:Any = null)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			var penisExam:Dynamic = LuaUtils.tweenPrepare(tag, vars);
			if (penisExam != null)
			{
				if (values != null)
				{
					var myOptions:LuaTweenOptions = LuaUtils.getLuaTween(options);
					game.modchartTweens.set(tag, FlxTween.tween(penisExam, values, duration, {
						type: myOptions.type,
						ease: myOptions.ease,
						startDelay: myOptions.startDelay,
						loopDelay: myOptions.loopDelay,

						onUpdate: function(twn:FlxTween)
						{
							if (myOptions.onUpdate != null)
								game.callOnLuas(myOptions.onUpdate, [tag, vars]);
						},
						onStart: function(twn:FlxTween)
						{
							if (myOptions.onStart != null)
								game.callOnLuas(myOptions.onStart, [tag, vars]);
						},
						onComplete: function(twn:FlxTween)
						{
							if (myOptions.onComplete != null)
								game.callOnLuas(myOptions.onComplete, [tag, vars]);
							if (twn.type == FlxTweenType.ONESHOT || twn.type == FlxTweenType.BACKWARD)
								game.modchartTweens.remove(tag);
						}
					}));
				}
				else
				{
					FunkinLua.luaTrace('startTween: No values on 2nd argument!', false, false, FlxColor.RED);
				}
			}
			else
			{
				FunkinLua.luaTrace('startTween: Couldnt find object: ' + vars, false, false, FlxColor.RED);
			}
		});

		funk.set("doTweenX", function(tag:String, vars:String, value:Dynamic, duration:Float, ease:String)
		{
			oldTweenFunction(tag, vars, {x: value}, duration, ease, 'doTweenX');
		});
		funk.set("doTweenY", function(tag:String, vars:String, value:Dynamic, duration:Float, ease:String)
		{
			oldTweenFunction(tag, vars, {y: value}, duration, ease, 'doTweenY');
		});
		funk.set("doTweenAngle", function(tag:String, vars:String, value:Dynamic, duration:Float, ease:String)
		{
			oldTweenFunction(tag, vars, {angle: value}, duration, ease, 'doTweenAngle');
		});
		funk.set("doTweenAlpha", function(tag:String, vars:String, value:Dynamic, duration:Float, ease:String)
		{
			oldTweenFunction(tag, vars, {alpha: value}, duration, ease, 'doTweenAlpha');
		});
		funk.set("doTweenZoom", function(tag:String, vars:String, value:Dynamic, duration:Float, ease:String)
		{
			oldTweenFunction(tag, vars, {zoom: value}, duration, ease, 'doTweenZoom');
		});
		funk.set("doTweenColor", function(tag:String, vars:String, targetColor:String, duration:Float, ease:String)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			var penisExam:Dynamic = LuaUtils.tweenPrepare(tag, vars);
			if (penisExam != null)
			{
				var curColor:FlxColor = penisExam.color;
				curColor.alphaFloat = penisExam.alpha;
				game.modchartTweens.set(tag, FlxTween.color(penisExam, duration, curColor, CoolUtil.colorFromString(targetColor), {
					ease: LuaUtils.getTweenEaseByString(ease),
					onComplete: function(twn:FlxTween)
					{
						game.modchartTweens.remove(tag);
						game.callOnLuas('onTweenCompleted', [tag, vars]);
					}
				}));
			}
			else
			{
				FunkinLua.luaTrace('doTweenColor: Couldnt find object: ' + vars, false, false, FlxColor.RED);
			}
		});

		funk.set("doTweenCircle", function(tag:String, vars:String, centerX:Float, centerY:Float, radius:Float, ?angle:Float = 0,
				?clockwise:Bool = true, ?duration:Float = 1, ?ease:String = 'linear')
			return motionTween(tag, vars, 'doTweenCircle',
				(target, options) -> FlxTween.circularMotion(target, centerX, centerY, radius, angle, clockwise, duration, true, options), ease));
		// `points` is x1, y1, x2, y2 and so on. A curved path takes a start, then a control point and an end for each curve
		funk.set("doTweenPath", function(tag:String, vars:String, points:Array<Float>, ?duration:Float = 1, ?ease:String = 'linear', ?curved:Bool = false)
		{
			final count:Int = Std.int(points.length / 2);
			if (curved ? (count < 3 || count % 2 == 0) : count < 2)
			{
				FunkinLua.luaTrace('doTweenPath: Wrong number of points: ' + count, false, false, FlxColor.RED);
				return false;
			}
			return motionTween(tag, vars, 'doTweenPath',
				(target, options) -> curved ? FlxTween.quadPath(target, LuaUtils.points(points), duration, true, options)
					: FlxTween.linearPath(target, LuaUtils.points(points), duration, true, options), ease);
		});
		funk.set("doTweenShake", function(tag:String, vars:String, ?intensity:Float = 0.05, ?duration:Float = 1, ?axes:String = 'xy')
			return motionTween(tag, vars, 'doTweenShake',
				(target, options) -> FlxTween.shake(cast target, intensity, duration, FlxAxes.fromString(axes), options), 'linear'));
		funk.set("flickerObject", function(obj:String, ?duration:Float = 1, ?interval:Float = 0.04, ?endVisible:Bool = true):Bool
		{
			final target:FlxObject = LuaUtils.getObjectDirectly(obj);
			if (target != null)
				FlxFlicker.flicker(target, duration, interval, endVisible);
			return target != null;
		});
		funk.set("stopFlicker", function(obj:String):Bool
		{
			final target:FlxObject = LuaUtils.getObjectDirectly(obj);
			if (target != null)
				FlxFlicker.stopFlickering(target);
			return target != null;
		});

		funk.set("cancelTween", LuaUtils.cancelTween);
		funk.set("runTimer", function(tag:String, time:Float = 1, loops:Int = 1)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			LuaUtils.cancelTimer(tag);
			game.modchartTimers.set(tag, new FlxTimer().start(time, function(tmr:FlxTimer)
			{
				if (tmr.finished)
				{
					game.modchartTimers.remove(tag);
				}
				final args:Array<Dynamic> = [tag, tmr.loops, tmr.loopsLeft];
				game.callOnLuas('onTimerCompleted', args);
				// trace('Timer Completed: ' + tag);
			}, loops));
		});
		funk.set("cancelTimer", LuaUtils.cancelTimer);
	}

	static function motionTween(tag:String, vars:String, funcName:String, start:(FlxObject, TweenOptions) -> FlxTween, ease:String):Bool
	{
		final target:FlxObject = LuaUtils.tweenPrepare(tag, vars);
		if (target == null)
		{
			FunkinLua.luaTrace('$funcName: Couldnt find object: $vars', false, false, FlxColor.RED);
			return false;
		}
		final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
		game.modchartTweens.set(tag, start(target, {
			ease: LuaUtils.getTweenEaseByString(ease),
			onComplete: function(twn:FlxTween)
			{
				game.modchartTweens.remove(tag);
				game.callOnLuas('onTweenCompleted', [tag, vars]);
			}
		}));
		return true;
	}

	static function oldTweenFunction(tag:String, vars:String, tweenValue:Any, duration:Float, ease:String, funcName:String)
	{
		var target:Dynamic = LuaUtils.tweenPrepare(tag, vars);
		if (target != null)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			game.modchartTweens.set(tag, FlxTween.tween(target, tweenValue, duration, {
				ease: LuaUtils.getTweenEaseByString(ease),
				onComplete: function(twn:FlxTween)
				{
					game.modchartTweens.remove(tag);
					game.callOnLuas('onTweenCompleted', [tag, vars]);
				}
			}));
		}
		else
		{
			FunkinLua.luaTrace('$funcName: Couldnt find object: $vars', false, false, FlxColor.RED);
		}
	}
}
