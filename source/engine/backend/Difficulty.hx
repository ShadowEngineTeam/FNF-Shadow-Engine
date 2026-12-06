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

	/**
	 * @param songs The songs the difficulties have to suit, all of the week's by default. Freeplay passes the one it has selected.
	 */
	public static function loadFromWeek(?week:WeekData, ?songs:Array<String>):Void
	{
		week ??= WeekData.getCurrentWeek();

		final diffStr:Array<String> = week.difficulties;
		if (diffStr != null && diffStr.length > 0)
		{
			list = [];
			for (diff in diffStr)
				list.push(stringToDiff(diff));

			var names:Null<Array<String>> = songs;
			if (names == null)
			{
				names = [];
				for (song in week.songs)
					names.push(song[0]);
			}

			dropMissingCharts(names);

			if (list.length == 0)
				resetList();
		}
		else
			resetList();
	}

	/**
	 * Every week lists Erect and Nightmare, but not every song has a chart for them.
	 * They are only kept when all of `songs` do, so one is never picked that a song cannot play.
	 */
	static function dropMissingCharts(songs:Array<String>):Void
	{
		for (diff in [ERECT, NIGHTMARE])
		{
			if (!list.contains(diff))
				continue;

			for (song in songs)
			{
				if (!Song.hasChart(song, diff))
				{
					list.remove(diff);
					break;
				}
			}
		}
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