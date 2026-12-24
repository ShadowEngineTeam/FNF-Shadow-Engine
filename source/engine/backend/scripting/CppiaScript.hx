package backend.scripting;

#if FEATURE_CPPIA
import backend.BaseStage.Countdown;
import flixel.FlxBasic;
import objects.Note;

/**
 * A script of a CPPIA mod, extend it and override the events you need. It works like an HScript file.
 *
 * The mod's `Main` makes the ones that run on a state or substate, and they last as long as that does.
 * Use `onCreate` to add things instead of `new`, the state isn't known before it.
 *
 * Events that return a `ScriptResult` can return `Stop` to prevent what was about to happen.
 * Events that aren't listed here, like the ones other scripts make up, work too by adding a function with their name.
 */
class CppiaScript
{
	/**
	 * The state or substate the script runs on.
	 */
	public var state(default, null):IMusicState;

	/**
	 * The song being played, or null outside of songs.
	 */
	public var game(get, never):PlayState;

	public var curStep(get, never):Int;
	public var curBeat(get, never):Int;
	public var curSection(get, never):Int;
	public var curDecStep(get, never):Float;
	public var curDecBeat(get, never):Float;

	var mod:CppiaMod;

	/**
	 * The events the mod has a function for, null for the ones it doesn't.
	 */
	final events:Map<String, Dynamic> = new Map<String, Dynamic>();

	/**
	 * Set after an error or when it's destroyed, the script doesn't get any more events.
	 */
	var stopped:Bool = false;

	public function new()
	{
	}

	public function add(object:FlxBasic):FlxBasic
	{
		return state.stateInstance.add(object);
	}

	public function insert(position:Int, object:FlxBasic):FlxBasic
	{
		return state.stateInstance.insert(position, object);
	}

	public function remove(object:FlxBasic, splice:Bool = false):FlxBasic
	{
		return state.stateInstance.remove(object, splice);
	}

	// States

	/** The state is being made, the characters and the notes of a song are not there yet. */
	public function onCreate():Void
	{
	}

	/** Everything in the state was made. */
	public function onCreatePost():Void
	{
	}

	public function onDestroy():Void
	{
	}

	public function onUpdate(elapsed:Float):Void
	{
	}

	public function onUpdatePost(elapsed:Float):Void
	{
	}

	public function onStepHit():Void
	{
	}

	public function onBeatHit():Void
	{
	}

	public function onSectionHit():Void
	{
	}

	public function onOpenSubState():Void
	{
	}

	public function onCloseSubState():Void
	{
	}

	public function onStateSwitchPre():Void
	{
	}

	public function onDrawPre():Void
	{
	}

	public function onDrawPost():Void
	{
	}

	public function onFocusGained():Void
	{
	}

	public function onFocusLost():Void
	{
	}

	public function onGameResized(width:Int, height:Int):Void
	{
	}

	// Menus

	public function onStartIntro():Void
	{
	}

	public function onSkipIntro():Void
	{
	}

	public function onChangeSelection():Void
	{
	}

	public function onChangeDifficulty():Void
	{
	}

	public function onChangeWeek():Void
	{
	}

	public function onSelectWeek():Void
	{
	}

	// Songs

	public function onStartCountdown():ScriptResult
	{
		return Continue;
	}

	public function onCountdownStarted():Void
	{
	}

	public function onCountdownTick(count:Countdown, number:Int):Void
	{
	}

	public function onSongStart():Void
	{
	}

	public function onEndSong():ScriptResult
	{
		return Continue;
	}

	public function onPause():ScriptResult
	{
		return Continue;
	}

	public function onGameOver():ScriptResult
	{
		return Continue;
	}

	public function onGameOverStart():Void
	{
	}

	public function onGameOverMusicStart():Void
	{
	}

	public function onGameOverConfirm(retry:Bool):Void
	{
	}

	/** The camera moved to `dad`, `boyfriend` or `gf`. */
	public function onMoveCamera(character:String):Void
	{
	}

	public function onDialogueStart():Void
	{
	}

	public function onNextDialogue(line:Int):Void
	{
	}

