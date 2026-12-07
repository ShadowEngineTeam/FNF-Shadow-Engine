package backend;

typedef WeekFile =
{
	// JSON variables
	// Each row is [song, icon, color, ?difficultyNames].
	var songs:Array<Dynamic>;
	var weekCharacters:Array<String>;
	var weekBackground:String;
	var weekBefore:String;
	var storyName:String;
	var weekName:String;
	var freeplayColor:Array<Int>;
	var startUnlocked:Bool;
	var hiddenUntilUnlocked:Bool;
	var hideStoryMode:Bool;
	var hideFreeplay:Bool;
	var difficulties:Array<String>;
	@:optional var tracklist:Array<String>;
}

class WeekData
{
	public static var weeksLoaded:Map<String, WeekData> = new Map<String, WeekData>();
	public static var weeksList:Array<String> = [];

	public var folder:String = '';

	// JSON variables
	public var songs:Array<Dynamic>;
	public var weekCharacters:Array<String>;
	public var weekBackground:String;
	public var weekBefore:String;
	public var storyName:String;
	public var weekName:String;
	public var freeplayColor:Array<Int>;
	public var startUnlocked:Bool;
	public var hiddenUntilUnlocked:Bool;
	public var hideStoryMode:Bool;
	public var hideFreeplay:Bool;
	public var difficulties:Array<String>;

	/**
	 * Story mode track list text, shown as written. Lists the song names when empty.
	 */
	public var tracklist:Array<String> = null;

	public var fileName:String;

	public static function createWeekFile():WeekFile
	{
		var weekFile:WeekFile = {
			songs: [
				["Bopeebo", "dad", [146, 113, 253]],
				["Fresh", "dad", [146, 113, 253]],
				["Dad Battle", "dad", [146, 113, 253]]
			],
			weekCharacters: ['dad', 'bf', 'gf'],
			weekBackground: 'stage',
			weekBefore: 'tutorial',
			storyName: 'Your New Week',
			weekName: 'Custom Week',
			freeplayColor: [146, 113, 253],
			startUnlocked: true,
			hiddenUntilUnlocked: false,
			hideStoryMode: false,
			hideFreeplay: false,
			difficulties: ['']
		};
		return weekFile;
	}

	public function new(weekFile:WeekFile, fileName:String)
	{
		#if web
		// HTML5 is so stupid
		songs = weekFile.songs;
		weekCharacters = weekFile.weekCharacters;
		weekBackground = weekFile.weekBackground;
		weekBefore = weekFile.weekBefore;
		storyName = weekFile.storyName;
		weekName = weekFile.weekName;
		freeplayColor = weekFile.freeplayColor;
		startUnlocked = weekFile.startUnlocked;
		hiddenUntilUnlocked = weekFile.hiddenUntilUnlocked;
		hideStoryMode = weekFile.hideStoryMode;
		hideFreeplay = weekFile.hideFreeplay;
		difficulties = weekFile.difficulties;
		tracklist = weekFile.tracklist;
		#else
		for (field in Reflect.fields(weekFile))
			if (Reflect.fields(this).contains(field)) // Reflect.hasField() won't fucking work :/
				Reflect.setProperty(this, field, Reflect.getProperty(weekFile, field));
		#end

		difficulties = normalizeDifficulties(difficulties);
		this.fileName = fileName;
	}

	/**
	 * Accepts the old comma-separated difficulty format (`"easy,normal,hard"`
	 * or `"easy, normal, hard"`) as well as the current array format
	 * (`["easy", "normal", "hard"]`).
	 */
	public static function normalizeDifficulties(difficulties:Dynamic):Array<String>
	{
		if (!Std.isOfType(difficulties, String))
			return cast difficulties;

		final diffString:String = cast difficulties;
		final normalized:Array<String> = [];
		for (diff in diffString.split(','))
		{
			final trimmed:String = diff.trim();
			if (trimmed.length > 0)
				normalized.push(trimmed);
		}
		return normalized;
	}

