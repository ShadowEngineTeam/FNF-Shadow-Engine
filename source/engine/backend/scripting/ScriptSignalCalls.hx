package backend.scripting;

import backend.IMusicState;
import flixel.FlxG;
import lime.ui.Gesture;

class ScriptSignalCalls
{
	public static var initialized:Bool = false;

	public static function init()
	{
		if (initialized)
			return;
		initialized = true;

		for (name => event in [
			"onGestureStart" => Gesture.onStart,
			"onGestureMove" => Gesture.onMove,
			"onGestureEnd" => Gesture.onEnd,
			"onGestureCancel" => Gesture.onCancel
		])
			event.add(gesture -> dispatch(name, [
				Std.string(gesture.type).toLowerCase(),
				gesture.x,
				gesture.y,
				gesture.magnification,
				gesture.rotation,
				gesture.panTranslationX,
				gesture.panTranslationY
			]));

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

		// States call these on their own scripts, but not while a substate pauses them
		var step:Int = 0;
		FlxG.signals.preUpdate.add(function()
		{
			if (GlobalScript.hasScripts)
				GlobalScript.call("onUpdate", [FlxG.elapsed]);
		});
		FlxG.signals.postUpdate.add(function()
		{
			if (!GlobalScript.hasScripts)
				return;

			final newStep:Int = Math.floor(Conductor.getPlaybackStep());
			if (newStep != step)
			{
				final newBeat:Bool = Math.floor(newStep / 4) != Math.floor(step / 4);
				step = newStep;
				GlobalScript.set("curStep", step);
				GlobalScript.set("curBeat", Math.floor(step / 4));
				if (step > 0)
				{
					GlobalScript.call("onStepHit");
					if (newBeat)
						GlobalScript.call("onBeatHit");
				}
			}
			GlobalScript.call("onUpdatePost", [FlxG.elapsed]);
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
