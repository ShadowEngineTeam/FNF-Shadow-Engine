package backend;

import openfl.utils.Assets;
import backend.Section;
import haxe.DynamicAccess;
import openfl.media.Sound;

typedef SwagSong =
{
	var song:String;
	var notes:Array<SwagSection>;
	var events:Array<Dynamic>;
	var bpm:Float;
	var needsVoices:Bool;
	var speed:Float;

	var player1:String;
	var player2:String;
	var gfVersion:String;
	var stage:String;

	@:optional var disableNoteCustomColor:Bool;

	@:optional var songName:String; // the name to show
	@:optional var artist:String;
	@:optional var charter:String;
	@:optional var variant:String;

	@:optional var gameOverChar:String;
	@:optional var gameOverSound:String;
	@:optional var gameOverLoop:String;
	@:optional var gameOverEnd:String;

	@:optional var arrowSkin:String;
	@:optional var playerArrowSkin:String;
	@:optional var opponentArrowSkin:String;
	@:optional var splashSkin:String;

	@:optional var format:String;

	@:optional var offsets:SongOffsets;
}

/**
 * Audio offsets in milliseconds.
 * A negative instrumental offset starts the instrumental before the chart.
 */
typedef SongOffsets =
{
	@:optional var instrumental:Float;
	@:optional var altInstrumentals:DynamicAccess<Float>;
	@:optional var vocals:DynamicAccess<Float>;
	@:optional var altVocals:DynamicAccess<DynamicAccess<Float>>;
}

class Song
{
	public var song:String;
	public var notes:Array<SwagSection>;
	public var events:Array<Dynamic>;
	public var bpm:Float;
	public var needsVoices:Bool = true;
	public var playerArrowSkin:String;
	public var opponentArrowSkin:String;
	public var splashSkin:String;
	public var gameOverChar:String;
	public var gameOverSound:String;
	public var gameOverLoop:String;
	public var gameOverEnd:String;
	public var disableNoteRGB(get, set):Bool;
	public var disableNoteCustomColor:Bool = false;
	public var speed:Float = 1;
	public var stage:String;
	public var player1:String = 'bf';
	public var player2:String = 'dad';
	public var gfVersion:String = 'gf';

	private static function onLoadJson(songJson:Dynamic) // Convert old charts to newest format, or convert new format to old format?
	{
		if (songJson.format == null)
			songJson.format = 'psych_legacy';

		if (songJson.gfVersion == null && songJson.player3 != null)
		{
			songJson.gfVersion = songJson.player3;
			songJson.player3 = null;
		}

		// backwards compatibility
		if (songJson.arrowSkin != null && (songJson.playerArrowSkin == null || songJson.opponentArrowSkin == null))
		{
			songJson.playerArrowSkin = songJson.opponentArrowSkin = songJson.arrowSkin;
			songJson.arrowSkin == null;
		}

		// The default ones before 0.7. Unless the mod brings its own, that means the default ones now.
		if (songJson.playerArrowSkin == 'NOTE_assets' && !objects.Note.modReplaces('NOTE_assets', ''))
			songJson.playerArrowSkin = null;
		if (songJson.opponentArrowSkin == 'NOTE_assets' && !objects.Note.modReplaces('NOTE_assets', ''))
			songJson.opponentArrowSkin = null;
		if (songJson.splashSkin == 'noteSplashes' && !objects.Note.modReplaces('noteSplashes', ''))
			songJson.splashSkin = null;

		if (songJson.disableNoteRGB != null)
		{
			songJson.disableNoteCustomColor = songJson.disableNoteRGB;
			songJson.disableNoteRGB = null;
		}

		if (StringTools.startsWith(songJson.format, 'psych_v1'))
			songJson.format = 'psych_v1';

		if (songJson.events == null && songJson.format == 'psych_legacy')
		{
			songJson.events = [];
			for (secNum in 0...songJson.notes.length)
			{
				var sec:SwagSection = songJson.notes[secNum];

				var i:Int = 0;
				var notes:Array<Dynamic> = sec.sectionNotes;
				var len:Int = notes.length;
				while (i < len)
				{
					var note:Array<Dynamic> = notes[i];
					if (note[1] < 0)
					{
						songJson.events.push([note[0], [[note[2], note[3], note[4]]]]);
						notes.remove(note);
						len = notes.length;
						continue;
					}
					i++;
				}
			}
		}
	}

	public static function getInstrumentalOffset(song:SwagSong, ?instrumental:String):Float
	{
		final offsets:Null<SongOffsets> = song.offsets;
		if (offsets == null)
			return 0;

		if (instrumental != null && offsets.altInstrumentals != null && offsets.altInstrumentals.exists(instrumental))
			return offsets.altInstrumentals.get(instrumental);

		return offsets.instrumental ?? 0;
	}

	public static function getVocalOffset(song:SwagSong, charId:String, ?instrumental:String):Float
	{
		final offsets:Null<SongOffsets> = song.offsets;
		if (offsets == null)
			return 0;

		final vocals:Null<DynamicAccess<Float>> = instrumental == null ? offsets.vocals : (offsets.altVocals != null ? offsets.altVocals.get(instrumental) : null);
		if (vocals == null || !vocals.exists(charId))
			return 0;

		return vocals.get(charId);
	}

