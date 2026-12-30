package backend.audio;

import funkin.vis.dsp.SpectralAnalyzer;
import lime.media.AudioManager;
import lime.media.AudioSource;

/** How loud a sound is right now, from its low to its high frequencies. Follows the volume of the game, and the one set for it outside of the game. */
@:access(flixel.sound.FlxSound)
class SoundLevels
{
	/** Which sound, asked every time as the music can be replaced. */
	public var getSound:Void->FlxSound;

	/** From 0 to 1 each. All 0 while nothing can be heard. */
	public final levels:Array<Float>;

	var analyzer:SpectralAnalyzer;
	var source:AudioSource;

	public function new(count:Int, ?getSound:Void->FlxSound)
	{
		this.getSound = getSound ?? () -> FlxG.sound.music;
		levels = [for (_ in 0...count) 0];
	}

	public function update():Array<Float>
	{
		final sound:FlxSound = getSound();
		final current:AudioSource = sound?.playing == true ? sound._source : null;
		if (current != null && current != source)
		{
			analyzer?.dispose();
			analyzer = current.buffer != null ? new SpectralAnalyzer(current, levels.length, 0.1, 40) : null;
			source = current;
		}

		// The analyzer does not know about the volume
		final volume:Float = FlxG.sound.muted ? 0 : FlxG.sound.logToLinear(FlxG.sound.volume) * getAppVolume();
		final bars = current != null ? analyzer?.getLevels() : null;
		for (i in 0...levels.length)
			levels[i] = bars != null ? bars[i].value * volume : 0;
		return levels;
	}

	static var appVolume:Float = 1;
	static var nextCheck:Float = 0;

	static function getAppVolume():Float
	{
		// Asking the system is slow
		if (FlxG.game.ticks >= nextCheck)
		{
			nextCheck = FlxG.game.ticks + 250;
			appVolume = AudioManager.getAppVolume();
		}
		return appVolume;
	}

	public function destroy():Void
	{
		analyzer?.dispose();
		analyzer = null;
		source = null;
		getSound = null;
	}
}