	public function onSkipDialogue(line:Int):Void
	{
	}

	public function onDialogueEnd():Void
	{
	}

	// Notes and keys

	public function onSpawnNote(note:Note):Void
	{
	}

	public function goodNoteHitPre(note:Note):Void
	{
	}

	public function goodNoteHit(note:Note):Void
	{
	}

	public function opponentNoteHitPre(note:Note):Void
	{
	}

	public function opponentNoteHit(note:Note):Void
	{
	}

	public function noteMiss(note:Note):Void
	{
	}

	public function noteMissPress(direction:Int):Void
	{
	}

	public function onGhostTap(key:Int):Void
	{
	}

	public function onKeyPressPre(key:Int):ScriptResult
	{
		return Continue;
	}

	public function onKeyPress(key:Int):Void
	{
	}

	public function onKeyReleasePre(key:Int):ScriptResult
	{
		return Continue;
	}

	public function onKeyRelease(key:Int):Void
	{
	}

	public function onButtonPressPre(button:Int):Void
	{
	}

	public function onButtonPress(button:Int):Void
	{
	}

	public function onButtonReleasePre(button:Int):Void
	{
	}

	public function onButtonRelease(button:Int):Void
	{
	}

	public function preUpdateScore():ScriptResult
	{
		return Continue;
	}

	public function onUpdateScore():Void
	{
	}

	public function onRecalculateRating():ScriptResult
	{
		return Continue;
	}

	// Chart events

	public function onEventPushed(name:String, value1:String, value2:String, strumTime:Float):Void
	{
	}

	public function onEvent(name:String, value1:String, value2:String, strumTime:Float):Void
	{
	}

	/** How many milliseconds earlier the event should happen. */
	public function eventEarlyTrigger(name:String, value1:String, value2:String, strumTime:Float):Float
	{
		return 0;
	}

	@:allow(backend.scripting.CppiaMods)
	function start(mod:CppiaMod, state:IMusicState):Void
	{
		this.mod = mod;
		this.state = state;
		mod.scripts.push(this);
	}

	/**
	 * Called when the state closes or the mod is unloaded. The script can clean up with `onDestroy`, even after an error.
	 */
	@:allow(backend.scripting.CppiaMod)
	@:allow(backend.scripting.ScriptManager)
	function destroy():Void
	{
		if (!mod.scripts.remove(this))
			return;

		stopped = false;
		call('onDestroy', []);
		stopped = true;
	}

	/**
	 * Calls an event if the mod has a function for it.
	 */
	@:allow(backend.scripting.ScriptManager)
	function call(event:String, args:Array<Dynamic>):Dynamic
	{
		if (stopped)
			return null;

		if (!events.exists(event))
		{
			final func:Dynamic = Reflect.field(this, event);
			events.set(event, CppiaMods.isModFunction(func) ? func : null);
		}

		final func:Dynamic = events.get(event);
		if (func == null)
			return null;

		try
		{
			final result:Dynamic = Reflect.callMethod(this, func, args);

			// Void functions of mods give back their object here
			return result == this ? null : result;
		}
		catch (e:Dynamic)
		{
			stopped = true;
			showError('ERROR (${mod.name}: ${Type.getClassName(Type.getClass(this))}.$event) - $e${haxe.CallStack.toString(haxe.CallStack.exceptionStack())}');

			return null;
		}
	}

	function showError(message:String):Void
	{
		#if (FEATURE_LUA || FEATURE_HSCRIPT)
		state.addTextToDebug(message, FlxColor.RED);
		#else
		trace(message);
		#end
	}

	function get_game():PlayState
	{
		return PlayState.instance;
	}

	function get_curStep():Int
	{
		return @:privateAccess state.curStep;
	}

	function get_curBeat():Int
	{
		return @:privateAccess state.curBeat;
	}

	function get_curSection():Int
	{
		return @:privateAccess state.curSection;
	}

	function get_curDecStep():Float
	{
		return @:privateAccess state.curDecStep;
	}

	function get_curDecBeat():Float
	{
		return @:privateAccess state.curDecBeat;
	}
}
#end
