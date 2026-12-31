import backend.IMusicState;
import backend.scripting.CppiaMain;
import backend.scripting.CppiaScript;
import states.PlayState;

class Main extends CppiaMain
{
	public function new()
	{
		super();
	}

	override public function createScripts(state:IMusicState):Array<CppiaScript>
	{
		return Std.isOfType(state, PlayState) ? [new SongScript()] : [];
	}
}
