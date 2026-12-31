package backend.scripting;

#if FEATURE_CPPIA
/**
 * The `Main` class of every CPPIA mod has to extend this. It's created when the mod loads and stays until it's unloaded.
 *
 * ```haxe
 * class Main extends CppiaMain
 * {
 * 	public function new()
 * 	{
 * 		super([states.MainMenuState => mymod.MainMenuState]);
 * 	}
 *
 * 	override public function createScripts(state:IMusicState):Array<CppiaScript>
 * 	{
 * 		return Std.isOfType(state, PlayState) ? [new MySongScript()] : [];
 * 	}
 * }
 * ```
 */
class CppiaMain
{
	/**
	 * The last one that was made, to clean up after a mod whose `new` stopped halfway with an error.
	 */
	@:allow(backend.scripting.CppiaMod)
	static var last:Null<CppiaMain> = null;

	/**
	 * The states and substates of the engine to replace, with the ones of the mod to use for them.
	 * Haxe can't have classes as the type of the keys, but they have to be.
	 */
	public final redirects:Map<{}, Class<FlxState>>;

	public function new(?redirects:Map<{}, Class<FlxState>>)
	{
		this.redirects = redirects ?? new Map<{}, Class<FlxState>>();
		last = this;
	}

	/**
	 * Called when a state or substate of the engine is being made, to decide which scripts run on it.
	 * @return New scripts for this state
	 */
	public function createScripts(state:IMusicState):Array<CppiaScript>
	{
		return [];
	}

	/**
	 * Called before the mod is unloaded, to remove what it added to the engine.
	 */
	public function onDestroy():Void
	{
	}
}
#end
