package backend.audio;

import funkin.vis.dsp.SpectralAnalyzer;
import lime.media.AudioSource;
#if android
import android.media.AudioManager;
#end

/** How loud a sound is right now, from its low to its high frequencies. Follows the volume of the game, and of the device on Android. */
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
		final volume:Float = FlxG.sound.muted ? 0 : FlxG.sound.logToLinear(FlxG.sound.volume) * getDeviceVolume();
		final bars = current != null ? analyzer?.getLevels() : null;
		for (i in 0...levels.length)
			levels[i] = bars != null ? bars[i].value * volume : 0;
		return levels;
	}

	#if android
	static var deviceVolume:Float = 1;
	static var nextCheck:Float = 0;
	#end

	static function getDeviceVolume():Float
	{
		#if android
		// Asking Android is slow
		if (FlxG.game.ticks >= nextCheck)
		{
			nextCheck = FlxG.game.ticks + 250;
			final max:Int = AudioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC);
			deviceVolume = max > 0 ? AudioManager.getStreamVolume(AudioManager.STREAM_MUSIC) / max : 1;
		}
		return deviceVolume;
		#else
		return 1;
		#end
	}

	public function destroy():Void
	{
		analyzer?.dispose();
		analyzer = null;
		source = null;
		getSound = null;
	}
}
