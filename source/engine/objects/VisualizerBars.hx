package objects;

import backend.audio.SoundLevels;

/** Bars that follow the loudness of a sound, from its low to its high frequencies. */
class VisualizerBars extends FlxSpriteGroup
{
	/** How high a bar is at full loudness. */
	public var barHeight:Float;

	final sound:SoundLevels;

	public function new(x:Float, y:Float, width:Float, height:Float, count:Int, color:FlxColor, getSound:Void->FlxSound)
	{
		super(x, y);
		sound = new SoundLevels(count, getSound);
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

		final levels:Array<Float> = sound.update();
		for (i => bar in members)
		{
			bar.scale.y = levels[i] * barHeight;
			bar.y = y + barHeight - bar.scale.y;
		}
	}

	override function destroy():Void
	{
		sound.destroy();
		super.destroy();
	}
}