	public static function reloadWeekFiles(isStoryMode:Null<Bool> = false)
	{
		weeksList = [];
		weeksLoaded.clear();
		var directories:Array<String> = [#if FEATURE_MODS Paths.mods(), #end Paths.getPreloadPath()];
		var originalLength:Int = directories.length;

		#if FEATURE_MODS
		for (mod in Mods.parseList().enabled)
			directories.push(Paths.mods(mod + '/'));
		#end

		var sexList:Array<String> = CoolUtil.coolTextFile(Paths.getPath('weeks/weekList.txt'));
		for (i in 0...sexList.length)
		{
			for (j in 0...directories.length)
			{
				var fileToCheck:String = directories[j] + 'weeks/' + sexList[i] + '.json';
				if (!weeksLoaded.exists(sexList[i]))
				{
					var week:WeekFile = getWeekFile(fileToCheck);
					if (week != null)
					{
						var weekFile:WeekData = new WeekData(week, sexList[i]);

						#if FEATURE_MODS
						if (j >= originalLength)
							weekFile.folder = directories[j].substring(Paths.mods().length, directories[j].length - 1);
						#end

						if (weekFile != null
							&& (isStoryMode == null
								|| (isStoryMode && !weekFile.hideStoryMode)
								|| (!isStoryMode && !weekFile.hideFreeplay)))
						{
							weeksLoaded.set(sexList[i], weekFile);
							weeksList.push(sexList[i]);
						}
					}
				}
			}
		}

		for (i in 0...directories.length)
		{
			var directory:String = directories[i] + 'weeks/';
			if (FileSystem.exists(directory))
			{
				var listOfWeeks:Array<String> = CoolUtil.coolTextFile(directory + 'weekList.txt');
				for (daWeek in listOfWeeks)
				{
					var path:String = directory + daWeek + '.json';
					if (FileSystem.exists(path))
					{
						addWeek(daWeek, path, directories[i], i, originalLength);
					}
				}

				for (file in FileSystem.readDirectory(directory))
				{
					var path = haxe.io.Path.join([directory, file]);
					if (!FileSystem.isDirectory(path) && file.endsWith('.json'))
					{
						addWeek(file.substr(0, file.length - 5), path, directories[i], i, originalLength);
					}
				}
			}
		}
	}

	private static function isValidWeekJson(data:Dynamic):Bool
	{
		if (data == null)
			return false;

		final requiredFields = ["songs", "weekCharacters", "weekName"];

		for (field in requiredFields)
		{
			if (!Reflect.hasField(data, field))
				return false;
		}

		final songs = Reflect.field(data, "songs");
		final chars = Reflect.field(data, "weekCharacters");
		if (songs == null || chars == null || songs.length <= 0 || chars.length <= 0)
			return false;

		return true;
	}

	private static function addWeek(weekToCheck:String, path:String, directory:String, i:Int, originalLength:Int)
	{
		if (!weeksLoaded.exists(weekToCheck))
		{
			var week:WeekFile = getWeekFile(path);
			if (week != null)
			{
				var weekFile:WeekData = new WeekData(week, weekToCheck);
				if (i >= originalLength)
				{
					#if FEATURE_MODS
					weekFile.folder = directory.substring(Paths.mods().length, directory.length - 1);
					#end
				}
				if ((PlayState.isStoryMode && !weekFile.hideStoryMode) || (!PlayState.isStoryMode && !weekFile.hideFreeplay))
				{
					weeksLoaded.set(weekToCheck, weekFile);
					weeksList.push(weekToCheck);
				}
			}
		}
	}

	private static function getWeekFile(path:String):WeekFile
	{
		var rawJson:String = null;
		if (FileSystem.exists(path))
		{
			rawJson = File.getContent(path);
		}

		if (rawJson != null && rawJson.length > 0)
		{
			if (rawJson != null && rawJson.length > 0)
			{
				var parsed:Dynamic = Json.parse(rawJson, path);
				if (isValidWeekJson(parsed))
					return cast parsed;
				else
					return null; // Skip invalid week jsons
			}
		}
		return null;
	}

	/* FUNCTIONS YOU WILL PROBABLY NEVER NEED TO USE */
	// To use on PlayState.hx or Highscore stuff
	public static function getWeekFileName():String
	{
		return weeksList[PlayState.storyWeek];
	}

	// Used on LoadingState, nothing really too relevant
	public static function getCurrentWeek():WeekData
	{
		return weeksLoaded.get(weeksList[PlayState.storyWeek]);
	}

	public static function setDirectoryFromWeek(?data:WeekData = null)
	{
		Mods.currentModDirectory = '';
		if (data != null && data.folder != null && data.folder.length > 0)
		{
			Mods.currentModDirectory = data.folder;
		}
	}
}
