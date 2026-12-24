import backend.scripting.CppiaScript;

class SongScript extends CppiaScript
{
	override public function onSongStart():Void
	{
		trace('The song started!');
	}

	override public function onBeatHit():Void
	{
		trace('Beat: $curBeat');
	}
}
