package states;

import objects.Bar;
import lime.utils.Assets;
import openfl.display.BitmapData;
import openfl.media.Sound;
import backend.TaskHandler;
import openfl.utils.AssetType;
import openfl.utils.Assets as OpenFlAssets;
import flixel.addons.transition.FlxTransitionableState;
import flixel.graphics.FlxGraphic;
import backend.Song;
import backend.StageData;
import cutscenes.DialogueBox;
#if ON_DEMAND_ASSETS
import backend.WebAssets;
#end
import objects.Character;

class LoadingState extends MusicBeatState
{
	public static var loaded:Int = 0;
	public static var loadMax:Int = 0;


	function new(target:Class<FlxState>, ?args:Array<Dynamic>, stopMusic:Bool)
	{
		this.target = target;
		this.args = args;
		this.stopMusic = stopMusic;
		#if ON_DEMAND_ASSETS
		startDownloads(startThreads);
		#else
		startThreads();
		#end

		super();
	}

	inline static public function loadAndSwitchState(target:Class<FlxState>, ?args:Array<Dynamic>, stopMusic = false, intrusive:Bool = true)
	{
		var loading = getNextState(target, args, stopMusic, intrusive);
		Funkin.switchState(loading.state, loading.args);
	}

	var target:Class<FlxState> = null;
	var args:Array<Dynamic> = null;
	var stopMusic:Bool = false;
	var dontUpdate:Bool = false;

	var bar:Bar;
	var barWidth:Int = 0;
	var intendedPercent:Float = 0;
	var canChangeState:Bool = true;

	var loadingText:FlxText;
	var timePassed:Float;

	override function create()
	{
		if (checkLoaded())
		{
			dontUpdate = true;
			super.create();
			onLoad();
			return;
		}

		add(new FlxSprite(0, 0).makeGraphic(FlxG.width, FlxG.height, 0xffafff34));

		var bg = new FlxSprite(0, 0, Paths.image('funkay'));
		bg.setGraphicSize(0, FlxG.height);
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		loadingText = new FlxText(520, 600, 400, 'Now Loading...', 32);
		loadingText.setFormat(Paths.font("Comfortaa-Bold.ttf"), 32, FlxColor.WHITE, LEFT, OUTLINE_FAST, FlxColor.BLACK);
		loadingText.borderSize = 2;
		add(loadingText);

		bar = new Bar(0, 660, 'loadingBar', () -> progress());
		bar.screenCenter(X);
		bar.barOffset.set(3, 3);
		bar.setColors(FlxColor.WHITE, FlxColor.BLACK); // example colors
		add(bar);

		persistentUpdate = true;
		super.create();
	}

	var transitioning:Bool = false;

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (dontUpdate)
			return;

		if (!transitioning)
		{
			if (checkLoaded() && bar.percent >= 99.99999 && canChangeState && !finishedLoading)
			{
				transitioning = true;
				onLoad();
				return;
			}
			intendedPercent = progress();
		}

