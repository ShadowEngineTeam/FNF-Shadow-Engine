package backend;

class Difficulty
{
	public static var defaultList(default, never):Array<Diff> = [EASY, NORMAL, HARD];
	public static var list:Array<Diff> = [];

	inline public static function getString(?index:Int):String
		return Std.string(getByIndex(index));

	inline public static function getByIndex(?index:Int):Diff
	{
		index ??= PlayState.storyDifficulty;

		if (index < 0 || index >= list.length)
			return NORMAL;

		return list[index];
	}

	inline public static function getFilePath(?index:Int):String
	{
		index ??= PlayState.storyDifficulty;

		final diff:Diff = getByIndex(index);

		final fileSuffix:String = diff != NORMAL ? '-${diffToString(diff)}' : '';
		return Paths.formatToSongPath(fileSuffix);
	}

	inline public static function loadFromWeek(?week:WeekData):Void
	{
		week ??= WeekData.getCurrentWeek();

		final diffStr:Array<String> = week.difficulties;
		if (diffStr != null && diffStr.length > 0)
		{
			list = [];
			for (diff in diffStr)
				list.push(stringToDiff(diff));
		}
		else
			resetList();
	}

	/**
	 * A song row can supply its own difficulty names after the icon color.
	 * Omitted or empty lists inherit the week's difficulties.
	 */
	public static function songOverrides(song:Array<Dynamic>):Null<Array<Diff>>
	{
		if (song.length <= 3 || !Std.isOfType(song[3], Array))
			return null;

		final names:Array<Dynamic> = cast song[3];
		final difficulties:Array<Diff> = [];
		for (value in names)
		{
			if (!Std.isOfType(value, String))
				continue;

			final name:String = StringTools.trim(cast value);
			if (name.length == 0)
				continue;

			final diff:Diff = stringToDiff(name);
			if (indexOf(diff, difficulties) == -1)
				difficulties.push(diff);
		}
		return difficulties.length > 0 ? difficulties : null;
	}

	public static function loadForStoryWeek(week:WeekData):Void
	{
		loadFromWeek(week);
		for (song in week.songs)
		{
			final overrides:Null<Array<Diff>> = songOverrides(song);
			if (overrides != null)
				list = list.filter(diff -> indexOf(diff, overrides) != -1);
		}
	}

	public static function selectionIndex(preferred:Diff):Int
	{
		final preferredIndex:Int = indexOf(preferred, list);
		if (preferredIndex != -1)
			return preferredIndex;

		final normalIndex:Int = list.indexOf(NORMAL);
		return normalIndex != -1 || list.length == 0 ? normalIndex : 0;
	}

	static function indexOf(diff:Diff, choices:Array<Diff>):Int
	{
		final name:String = diffToString(diff).toLowerCase();
		for (i in 0...choices.length)
			if (diffToString(choices[i]).toLowerCase() == name)
				return i;
		return -1;
	}

	inline public static function resetList():Void
		list = defaultList.copy();

	inline public static function copyFrom(diffs:Array<Diff>):Void
		list = diffs.copy();

	inline public static function getSongPrefix(?index:Int, ?includeDash:Bool = true):Null<String>
	{
		index ??= PlayState.storyDifficulty;

		final diff:Diff = getByIndex(index);

		if (diff == ERECT || diff == NIGHTMARE)
			return includeDash ? '-erect' : 'erect';

		return includeDash ? '' : null;
	}

	inline public static function diffToString(diff:Diff):String
	{
		switch (diff)
		{
			case EASY: return "easy";
			case NORMAL: return "normal";
			case HARD: return "hard";
			case ERECT: return "erect";
			case NIGHTMARE: return "nightmare";
			case CUSTOM(name): return name;
		}
	}

	inline public static function stringToDiff(str:String):Diff
	{
		switch (str.toLowerCase())
		{
			case "easy": return EASY;
			case "normal": return NORMAL;
			case "hard": return HARD;
			case "erect": return ERECT;
			case "nightmare": return NIGHTMARE;
			default: return CUSTOM(str);
		}
	}
}

enum Diff
{
	EASY;
	NORMAL;
	HARD;
	ERECT;
	NIGHTMARE;
	CUSTOM(name:String);
}
