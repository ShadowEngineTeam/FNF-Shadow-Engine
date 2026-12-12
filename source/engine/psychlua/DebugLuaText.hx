package psychlua;

import flixel.group.FlxGroup.FlxTypedGroup;

class DebugLuaText extends FlxText
{
	public var disableTime:Float = 6;
	var message:String = '';
	var repeatCount:Int = 1;

	public function new()
	{
		super(10, 10, FlxG.width - 20, '', 16);

		setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scrollFactor.set();
		borderSize = 1;
	}

	public static function show(group:FlxTypedGroup<DebugLuaText>, message:String, color:FlxColor):Void
	{
		for (line in group.members)
		{
			if (line == null || !line.exists || !line.alive || line.message != message || line.color != color)
				continue;

			final oldHeight:Float = line.height;
			line.repeatCount++;
			line.text = '$message x${line.repeatCount}';
			line.disableTime = 6;
			line.alpha = 1;

			final heightChange:Float = line.height - oldHeight;
			if (heightChange != 0)
				group.forEachAlive(other ->
				{
					if (other.y > line.y)
						other.y += heightChange;
				});
			return;
		}

		final line:DebugLuaText = group.recycle(DebugLuaText);
		line.message = message;
		line.repeatCount = 1;
		line.text = message;
		line.color = color;
		line.disableTime = 6;
		line.alpha = 1;
		line.setPosition(10, 8 - line.height);
		group.forEachAlive(other -> other.y += line.height + 2);
		group.add(line);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		disableTime -= elapsed;
		if (disableTime < 0)
			disableTime = 0;
		if (disableTime < 1)
			alpha = disableTime;

		if (alpha == 0 || y >= FlxG.height)
			kill();
	}
}