	/**
	 * The audio suffixes to try for a song, most specific first: its mix, then Erect, then none.
	 */
	public static function audioSuffixes(?variant:String):Array<Null<String>>
	{
		if (variant != null && variant.length == 0)
			variant = null;
		final erect:Null<String> = Difficulty.getSongPrefix(null, false);
		final list:Array<Null<String>> = [];

		if (variant != null && erect != null)
			list.push('$variant-$erect');
		if (variant != null)
			list.push(variant);
		if (erect != null)
			list.push(erect);
		list.push(null);

		return list;
	}

	public static function instrumentalKeys(song:String, ?variant:String, ?altInstrumental:String):Array<String>
	{
		final keys:Array<String> = [];
		if (altInstrumental != null)
			keys.push(Paths.instKey(song, altInstrumental));

		for (suffix in audioSuffixes(variant))
			if (altInstrumental == null || suffix != altInstrumental)
				keys.push(Paths.instKey(song, suffix));
		return keys;
	}

	public static function vocalKeys(song:String, ?variant:String, ?name:String):Array<String>
	{
		final keys:Array<String> = [];
		if (name != null && name.length == 0)
			return keys;

		for (suffix in audioSuffixes(variant))
		{
			final postfix:Null<String> = (name != null && suffix != null) ? '$name-$suffix' : (name ?? suffix);
			keys.push(Paths.voicesKey(song, postfix));
		}
		return keys;
	}

	/**
	 * @param stream Whether to decode it while it plays, see `Paths.streamSound()`.
	 */
	public static function findInst(song:String, ?variant:String, ?altInstrumental:String, stream:Bool = false):Null<Sound>
		return findSongSound(instrumentalKeys(song, variant, altInstrumental), stream);

	/**
	 * @param stream Whether to decode it while it plays, see `Paths.streamSound()`.
	 */
	public static function findVocals(song:String, ?variant:String, ?name:String, stream:Bool = false):Null<Sound>
		return findSongSound(vocalKeys(song, variant, name), stream);

	/** Empty vocals stay out of the list, as it would reuse them for the next sound that plays. */
	public static function trackVocals(vocals:FlxSound):Void
	{
		if (vocals.exists)
			FlxG.sound.list.add(vocals);
	}

	/**
	 * The vocals of a song's player and opponent, from the most specific mix that has some, so the Erect mix never gets
	 * the normal vocals while it has its own. Vocals without a name have both in them.
	 * @return The keys for `Paths.returnSound()`, null for vocals there are none of.
	 */
	public static function pickVocals(song:String, ?variant:String, ?player:String, ?opponent:String):{player:Null<String>, opponent:Null<String>}
	{
		var playerKey:Null<String> = null;
		var opponentKey:Null<String> = null;

		for (suffix in audioSuffixes(variant))
		{
			function find(names:Array<Null<String>>):Null<String>
			{
				for (name in names)
				{
					if (name == null || name.length == 0)
						continue;
					final key:String = Paths.voicesKey(song, suffix != null ? '$name-$suffix' : name);
					if (Paths.findSoundFile(null, key) != null)
						return key;
				}
				return null;
			}

			playerKey ??= find([player, 'Player']);
			opponentKey ??= find([opponent, 'Opponent']);

			if (playerKey == null)
			{
				final key:String = Paths.voicesKey(song, suffix);
				if (Paths.findSoundFile(null, key) != null)
				{
					playerKey = key;
					break;
				}
			}
		}

		return {player: playerKey, opponent: opponentKey};
	}

	static function findSongSound(keys:Array<String>, stream:Bool):Null<Sound>
	{
		for (key in keys)
		{
			final snd:Null<Sound> = Paths.returnSound(null, key, null, stream);
			if (snd != null)
				return snd;
		}
		return null;
	}

	/**
	 * The mixes of a song with a chart for a difficulty, from its `data/song/mix/` folders.
	 * The default mix comes first.
	 */
	public static function listMixes(songPath:String, difficulty:Int):Array<String>
	{
		final chart:String = Highscore.formatSong(songPath, difficulty) + '.json';
		final mixes:Array<String> = [substates.FreeplayOptionsSubState.DEFAULT_MIX];
		for (folder in Mods.directoriesWithFile(Paths.getPreloadPath(), 'data/$songPath/'))
		{
			for (file in FileSystem.readDirectory(folder))
			{
				if (!mixes.contains(file) && FileSystem.isDirectory(folder + file) && FileSystem.exists('$folder$file/$chart'))
					mixes.push(file);
			}
		}
		return mixes;
	}

	/**
	 * The `data/` folder of a song's chart, with its mix folder if it has one.
	 */
	public static function chartFolder(song:SwagSong):String
	{
		final folder:String = Paths.formatToSongPath(song.song);
		return (song.variant?.length > 0) ? '$folder/${song.variant}' : folder;
	}

