package backend.scripting;

#if (FEATURE_CPPIA && desktop)
import flixel.addons.transition.FlxTransitionableState;

/**
 * Loads the CPPIA mods again when one of their files changes, like after a build in Shadow Code, and restarts the current state with the new code.
 */
class CppiaHotReload
{
	/**
	 * How often to look for changes, in milliseconds.
	 */
	static final CHECK_INTERVAL:Int = 500;

	static var lastCheck:Float = 0;

	public static function start():Void
	{
		FlxG.signals.postUpdate.add(update);
	}

	static function update():Void
	{
		if (FlxG.game.ticks - lastCheck < CHECK_INTERVAL)
			return;

		lastCheck = FlxG.game.ticks;
		if (canRestart(FlxG.state) && CppiaMods.haveFilesChanged())
			reload();
	}

	/**
	 * The editors and the mods menu could have something that isn't saved yet, and loading can't be interrupted. The mods wait until these are left.
	 */
	@:access(flixel.FlxGame)
	static function canRestart(state:FlxState):Bool
	{
		if (FlxG.game._nextState != null || state is states.InitState || state is states.LoadingState || state is states.ModsMenuState)
			return false;

		return state is states.editors.MasterEditorMenu || !Type.getClassName(Type.getClass(state)).startsWith('states.editors.');
	}

	static function reload():Void
	{
		final request:ModsStateRedirect.StateRequest = ModsStateRedirect.getRequest(FlxG.state);
		// Only the name, the class of a mod is a different one once the mod is loaded again
		final className:String = Type.getClassName(request.state);
		final engineClass:Null<Class<FlxState>> = CppiaMods.getClass(className) == null ? request.state : null;

		var loaded:Bool = false;
		FlxTransitionableState.skipNextTransOut = true;
		FlxG.switchState(() ->
		{
			// Flixel calls this once the old state is destroyed, so nothing uses the old code anymore.
			// It's called again when the state is reset, and then there's nothing to load
			if (!loaded)
			{
				loaded = true;
				trace('The files of a CPPIA mod changed, loading the mods again.');
				CppiaMods.load(true);
				// The images could have changed too
				Paths.clearStoredMemory();
				Paths.clearUnusedMemory();
			}

			final newClass:Null<Class<FlxState>> = engineClass ?? cast CppiaMods.getClass(className);

			// The mod might not have this state anymore
			return newClass == null ? ModsStateRedirect.redirectState(states.MainMenuState, []) : ModsStateRedirect.redirectState(newClass, request.arguments);
		});
	}
}
#end
