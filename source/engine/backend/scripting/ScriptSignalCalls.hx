package backend.scripting;

import backend.IMusicState;
import flixel.FlxG;

class ScriptSignalCalls
{
	public static var initialized:Bool = false;

	public static function init()
	{
		if (initialized)
			return;
		initialized = true;

		FlxG.signals.focusGained.add(function()
		{
			dispatch("onFocusGained");
		});
		FlxG.signals.focusLost.add(function()
		{
			dispatch("onFocusLost");
		});
		FlxG.signals.gameResized.add(function(w:Int, h:Int)
		{
			dispatch("onGameResized", [w, h]);
		});
		FlxG.signals.postDraw.add(function()
		{
			dispatch("onDrawPost");
		});
		FlxG.signals.postStateSwitch.add(function()
		{
			dispatch("onStateSwitchPost");
		});
		FlxG.signals.preDraw.add(function()
		{
			dispatch("onDrawPre");
		});
		FlxG.signals.preStateCreate.add(function(state:flixel.FlxState)
		{
			if (Std.isOfType(state, IMusicState))
			{
				final musicState:IMusicState = cast state;
				musicState.callOnScripts("onStateCreatePre", [state]);
				GlobalScript.call("onStateCreatePre", [state]);
			}
		});
		FlxG.signals.preStateSwitch.add(function()
		{
			dispatch("onStateSwitchPre");
		});
	}

	static function dispatch(funcToCall:String, args:Array<Dynamic> = null)
	{
		if (args == null)
			args = [];

		final curState:FlxState = FlxG.state;
		if (curState != null && (Std.isOfType(curState, MusicBeatState) || Std.isOfType(curState, MusicBeatSubstate)))
		{
			final musicState:IMusicState = cast(curState, IMusicState);
			if (musicState != null)
				musicState.callOnScripts(funcToCall, args);

			final subState:FlxSubState = curState.subState;
			if (subState != null && Std.isOfType(subState, MusicBeatSubstate))
			{
				final musicSubState:IMusicState = cast(subState, IMusicState);
				if (musicSubState != null)
					musicSubState.callOnScripts(funcToCall, args);
			}
		}
		GlobalScript.call(funcToCall, args);
	}
}
