package objects;

import funkin.vis.dsp.SpectralAnalyzer;
import lime.media.AudioSource;

/** Bars that follow the loudness of a sound, from its low to its high frequencies. */
@:access(flixel.sound.FlxSound)
class VisualizerBars extends FlxSpriteGroup
{
	/** Where the sound comes from, as the music can be replaced while this is shown. */
	public var getSound:Void->FlxSound;

	/** How high a bar is at full loudness. */
	public var barHeight:Float;

	var analyzer:SpectralAnalyzer;
	var source:AudioSource;

	public function new(x:Float, y:Float, width:Float, height:Float, count:Int, color:FlxColor, getSound:Void->FlxSound)
	{
		super(x, y);
		this.getSound = getSound;
		barHeight = height;

		final step:Float = width / count;
		for (i in 0...count)
		{
			final bar:FlxSprite = new FlxSprite(i * step).makeGraphic(1, 1, FlxColor.WHITE);
			bar.color = color;
			bar.origin.set();
			bar.scale.set(Math.max(1, step * 0.8), 0);
			add(bar);
		}
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		final sound:FlxSound = getSound();
		final current:AudioSource = sound?.playing == true ? sound._source : null;
		if (current != null && current != source)
		{
			analyzer?.dispose();
			analyzer = current.buffer != null ? new SpectralAnalyzer(current, length, 0.1, 40) : null;
			source = current;
		}

		final levels = current != null ? analyzer?.getLevels() : null;
		for (i => bar in members)
		{
			bar.scale.y = levels != null ? levels[i].value * barHeight : 0;
			bar.y = y + barHeight - bar.scale.y;
		}
	}

	override function destroy():Void
	{
		analyzer?.dispose();
		analyzer = null;
		source = null;
		getSound = null;
		super.destroy();
	}
}
