package psychlua;

/** The substate of Psych Engine mods, which the scripts of the song control. `ScriptedSubState` has scripts of its own. */
class CustomSubstate extends MusicBeatSubstate
{
	public static var name:String = 'unnamed';
	public static var instance:CustomSubstate;

	public static function implement(funk:FunkinLua)
	{
		funk.set("openCustomSubstate", openCustomSubstate);
		funk.set("closeCustomSubstate", closeCustomSubstate);
		funk.set("insertToCustomSubstate", insertToCustomSubstate);
	}

	public static function openCustomSubstate(name:String, ?pauseGame:Bool = false):Void
	{
		final game:PlayState = PlayState.instance;
		if (pauseGame)
		{
			FlxG.camera.followLerp = 0;
			game.persistentUpdate = false;
			game.persistentDraw = true;
			game.paused = true;
			FlxG.sound.music?.pause();
			game.vocals?.pause();
			game.opponentVocals?.pause();
		}
		Funkin.switchSubState(game, CustomSubstate, [name]);
	}

	public static function closeCustomSubstate():Bool
	{
		if (instance == null)
			return false;
		PlayState.instance.closeSubState();
		return true;
	}

	public static function insertToCustomSubstate(tag:String, ?pos:Int = -1):Bool
	{
		final object:flixel.FlxBasic = instance != null ? LuaUtils.getObjectDirectly(tag) : null;
		if (object == null)
			return false;
		if (pos < 0)
			instance.add(object);
		else
			instance.insert(pos, object);
		return true;
	}

	public function new(name:String)
	{
		CustomSubstate.name = name;
		PlayState.instance.setOnHScript('customSubstateName', name);
		super();
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
	}

	override function create()
	{
		instance = this;
		PlayState.instance.setOnHScript('customSubstate', this);
		PlayState.instance.callOnScripts('onCustomSubstateCreate', [name]);
		super.create();
		PlayState.instance.callOnScripts('onCustomSubstateCreatePost', [name]);
	}

	override function update(elapsed:Float)
	{
		PlayState.instance.callOnScripts('onCustomSubstateUpdate', [name, elapsed]);
		super.update(elapsed);
		PlayState.instance?.callOnScripts('onCustomSubstateUpdatePost', [name, elapsed]);
	}

	override function destroy()
	{
		PlayState.instance?.callOnScripts('onCustomSubstateDestroy', [name]);
		instance = null;
		name = 'unnamed';
		PlayState.instance?.setOnHScript('customSubstate', null);
		PlayState.instance?.setOnHScript('customSubstateName', name);
		super.destroy();
	}
}