	public function new(song, notes, bpm)
	{
		this.song = song;
		this.notes = notes;
		this.bpm = bpm;
	}

	public static function loadFromJson(jsonInput:String, ?folder:String):SwagSong
	{
		final path:String = jsonPath(jsonInput, folder);
		var songJson:Dynamic = Paths.takeParsed(path) ?? parseJsonFile(path);

		if (!jsonInput.startsWith("events"))
			StageData.loadDirectory(songJson);

		onLoadJson(songJson);
		return songJson;
	}

	/**
	 * Loads a chart after its on-demand web asset has arrived, so callers never need a synchronous network read.
	 */
	public static function loadFromJsonAsync(jsonInput:String, folder:Null<String>, onComplete:SwagSong->Void, onError:Dynamic->Void):Void
	{
		#if ON_DEMAND_ASSETS
		final path:String = jsonPath(jsonInput, folder);
		function finish():Void
		{
			try
			{
				final chart:SwagSong = parseJsonFile(path);
				if (!jsonInput.startsWith("events"))
				{
					final songName:String = Paths.formatToSongPath(chart.song);
					final stageName:String = chart.stage != null && chart.stage.length > 0 ? chart.stage : StageData.vanillaSongStage(songName);
					final stagePath:String = StageData.getStagePath(stageName);
					final preloadPath:String = Paths.json('$songName/preload');
					WebAssets.download(stagePath, () ->
					{
						WebAssets.download(preloadPath, () ->
						{
							try
							{
								Paths.storeParsed(path, chart);
								Paths.storeParsed(stagePath, StageData.getStageFile(stageName));
								onComplete(loadFromJson(jsonInput, folder));
							}
							catch (error:Dynamic)
								onError(error);
						});
					});
				}
				else
				{
					Paths.storeParsed(path, chart);
					onComplete(loadFromJson(jsonInput, folder));
				}
			}
			catch (error:Dynamic)
				onError(error);
		}

		WebAssets.download(path, finish);
		#else
		try
		{
			onComplete(loadFromJson(jsonInput, folder));
		}
		catch (error:Dynamic)
		{
			onError(error);
		}
		#end
	}

	/**
	 * The file `loadFromJson()` reads for `jsonInput` in `folder`.
	 */
	public static function jsonPath(jsonInput:String, ?folder:String):String
	{
		var formattedFolder:String = Paths.formatToSongPath(folder);
		var formattedSong:String = Paths.formatToSongPath(jsonInput);
		#if FEATURE_MODS
		var modPath:String = Paths.modsJson(formattedFolder + '/' + formattedSong);
		if (FileSystem.exists(modPath))
			return modPath;
		#end

		return Paths.json(formattedFolder + '/' + formattedSong);
	}

	/**
	 * Reads and parses a song json, without what `loadFromJson()` does with it after. Safe off the main thread.
	 */
	public static function parseJsonFile(path:String):SwagSong
	{
		var rawJson:String = File.getContent(path).trim();

		// LOL GOING THROUGH THE BULLSHIT TO CLEAN IDK WHATS STRANGE
		if (rawJson != null)
			while (!rawJson.endsWith("}"))
				rawJson = rawJson.substr(0, rawJson.length - 1);

		return parseJSONshit(rawJson, path);
	}

	/**
	 * The events json PlayState loads for `song`, as the file and folder `loadFromJson()` takes, or null if there is none.
	 */
	public static function findEvents(song:SwagSong, erect:Bool):Null<{file:String, folder:String}>
	{
		final songName:String = Paths.formatToSongPath(song.song);
		final file:String = 'events${erect ? '-erect' : ''}';
		var folder:String = songName;
		if (song.variant?.length > 0)
		{
			final mixFolder:String = '$songName/${song.variant}';
			if (#if FEATURE_MODS FileSystem.exists(Paths.modsJson('$mixFolder/$file')) || #end FileSystem.exists(Paths.json('$mixFolder/$file')))
				folder = mixFolder;
		}

		if (#if FEATURE_MODS FileSystem.exists(Paths.modsJson('$folder/$file')) || #end FileSystem.exists(Paths.json('$folder/$file')))
			return {file: file, folder: folder};
		return null;
	}

	public static function parseJSONshit(rawJson:String, ?file:String):SwagSong
	{
		final parsed:Dynamic = Json.parse(rawJson, file);

		if (parsed.song != null)
		{
			if (Std.isOfType(parsed.song, String))
			{
				parsed.format ??= 'psych_v1';
				return parsed;
			}

			parsed.song.format = 'psych_legacy';
			return parsed.song;
		}

		if (parsed.events != null)
		{
			return {
				events: cast parsed.events,
				song: "",
				notes: [],
				bpm: 0,
				needsVoices: true,
				speed: 1,
				player1: "",
				player2: "",
				gfVersion: "",
				stage: "",
				format: 'psych_v1'
			};
		}

		throw new haxe.Exception("No song data found, or is invalid.");
	}

	function get_disableNoteRGB():Bool
		return disableNoteCustomColor;

	function set_disableNoteRGB(value:Bool):Bool
	{
		disableNoteCustomColor = value;
		return value;
	}
}
