package backend.audio;

import funkin.vis.dsp.SpectralAnalyzer;
import lime.media.AudioSource;

/** How loud a sound is right now, from its low to its high frequencies. */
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

		// The analyzer does not know about the volume of the game
		final heard:Bool = current != null && analyzer != null && FlxG.sound.volume > 0 && !FlxG.sound.muted;
		final bars = current != null ? analyzer?.getLevels() : null;
		for (i in 0...levels.length)
			levels[i] = heard ? bars[i].value : 0;
		return levels;
	}

	public function destroy():Void
	{
		analyzer?.dispose();
		analyzer = null;
		source = null;
		getSound = null;
	}
}
