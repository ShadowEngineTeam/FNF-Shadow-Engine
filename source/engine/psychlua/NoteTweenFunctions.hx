package psychlua;

import objects.StrumNote;
import flixel.tweens.FlxTween;

class NoteTweenFunctions
{
	private static var game(get, never):backend.IMusicState;

	inline private static function get_game()
		return FunkinLua.getCurrentMusicState();

	// Tween shit, but for strums
	public static function implement(funk:FunkinLua)
	{
		funk.set("noteTweenX", function(tag:String, note:Int, value:Dynamic, duration:Float, ease:String)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			LuaUtils.cancelTween(tag);
			if (note < 0)
				note = 0;
			var testicle:StrumNote = PlayState.instance.strumLineNotes.members[note % cast(PlayState.instance.strumLineNotes.length, Int)];

			if (testicle != null)
			{
				game.modchartTweens.set(tag, FlxTween.tween(testicle, {x: value}, duration, {
					ease: LuaUtils.getTweenEaseByString(ease),
					onComplete: function(twn:FlxTween)
					{
						game.callOnLuas('onTweenCompleted', [tag]);
						game.modchartTweens.remove(tag);
					}
				}));
			}
		});
		funk.set("noteTweenY", function(tag:String, note:Int, value:Dynamic, duration:Float, ease:String)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			LuaUtils.cancelTween(tag);
			if (note < 0)
				note = 0;
			var testicle:StrumNote = PlayState.instance.strumLineNotes.members[note % cast(PlayState.instance.strumLineNotes.length, Int)];

			if (testicle != null)
			{
				game.modchartTweens.set(tag, FlxTween.tween(testicle, {y: value}, duration, {
					ease: LuaUtils.getTweenEaseByString(ease),
					onComplete: function(twn:FlxTween)
					{
						game.callOnLuas('onTweenCompleted', [tag]);
						game.modchartTweens.remove(tag);
					}
				}));
			}
		});
		funk.set("noteTweenAngle", function(tag:String, note:Int, value:Dynamic, duration:Float, ease:String)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			LuaUtils.cancelTween(tag);
			if (note < 0)
				note = 0;
			var testicle:StrumNote = PlayState.instance.strumLineNotes.members[note % cast(PlayState.instance.strumLineNotes.length, Int)];

			if (testicle != null)
			{
				game.modchartTweens.set(tag, FlxTween.tween(testicle, {angle: value}, duration, {
					ease: LuaUtils.getTweenEaseByString(ease),
					onComplete: function(twn:FlxTween)
					{
						game.callOnLuas('onTweenCompleted', [tag]);
						game.modchartTweens.remove(tag);
					}
				}));
			}
		});
		funk.set("noteTweenDirection", function(tag:String, note:Int, value:Dynamic, duration:Float, ease:String)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			LuaUtils.cancelTween(tag);
			if (note < 0)
				note = 0;
			var testicle:StrumNote = PlayState.instance.strumLineNotes.members[note % cast(PlayState.instance.strumLineNotes.length, Int)];

			if (testicle != null)
			{
				game.modchartTweens.set(tag, FlxTween.tween(testicle, {direction: value}, duration, {
					ease: LuaUtils.getTweenEaseByString(ease),
					onComplete: function(twn:FlxTween)
					{
						game.callOnLuas('onTweenCompleted', [tag]);
						game.modchartTweens.remove(tag);
					}
				}));
			}
		});
		funk.set("noteTweenAlpha", function(tag:String, note:Int, value:Dynamic, duration:Float, ease:String)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			LuaUtils.cancelTween(tag);
			if (note < 0)
				note = 0;
			var testicle:StrumNote = PlayState.instance.strumLineNotes.members[note % cast(PlayState.instance.strumLineNotes.length, Int)];

			if (testicle != null)
			{
				game.modchartTweens.set(tag, FlxTween.tween(testicle, {alpha: value}, duration, {
					ease: LuaUtils.getTweenEaseByString(ease),
					onComplete: function(twn:FlxTween)
					{
						game.callOnLuas('onTweenCompleted', [tag]);
						game.modchartTweens.remove(tag);
					}
				}));
			}
		});
	}
}