		timePassed += elapsed;
		var txt:String = 'Now Loading.';
		switch (Math.floor(timePassed % 1 * 3))
		{
			case 1:
				txt += '.';
			case 2:
				txt += '..';
		}
		loadingText.text = txt;
	}

	var finishedLoading:Bool = false;

	function onLoad()
	{
		if (stopMusic && FlxG.sound.music != null)
			FlxG.sound.music.stop();

		imagesToPrepare = [];
		soundsToPrepare = [];
		musicToPrepare = [];
		songsToPrepare = [];
		jsonsToPrepare = [];
		chartsToPrepare = [];
		scriptsToScan = [];

		shaders.ShaderPrecompiler.showErrors(shaderErrors);
		shaderErrors = [];

		FlxG.camera.visible = false;
		// FlxTransitionableState.skipNextTransIn = true;
		Funkin.switchState(target, args);
		transitioning = true;
		finishedLoading = true;
	}

	static function checkLoaded():Bool
	{
		TaskHandler.processMainThreadQueue();

		final shader:Null<shaders.ShaderPrecompiler.ShaderCompileJob> = shadersToCompile.shift();
		if (shader != null)
		{
			final error:Null<String> = shaders.ShaderPrecompiler.compile(shader);
			if (error != null)
				shaderErrors.set(shader.name, error);

			loaded++;
		}
		#if ON_DEMAND_ASSETS
		if (downloaded < downloadMax)
			return false;
		#end
		return (loaded == loadMax);
	}

	// The web can only wait for its downloads on the loading screen
	static var usesLoadingScreen(get, never):Bool;

	inline static function get_usesLoadingScreen():Bool
		return #if ON_DEMAND_ASSETS true #else ClientPrefs.data.loadingScreen #end;

	static function progress():Float
	{
		#if ON_DEMAND_ASSETS
		final total:Int = downloadMax + loadMax;
		return total > 0 ? (downloaded + loaded) / total : 1;
		#else
		return loaded / loadMax;
		#end
	}

	static function getNextState(target:Class<FlxState>, ?args:Array<Dynamic>, stopMusic = false, intrusive:Bool = true):{state:Class<FlxState>, args:Array<Dynamic>}
	{
		var directory:String = 'shared';
		var weekDir:String = StageData.forceNextDirectory;
		StageData.forceNextDirectory = null;

		if (weekDir != null && weekDir.length > 0 && weekDir != '')
			directory = weekDir;

		Paths.setCurrentLevel(directory);

		#if ON_DEMAND_ASSETS
		librariesToLoad = directory == 'shared' ? ['shared'] : ['shared', directory];
		WebAssets.unloadLibrariesExcept(librariesToLoad);
		WebAssets.releaseSongsExcept(PlayState.SONG != null ? Paths.formatToSongPath(PlayState.SONG.song) : null);

		if (hasDownloads())
			return {state: LoadingState, args: [target, args, stopMusic]};
		#end

		var doPrecache:Bool = false;
		if (usesLoadingScreen)
		{
			#if !ON_DEMAND_ASSETS
			prepareQueuedDialogue();
			#end
			clearInvalids();
			#if ON_DEMAND_ASSETS
			// Workers can proxy work to the main thread, so keep the loading screen updating.
			if (imagesToPrepare.length > 0 || soundsToPrepare.length > 0 || musicToPrepare.length > 0 || songsToPrepare.length > 0
				|| jsonsToPrepare.length > 0 || chartsToPrepare.length > 0 || scriptsToScan.length > 0)
				return {state: LoadingState, args: [target, args, stopMusic]};
			#else
			if (intrusive)
			{
				if (imagesToPrepare.length > 0 || soundsToPrepare.length > 0 || musicToPrepare.length > 0 || songsToPrepare.length > 0)
					return {state: LoadingState, args: [target, args, stopMusic]};
			}
			else
				doPrecache = true;
			#end
		}

		if (stopMusic && FlxG.sound.music != null)
			FlxG.sound.music.stop();

		if (doPrecache)
		{
			// The main thread only waits here, so give the pool its core.
			TaskHandler.setBlocking(true);
			startThreads();
			while (true)
			{
				if (checkLoaded())
				{
					imagesToPrepare = [];
					soundsToPrepare = [];
					musicToPrepare = [];
					songsToPrepare = [];
					jsonsToPrepare = [];
					chartsToPrepare = [];
					scriptsToScan = [];
					TaskHandler.setBlocking(false);
					break;
				}
				else
					Sys.sleep(0.001);
			}
		}
		return {state: target, args: args};
	}

	static var imagesToPrepare:Array<String> = [];
	static var soundsToPrepare:Array<String> = [];
	static var musicToPrepare:Array<String> = [];
	static var songsToPrepare:Array<String> = [];
	// Parsed on the pool and handed to Paths.takeParsed(): texture atlas jsons, and song jsons (events).
	static var jsonsToPrepare:Array<String> = [];
	static var scriptsToScan:Array<String> = [];
	static var chartsToPrepare:Array<String> = [];
	static var dialoguesToPrepare:Array<Dynamic> = [];

	public static function prepare(images:Array<String> = null, sounds:Array<String> = null, music:Array<String> = null)
	{
		if (images != null)
			imagesToPrepare = imagesToPrepare.concat(images);
		if (sounds != null)
			soundsToPrepare = soundsToPrepare.concat(sounds);
		if (music != null)
			musicToPrepare = musicToPrepare.concat(music);
	}

	static var dontPreloadDefaultVoices:Bool = false;

	public static function prepareToSong()
	{
		dialoguesToPrepare = [];
		if (!usesLoadingScreen)
			return;

		var song:SwagSong = PlayState.SONG;
		var folder:String = Paths.formatToSongPath(song.song);
		try
		{
			var path:String = Paths.json('$folder/preload');
			var json:Dynamic = null;

			#if FEATURE_MODS
			var modPath:String = Paths.modsJson('$folder/preload');
			if (FileSystem.exists(modPath))
				json = Json.parse(File.getContent(modPath), modPath);
			else if (FileSystem.exists(path))
				json = Json.parse(File.getContent(path), path);
			#else
			if (FileSystem.exists(path))
				json = Json.parse(File.getContent(path), path);
			#end

			if (json != null)
				prepare(ClientPrefs.data.lowQuality ? (json.images_low ?? json.images) : json.images, json.sounds, json.music);
		}
		catch (e:Dynamic) {}

		if (song.stage == null || song.stage.length < 1)
			song.stage = StageData.vanillaSongStage(folder);

		var stageData:StageFile = StageData.getStageFile(song.stage);
		// PlayState reads it again, so give it this one.
		Paths.storeParsed(StageData.getStagePath(song.stage), stageData);
		if (stageData != null && stageData.preload != null)
			prepare(ClientPrefs.data.lowQuality ? (stageData.preload.images_low ?? stageData.preload.images) : stageData.preload.images,
				stageData.preload.sounds, stageData.preload.music);

		var player1:String = song.player1;
		var player2:String = song.player2;
		var gfVersion:String = song.gfVersion;
		var needsVoices:Bool = song.needsVoices;
		if (gfVersion == null)
			gfVersion = 'gf';
		// Like PlayState, which makes this one instead when she is hidden
		if (stageData?.hide_girlfriend || ClientPrefs.data.lowQuality)
			gfVersion = 'gf-empty';

		#if ON_DEMAND_ASSETS
		final playerVocals:Null<String> = preloadCharacter(player1);
		final opponentVocals:Null<String> = player2 != player1 ? preloadCharacter(player2) : playerVocals;
		preloadSongAudio(song, playerVocals, opponentVocals);
		#else
		songsToPrepare.push('$folder/Inst' + Difficulty.getSongPrefix());
		final prefixVocals:Null<String> = needsVoices ? '$folder/Voices' : null;
		dontPreloadDefaultVoices = false;
		preloadCharacter(player1, prefixVocals);
		if (player2 != player1)
			preloadCharacter(player2, prefixVocals);
		if (!dontPreloadDefaultVoices && prefixVocals != null)
			songsToPrepare.push(prefixVocals);
		#end
		if (gfVersion != player2 && gfVersion != player1)
			preloadCharacter(gfVersion);

		#if ON_DEMAND_ASSETS
		if (song.gameOverChar != null && song.gameOverChar.length > 0 && song.gameOverChar != player1)
			preloadCharacter(song.gameOverChar);
		#end

		// Characters the stage's scripts make: a list, or the ones each of the song's characters brings
		final stageCharacters:Dynamic = stageData?.preload?.characters;
		if (stageCharacters != null)
		{
			final extra:Array<String> = [];
			function addAll(value:Dynamic):Void
			{
				if (value is String)
					extra.push(value);
				else if (value is Array)
					for (name in (value : Array<Dynamic>))
						if (name is String)
							extra.push(name);
			}

			if (stageCharacters is Array)
				addAll(stageCharacters);
			else
				for (char in [player1, player2, gfVersion])
					if (char != null)
						addAll(Reflect.field(stageCharacters, char));

			for (char in unique(extra))
				if (char != player1 && char != player2 && char != gfVersion)
					preloadCharacter(char);
		}

		final erect:Bool = Difficulty.list[PlayState.storyDifficulty] == ERECT || Difficulty.list[PlayState.storyDifficulty] == NIGHTMARE;
		final dialogueNames:Array<String> = ['dialogue'];
		if (song.variant?.length > 0)
			dialogueNames.push('${song.variant}/dialogue');
		for (name in dialogueNames)
		{
			final dialogue:Null<Dynamic> = DialogueBox.readConversation(folder, name, erect);
			if (dialogue != null)
				dialoguesToPrepare.push(dialogue);
		}
		final events:Null<{file:String, folder:String}> = Song.findEvents(song, erect);
		if (events != null)
			chartsToPrepare.push(Song.jsonPath(events.file, events.folder));

		// The scripts PlayState runs, to find the shaders they use
		if (ClientPrefs.data.shaders)
		{
			addScripts('scripts/');
			addScripts('stages/', song.stage);
			addScripts('data/$folder/');
			if (song.variant?.length > 0)
				addScripts('data/$folder/${song.variant}/');
			for (char in [player1, player2, gfVersion])
				if (char != null)
					addScripts('characters/', char);
			addScripts('custom_events/');
			addScripts('custom_notetypes/');
		}
	}

	static function prepareQueuedDialogue():Void
	{
		for (dialogue in dialoguesToPrepare)
			prepareDialogueAssets(dialogue);
		dialoguesToPrepare = [];
	}

	static function prepareDialogueAssets(dialogue:Dynamic):Void
	{
		prepareCharacterImage('characters/blank');
		if (dialogue.music?.asset is String && dialogue.music.asset != '')
			musicToPrepare.push(dialogue.music.asset);
		if (dialogue.backdrop?.type != 'solid' && dialogue.backdrop?.asset is String && dialogue.backdrop.asset != '')
			prepareCharacterImage(dialogue.backdrop.asset);

		final speakers:Array<String> = [];
		final boxes:Map<String, Dynamic> = [];
		for (line in (dialogue.dialogue : Array<Dynamic>))
		{
			if (line.speaker is String && !speakers.contains(line.speaker))
			{
				speakers.push(line.speaker);
				prepareDialogueGraphic(DialogueBox.readGraphic(line.speaker));
			}
			if (!(line.box is String))
				continue;
			if (!boxes.exists(line.box))
			{
				final box:Null<Dynamic> = DialogueBox.readGraphic(line.box, true);
				boxes.set(line.box, box);
				prepareDialogueGraphic(box);
				soundsToPrepare.push(box?.clickSound ?? 'weeb/textboxClick');
			}
			final sounds:Dynamic = line.sounds ?? boxes.get(line.box)?.text?.sounds;
			if (sounds is Array)
				for (sound in (sounds : Array<Dynamic>))
					if (sound is String && sound != '')
						soundsToPrepare.push(sound);
		}
	}

	static function prepareDialogueGraphic(data:Null<Dynamic>):Void
	{
		final images:Dynamic = data?.image;
		if (images is String)
			prepareCharacterImage(images);
		else if (images is Array)
			for (image in (images : Array<Dynamic>))
				if (image is String)
					prepareCharacterImage(image);
	}

	static function addScripts(path:String, ?name:String):Void
	{
		for (folder in Mods.directoriesWithFile(Paths.getPreloadPath(), path))
		{
			for (file in FileSystem.readDirectory(folder))
			{
				if (name != null && haxe.io.Path.withoutExtension(file) != name)
					continue;

				if (['lua', 'luau', 'hx', 'hscript', 'hxs', 'hxc'].contains(haxe.io.Path.extension(file).toLowerCase()))
					scriptsToScan.push(folder + file);
			}
		}
	}

	public static function clearInvalids()
	{
		clearInvalidFrom(imagesToPrepare, 'images', [Paths.IMAGE_EXT] #if USING_GPU_TEXTURES .concat(Paths.GPU_IMAGE_EXTS) #end, IMAGE);
		clearInvalidFrom(soundsToPrepare, 'sounds', Paths.SOUND_EXTS, SOUND);
		clearInvalidFrom(musicToPrepare, 'music', Paths.SOUND_EXTS, SOUND);
		clearInvalidFrom(songsToPrepare, 'songs', Paths.SOUND_EXTS, SOUND);

		for (arr in [imagesToPrepare, soundsToPrepare, musicToPrepare, songsToPrepare])
			while (arr.contains(null))
				arr.remove(null);
	}

	static function clearInvalidFrom(arr:Array<String>, prefix:String, exts:Array<String>, type:AssetType, ?library:String = null)
	{
		for (i in 0...arr.length)
		{
			var folder:String = arr[i];
			if (folder.trim().endsWith('/'))
			{
				final roots:Array<String> = Paths.getBaseFolders();
				for (r in 0...roots.length)
					for (subfolder in Mods.directoriesWithFile(roots[r], '$prefix/$folder', r == roots.length - 1))
						for (file in FileSystem.readDirectory(subfolder))
							for (ext in exts)
								if (file.endsWith('.$ext'))
								{
									arr.push(folder + file.substr(0, file.length - ext.length - 1));
									break;
								}

				// trace('Folder detected! ' + folder);
			}
		}

		var i:Int = 0;
		while (i < arr.length)
		{
			var member:String = arr[i];
			var valid:Bool = false;
			for (ext in exts)
			{
				var myKey = '$prefix/$member.$ext';
				if (Paths.fileExists(myKey, type, false, library))
				{
					valid = true;
					break;
				}
			}

			if (member.endsWith('/') || !valid)
			{
				arr.remove(member);
				if (!member.endsWith('/'))
					trace('Removed invalid $prefix: $member');
			}
			else
				i++;
		}
	}

	public static function startThreads()
	{
		final images:Array<String> = unique(imagesToPrepare);
		final sounds:Array<{path:Null<String>, key:String}> = [];
		for (sound in unique(soundsToPrepare))
			sounds.push({path: 'sounds', key: sound});
		for (music in unique(musicToPrepare))
			sounds.push({path: 'music', key: music});
		// PlayState streams the song, so decoding it here would only cost time and memory
		#if !lime_miniaudio
		for (song in unique(songsToPrepare))
			sounds.push({path: null, key: 'songs/$song'});
		#end

		final jsons:Array<String> = unique(jsonsToPrepare);
		final charts:Array<String> = unique(chartsToPrepare);

		final shaderJobs:Array<shaders.ShaderPrecompiler.ShaderCompileJob> = scriptsToScan.length > 0 ? shaders.ShaderPrecompiler.getJobs(shaders.ShaderPrecompiler.usedByScripts(unique(scriptsToScan))) : [];

		loadMax = images.length + sounds.length + jsons.length + charts.length + shaderJobs.length;
		loaded = 0;

		for (job in shaderJobs)
			compileShader(job);

		for (sound in sounds)
			preloadSound(sound.path, sound.key);
		for (image in images)
			preloadImage(image, jsons);
		for (json in jsons)
			preloadJson(json, false);
		for (chart in charts)
			preloadJson(chart, true);
	}

	#if ON_DEMAND_ASSETS
	static var librariesToLoad:Array<String> = [];
	static var downloaded:Int = 0;
	static var downloadMax:Int = 0;

	static function preloadSongAudio(song:SwagSong, playerVocals:Null<String>, opponentVocals:Null<String>):Void
	{
		function addFirstAvailable(keys:Array<String>):Void
		{
			for (key in keys)
			{
				if (Paths.findSoundFile(null, key) != null)
				{
					songsToPrepare.push(key.substr('songs/'.length));
					return;
				}
			}
		}

		addFirstAvailable(Song.instrumentalKeys(song.song, song.variant, PlayState.altInstrumental));
		if (!song.needsVoices)
			return;

		final playerKeys:Array<String> = Song.vocalKeys(song.song, song.variant, playerVocals ?? '')
			.concat(Song.vocalKeys(song.song, song.variant, 'Player'))
			.concat(Song.vocalKeys(song.song, song.variant));
		final opponentKeys:Array<String> = Song.vocalKeys(song.song, song.variant, opponentVocals ?? '')
			.concat(Song.vocalKeys(song.song, song.variant, 'Opponent'));
		addFirstAvailable(playerKeys);
		addFirstAvailable(opponentKeys);
	}

	static function filesToDownload():Array<String>
	{
		final files:Array<String> = [];
		function add(file:Null<String>):Void
		{
			if (file != null && !files.contains(file) && WebAssets.needsDownload(file))
				files.push(file);
		}

		// Images come with their atlas files, and texture atlases are folders
		for (image in unique(imagesToPrepare))
			for (folder in Paths.getBaseFolders())
				for (file in WebAssets.filesToDownload(folder + 'images/' + image))
					add(file);
		for (json in unique(jsonsToPrepare))
			add(json);
		for (chart in unique(chartsToPrepare))
			add(chart);
		for (sound in unique(soundsToPrepare))
			add(Paths.findSoundFile('sounds', sound)?.file);
		for (music in unique(musicToPrepare))
			add(Paths.findSoundFile('music', music)?.file);
		for (song in unique(songsToPrepare))
			add(Paths.findSoundFile(null, 'songs/$song')?.file);
		return files;
	}

	static function hasDownloads():Bool
	{
		if (dialoguesToPrepare.length > 0)
			return true;
		for (library in librariesToLoad)
			if (!WebAssets.isLibraryLoaded(library))
				return true;
		return filesToDownload().length > 0;
	}

	// Downloads the libraries and files the state needs, then calls `callback` to decode them.
	static function startDownloads(callback:Void->Void):Void
	{
		final libraries:Array<String> = librariesToLoad.filter(library -> !WebAssets.isLibraryLoaded(library));

		downloaded = 0;
		downloadMax = libraries.length;
		loaded = 0;
		loadMax = 0;

		function downloadFiles():Void
		{
			// Register library manifests before scanning their on-demand files.
			prepareQueuedDialogue();
			clearInvalids();
			loadMax = unique(imagesToPrepare).length + unique(soundsToPrepare).length + unique(musicToPrepare).length
				+ unique(songsToPrepare).length + unique(jsonsToPrepare).length + unique(chartsToPrepare).length;
			final files:Array<String> = filesToDownload();
			downloadMax += files.length;

			if (files.length == 0)
			{
				callback();
				return;
			}

			for (file in files)
				WebAssets.download(file, () ->
				{
					downloaded++;
					if (downloaded == downloadMax)
						callback();
				});
		}

		if (libraries.length == 0)
		{
			downloadFiles();
			return;
		}

		var librariesLoaded:Int = 0;
		for (library in libraries)
			WebAssets.loadLibrary(library, () ->
			{
				downloaded++;
				librariesLoaded++;
				if (librariesLoaded == libraries.length)
					downloadFiles();
			});
	}
	#end

	static function unique(list:Array<String>):Array<String>
	{
		final result:Array<String> = [];
		for (item in list)
			if (!result.contains(item))
				result.push(item);
		return result;
	}

	// The pool only finds and decodes files; the caches are filled on the main thread.
	static function preloadSound(path:Null<String>, key:String):Void
	{
		TaskHandler.run(() ->
		{
			var found:Null<{key:String, file:String, mod:Bool}> = null;
			var sound:Null<Sound> = null;
			var error:Null<Dynamic> = null;

			try
			{
				found = Paths.findSoundFile(path, key);
				if (found != null)
					sound = found.mod ? Sound.fromFile(found.file) : Sound.fromBytes(File.getBytes(found.file));
			}
			catch (e:Dynamic)
				error = e;

			TaskHandler.toMainThread(() ->
			{
				if (sound != null)
				{
					Paths.cacheSound(found.key, sound);
					trace('finished preloading ${path ?? 'song'} $key');
				}
				else
					trace('ERROR! fail on preloading ${path ?? 'song'} $key${error != null ? ': $error' : ''}');

				#if ON_DEMAND_ASSETS
				if (found != null && !found.mod)
					WebAssets.release(found.file);
				#end

				loaded++;
			});
		});
	}

	// Parse spritemap JSON separately from sprite-sheet JSON.
	static var shadersToCompile:Array<shaders.ShaderPrecompiler.ShaderCompileJob> = [];

	// Shown together once loading is done
	static var shaderErrors:Map<String, String> = [];

	static function compileShader(job:shaders.ShaderPrecompiler.ShaderCompileJob):Void
	{
		if (!shaders.ShaderPrecompiler.threaded)
		{
			shadersToCompile.push(job);
			return;
		}

		TaskHandler.run(() ->
		{
			final error:Null<String> = shaders.ShaderPrecompiler.compile(job);

			TaskHandler.toMainThread(() ->
			{
				if (error != null)
					shaderErrors.set(job.name, error);

				loaded++;
			});
		});
	}

	static function preloadImage(image:String, jsons:Array<String>):Void
	{
		TaskHandler.run(() ->
		{
			var file:Null<String> = null;
			var bitmap:Null<BitmapData> = null;
			var bytes:Null<haxe.io.Bytes> = null;
			var atlasFile:Null<String> = null;
			var atlas:Null<Dynamic> = null;
			var error:Null<Dynamic> = null;

			try
			{
				file = Paths.findImageFile(image);
				if (file != null)
				{
					bytes = File.getBytes(file);
					// Compressed GPU textures are uploaded when they are created, which has to happen on the main thread.
					if (bytes != null #if USING_GPU_TEXTURES && !Paths.isGpuImageExt(file) #end)
					{
						bitmap = BitmapData.fromBytes(bytes);
						bytes = null;
					}
				}

				atlasFile = Paths.findAtlasFile(image);
				if (atlasFile != null && !jsons.contains(atlasFile))
					atlas = Paths.parseAtlasFile(atlasFile);
			}
			catch (e:Dynamic)
				error = e;

			TaskHandler.toMainThread(() ->
			{
				if (atlas != null)
					Paths.storeParsed(atlasFile, atlas);

				try
				{
					if (file == null)
						trace(error != null ? 'ERROR! fail on preloading image $image: $error' : 'no such image $image exists');
					else if (Paths.currentTrackedAssets.exists(file))
						bitmap?.dispose();
					else
					{
						if (bitmap == null && bytes != null)
							bitmap = BitmapData.fromBytes(bytes);

						if (bitmap != null && Paths.cacheBitmap(file, bitmap) != null)
							trace('finished preloading image $file');
						else
							trace('failed to cache image $file');
					}
				}
				catch (e:Dynamic)
					trace('ERROR! fail on preloading image $image: $e');

				#if ON_DEMAND_ASSETS
				// Pixels of a compressed texture are read from its file, so that stays until the image is freed
				if (file != null #if USING_GPU_TEXTURES && !Paths.isGpuImageExt(file) #end)
					WebAssets.release(file);
				#end

				loaded++;
			});
		});
	}

	static function preloadJson(file:String, chart:Bool):Void
	{
		TaskHandler.run(() ->
		{
			var data:Null<Dynamic> = null;
			var error:Null<Dynamic> = null;

			try
			{
				data = chart ? Song.parseJsonFile(file) : Json.parse(File.getContent(file).replace(String.fromCharCode(0xFEFF), ''), file);
			}
			catch (e:Dynamic)
				error = e;

			TaskHandler.toMainThread(() ->
			{
				if (data != null)
				{
					Paths.storeParsed(file, data);
					trace('finished preloading $file');
				}
				else
					trace('ERROR! fail on preloading $file${error != null ? ': $error' : ''}');

				loaded++;
			});
		});
	}

	// Texture atlases are folders, so preload their spritemaps and jsons.
	static function prepareCharacterImage(image:String):Void
	{
		if (!Paths.isTextureAtlas(image))
		{
			imagesToPrepare.push(image);
			return;
		}

		var folder:String = Paths.getPath('images/$image');
		#if FEATURE_MODS
		final modFolder:String = Paths.modFolders('images/$image');
		if (FileSystem.exists(modFolder) && FileSystem.isDirectory(modFolder))
			folder = modFolder;
		#end

		if (!FileSystem.isDirectory(folder))
			return;

		// The same paths FlxAnimateFrames reads.
		for (file in ['Animation.json', 'metadata.json'])
			if (FileSystem.exists('$folder/$file'))
				jsonsToPrepare.push('$folder/$file');

		for (file in FileSystem.readDirectory(folder))
			if (file.startsWith('spritemap') && file.endsWith('.json'))
			{
				imagesToPrepare.push('$image/${file.substr(0, file.length - '.json'.length)}');
				jsonsToPrepare.push('$folder/$file');
			}
	}

	inline private static function preloadCharacter(char:String, ?prefixVocals:String):Null<String>
	{
		var vocals:Null<String> = null;
		try
		{
			var path:String = Paths.getPath('characters/$char.json', TEXT, null, true);
			if (!FileSystem.exists(path))
				path = Paths.getPath('characters/' + Character.DEFAULT_CHARACTER + '.json');
			var character:Dynamic = Json.parse(File.getContent(path), path);
			vocals = character.vocals_file;
			// Character reads it again, so give it this one.
			Paths.storeParsed(path, character);

			var images:Array<String> = [];
			if (character.image is String)
				images.push(character.image);
			else if (character.image != null)
				images = character.image;
			else if (character.assetPath is String) // V-Slice
				images.push((character.assetPath : String).replace('shared:', ''));

			for (image in images)
				prepareCharacterImage(image);

			// Images the character's script loads itself, like Nene's speaker, are only downloaded when asked for
			#if ON_DEMAND_ASSETS
			for (ext in ['hx', 'lua'])
			{
				final script:String = Paths.getPath('characters/$char.$ext', TEXT, null, true);
				if (!FileSystem.exists(script))
					continue;

				final paths:EReg = ~/["'](characters\/[^"'\n]+)["']/g;
				var content:String = File.getContent(script) ?? '';
				while (paths.match(content))
				{
					prepareCharacterImage(paths.matched(1));
					content = paths.matchedRight();
				}
			}
			#end

			if (prefixVocals != null && vocals != null)
			{
				songsToPrepare.push(prefixVocals + "-" + vocals + Difficulty.getSongPrefix());
				if (char == PlayState.SONG.player1)
					dontPreloadDefaultVoices = true;
			}
		}
		catch (e:Dynamic)
		{
		}
		return vocals;
	}
}
