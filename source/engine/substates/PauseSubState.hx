package substates;

import backend.WeekData;
import backend.Highscore;
import backend.Song;
import flixel.addons.transition.FlxTransitionableState;
import states.FreeplayState;
import options.OptionsState;
import effects.RetroCameraFade;
import openfl.media.Sound;

class PauseSubState extends MusicBeatSubstate
{
	var grpMenuShit:FlxTypedGroup<Alphabet>;

	var menuItems:Array<String> = [];
	var menuItemsOG:Array<String> = [
		'Resume',
		'Restart Song',
		'Chart Editor',
		'Change Difficulty',
		'Options',
		'Exit to menu'
	];
	var difficultyChoices:Array<String> = [];
	var curSelected:Int = 0;
	var pauseTweens:Array<FlxTween> = [];

	var pauseMusic:FlxSound;
	var artistInfo:FlxText;
	var practiceText:FlxText;
	var skipTimeText:FlxText;
	var skipTimeTracker:Alphabet;
	var curTime:Float = Math.max(0, Conductor.songPosition);

	var missingTextBG:FlxSprite;
	var missingText:FlxText;

	public static var songName:String = null;

	override function create()
	{
		if (Difficulty.list.length < 2)
			menuItemsOG.remove('Change Difficulty'); // No need to change difficulty if there is only one!

		if (PlayState.chartingMode)
		{
			menuItemsOG.insert(2, 'Leave Charting Mode');

			var num:Int = 0;
			if (!PlayState.instance.startingSong)
			{
				num = 1;
				menuItemsOG.insert(3, 'Skip Time');
			}
			menuItemsOG.insert(3 + num, 'End Song');
			menuItemsOG.insert(4 + num, 'Toggle Practice Mode');
			menuItemsOG.insert(5 + num, 'Toggle Botplay');
		}
		menuItems = menuItemsOG;

		for (diff in Difficulty.list)
			difficultyChoices.push(Difficulty.diffToString(diff));

		difficultyChoices.push('BACK');

		pauseMusic = createPauseMusic(() -> exists);
		FlxG.sound.list.add(pauseMusic);

		var bg:FlxSprite = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		bg.scale.set(FlxG.width, FlxG.height);
		bg.updateHitbox();
		bg.alpha = 0;
		bg.scrollFactor.set();
		add(bg);

		var levelInfo:FlxText = new FlxText(20, 15, 0, FlxStringUtil.toTitleCase(PlayState.SONG.song), 32);
		levelInfo.scrollFactor.set();
		levelInfo.setFormat(Paths.font("vcr.ttf"), 32);
		levelInfo.updateHitbox();
		add(levelInfo);

		artistInfo = new FlxText(20, 15 + 32, 0, 'Artist: ' + getArtist(), 32);
		artistInfo.scrollFactor.set();
		artistInfo.setFormat(Paths.font('vcr.ttf'), 32);
		artistInfo.updateHitbox();
		add(artistInfo);

		final diffka:String = Difficulty.diffToString(Difficulty.getByIndex());
		var levelDifficulty:FlxText = new FlxText(20, 15 + 64, 0, 'Difficulty: ' + diffka.charAt(0).toUpperCase() + diffka.substr(1), 32); //cuz..
		levelDifficulty.scrollFactor.set();
		levelDifficulty.setFormat(Paths.font('vcr.ttf'), 32);
		levelDifficulty.updateHitbox();
		add(levelDifficulty);

		var blueballedTxt:FlxText = new FlxText(20, 15 + 96, 0, PlayState.deathCounter + " Blue Balls", 32);
		blueballedTxt.scrollFactor.set();
		blueballedTxt.setFormat(Paths.font('vcr.ttf'), 32);
		blueballedTxt.updateHitbox();
		add(blueballedTxt);

		practiceText = new FlxText(20, 15 + 133, 0, "PRACTICE MODE", 32); // pushed down to clear the artist line
		practiceText.scrollFactor.set();
		practiceText.setFormat(Paths.font('vcr.ttf'), 32);
		practiceText.x = FlxG.width - (practiceText.width + 20);
		practiceText.updateHitbox();
		practiceText.visible = PlayState.instance.practiceMode;
		add(practiceText);

		var chartingText:FlxText = new FlxText(20, 15 + 101, 0, "CHARTING MODE", 32);
		chartingText.scrollFactor.set();
		chartingText.setFormat(Paths.font('vcr.ttf'), 32);
		chartingText.x = FlxG.width - (chartingText.width + 20);
		chartingText.y = FlxG.height - (chartingText.height + 20);
		chartingText.updateHitbox();
		chartingText.visible = PlayState.chartingMode;
		add(chartingText);

		blueballedTxt.alpha = 0;
		levelDifficulty.alpha = 0;
		artistInfo.alpha = 0;
		levelInfo.alpha = 0;

		levelInfo.x = FlxG.width - (levelInfo.width + 20);
		artistInfo.x = FlxG.width - (artistInfo.width + 20);
		levelDifficulty.x = FlxG.width - (levelDifficulty.width + 20);
		blueballedTxt.x = FlxG.width - (blueballedTxt.width + 20);

		pauseTweens.push(FlxTween.tween(bg, {alpha: 0.6}, 0.4, {ease: FlxEase.quartOut}));
		pauseTweens.push(FlxTween.tween(levelInfo, {alpha: 1, y: 20}, 0.4, {ease: FlxEase.quartOut, startDelay: 0.3}));
		pauseTweens.push(FlxTween.tween(artistInfo, {alpha: 1, y: artistInfo.y + 5}, 0.4,
			{ease: FlxEase.quartOut, startDelay: 0.5, onComplete: (_) -> startCharter()}));
		pauseTweens.push(FlxTween.tween(levelDifficulty, {alpha: 1, y: levelDifficulty.y + 5}, 0.4, {ease: FlxEase.quartOut, startDelay: 0.7}));
		pauseTweens.push(FlxTween.tween(blueballedTxt, {alpha: 1, y: blueballedTxt.y + 5}, 0.4, {ease: FlxEase.quartOut, startDelay: 0.9}));

		grpMenuShit = new FlxTypedGroup<Alphabet>();
		add(grpMenuShit);

		missingTextBG = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		missingTextBG.scale.set(FlxG.width, FlxG.height);
		missingTextBG.updateHitbox();
		missingTextBG.alpha = 0.6;
		missingTextBG.visible = false;
		add(missingTextBG);

		missingText = new FlxText(50, 0, FlxG.width - 100, '', 24);
		missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		missingText.scrollFactor.set();
		missingText.visible = false;
		add(missingText);

		regenMenu();
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];

		HapticUtil.vibrate(0, 0.05, 0.5, 1, MENU);
		new FlxTimer().start(0.2, (_) -> HapticUtil.vibrate(0, 0.01, 0.5, 1, MENU));

		#if FEATURE_MOBILE_CONTROLS
		addTouchPad(PlayState.chartingMode ? "LEFT_FULL" : "UP_DOWN", "A");
		addTouchPadCamera(false);
		#end

		super.create();
	}

	inline function getArtist():String
	{
		var artist:String = PlayState.SONG.artist;
		return (artist != null && artist.length > 0) ? artist : 'Unknown';
	}

	inline function getCharter():String
	{
		var charter:String = PlayState.SONG.charter;
		return (charter != null && charter.length > 0) ? charter : 'Unknown';
	}

	/**
	 * Holds the artist credit for a while, then cross-fades it into the charter credit
	 * and hands back to `startArtist`, so the two alternate for as long as the menu is open.
	 */
	function startCharter():Void
	{
		swapCredit('Charter: ' + getCharter(), startArtist);
	}

	function startArtist():Void
	{
		swapCredit('Artist: ' + getArtist(), startCharter);
	}

	function swapCredit(text:String, next:Void->Void):Void
	{
		pauseTweens.push(FlxTween.tween(artistInfo, {alpha: 0}, 0.75, {
			ease: FlxEase.quartOut,
			startDelay: 15,
			onComplete: (_) ->
			{
				artistInfo.text = text;
				artistInfo.x = FlxG.width - (artistInfo.width + 20);
				pauseTweens.push(FlxTween.tween(artistInfo, {alpha: 1}, 0.75, {ease: FlxEase.quartOut, onComplete: (_) -> next()}));
			}
		}));
	}

	/**
	 * Plays the pause song picked in the options as the menu music, once it is downloaded on the web.
	 * @param wanted Asked when it is, whether it should still play.
	 */
	public static function playSelectedMusic(volume:Float = 1, ?wanted:Void->Bool, ?callback:FlxSound->Void):Void
	{
		final selected:String = ClientPrefs.data.pauseMusic;
		final state:FlxState = FlxG.state;
		Paths.loadStreamedSoundAsync('music', Paths.formatToSongPath(selected), (music:Null<Sound>) ->
		{
			if (music == null || ClientPrefs.data.pauseMusic != selected || (wanted != null && !wanted())
				|| (FlxG.state != state && !(FlxG.state is OptionsState)))
				return;

			FlxG.sound.playMusic(music, volume);
			if (callback != null)
				callback(FlxG.sound.music);
		});
	}

	/**
	 * @param wanted Asked when the song is downloaded, whether its menu is still open.
	 */
	public static function createPauseMusic(wanted:Void->Bool):FlxSound
	{
		final sound:FlxSound = new FlxSound();
		try
		{
			final pauseSong:Null<String> = getPauseSong();
			if (pauseSong != null)
			{
				sound.volume = 0;
				Paths.loadStreamedSoundAsync('music', pauseSong, (music:Null<Sound>) ->
				{
					if (music == null || !wanted())
						return;

					sound.loadAudio(music, false, true);
					sound.play(false, FlxG.random.int(0, Std.int(sound.length / 2)));
				});
			}
		}
		catch (e:Dynamic)
		{
			trace('Failed to load Pause Song: $e');
		}
		return sound;
	}

	static function getPauseSong():Null<String>
	{
		var formattedSongName:String = (songName != null ? Paths.formatToSongPath(songName) : '');
		var formattedPauseMusic:String = Paths.formatToSongPath(ClientPrefs.data.pauseMusic);
		if (formattedSongName == 'none' || formattedPauseMusic == 'none')
			return null;

		var pauseSong:String = (formattedSongName != '') ? formattedSongName : formattedPauseMusic;
		if (pauseSong == 'breakfast')
		{
			if (PlayState.isPixelStage)
				pauseSong += "-pixel";
			else if (PlayState.instance?.boyfriend?.curCharacter.startsWith('pico'))
				pauseSong += '-pico';
		}
		return pauseSong;
	}

	/**
	 * Loads the pause music in the background, so the first pause doesn't wait for it. Streamed music needs no wait.
	 */
	public static function preloadMusic():Void
	{
		#if (ON_DEMAND_ASSETS || !lime_miniaudio)
		final pauseSong:Null<String> = getPauseSong();
		if (pauseSong == null)
			return;

		#if lime_miniaudio
		final found:Null<{key:String, file:String, mod:Bool}> = Paths.findSoundFile('music', pauseSong);
		if (found != null && !found.mod)
			backend.WebAssets.download(found.file, () -> {});
		#else
		Paths.loadSoundAsync('music', pauseSong, _ -> {});
		#end
		#end
	}

	var holdTime:Float = 0;
	var cantUnpause:Float = 0.1;
	var isLoadingNewDifficulty:Bool = false;

	override function update(elapsed:Float)
	{
		// the first update runs in the same frame the pause key was pressed
		final canUnpause:Bool = cantUnpause <= 0 && !isLoadingNewDifficulty;
		cantUnpause -= elapsed;
		if (pauseMusic.volume < 0.5)
			pauseMusic.volume += 0.01 * elapsed;

		super.update(elapsed);

		if (Funkin.controls.BACK && canUnpause)
		{
			close();
			return;
		}

		updateSkipTextStuff();
		if (Funkin.controls.UI_UP_P)
		{
			changeSelection(-1);
		}
		if (Funkin.controls.UI_DOWN_P)
		{
			changeSelection(1);
		}

		var daSelected:String = menuItems[curSelected];
		switch (daSelected)
		{
			case 'Skip Time':
				if (Funkin.controls.UI_LEFT_P)
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
					curTime -= 1000;
					holdTime = 0;
				}
				if (Funkin.controls.UI_RIGHT_P)
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
					curTime += 1000;
					holdTime = 0;
				}

				if (Funkin.controls.UI_LEFT || Funkin.controls.UI_RIGHT)
				{
					holdTime += elapsed;
					if (holdTime > 0.5)
					{
						curTime += 45000 * elapsed * (Funkin.controls.UI_LEFT ? -1 : 1);
					}

					if (curTime >= FlxG.sound.music.length)
						curTime -= FlxG.sound.music.length;
					else if (curTime < 0)
						curTime += FlxG.sound.music.length;
					updateSkipTimeText();
				}
		}

		if (Funkin.controls.ACCEPT && canUnpause)
		{
			HapticUtil.vibrate(0, 0.05, 1, 1, MENU);
			if (menuItems == difficultyChoices)
			{
				try
				{
					if (menuItems.length - 1 != curSelected && difficultyChoices.contains(daSelected))
					{
						var name:String = PlayState.SONG.song;
						var poop = Highscore.formatSong(name, curSelected);
						// Stay on the same mix if it has this difficulty.
						final mix:Null<String> = PlayState.SONG.variant;
						var folder:String = name;
						if (mix?.length > 0 && Paths.fileExists('data/${Paths.formatToSongPath(name)}/$mix/$poop.json', TEXT))
							folder = '$name/$mix';
						isLoadingNewDifficulty = true;
						Song.loadFromJsonAsync(poop, folder, (song:SwagSong) ->
						{
							PlayState.SONG = song;
							PlayState.storyDifficulty = curSelected;
							Funkin.resetState();
							FlxG.sound.music.volume = 0;
							PlayState.changedDifficulty = true;
							PlayState.chartingMode = false;
						}, (error:Dynamic) ->
						{
							trace('ERROR! Could not load chart: $error');
							isLoadingNewDifficulty = false;
						});
						return;
					}
				}
				catch (e:Dynamic)
				{
					isLoadingNewDifficulty = false;
					trace('ERROR! $e');

					var errorStr:String = e.toString();
					if (errorStr.startsWith('[file_contents,assets/data/'))
						errorStr = 'Missing file: ' + errorStr.substring(27, errorStr.length - 1); // Missing chart
					missingText.text = 'ERROR WHILE LOADING CHART:\n$errorStr';
					missingText.screenCenter(Y);
					missingText.visible = true;
					missingTextBG.visible = true;
					FlxG.sound.play(Paths.sound('cancelMenu'));

					super.update(elapsed);
					return;
				}

				menuItems = menuItemsOG;
				regenMenu();
			}

			switch (daSelected)
			{
				case "Resume":
					close();
				case 'Change Difficulty':
					menuItems = difficultyChoices;
					deleteSkipTimeText();
					regenMenu();
				case 'Toggle Practice Mode':
					PlayState.instance.practiceMode = !PlayState.instance.practiceMode;
					PlayState.changedDifficulty = true;
					practiceText.visible = PlayState.instance.practiceMode;
				case "Restart Song":
					restartSong();
					close();
				case 'Chart Editor':
					PlayState.instance.openChartEditor();
					close();
				case "Leave Charting Mode":
					restartSong();
					close();
					PlayState.chartingMode = false;
				case 'Skip Time':
					if (curTime < Conductor.songPosition)
					{
						PlayState.startOnTime = curTime;
						restartSong(true);
					}
					else
					{
						if (curTime != Conductor.songPosition)
						{
							PlayState.instance.clearNotesBefore(curTime);
							PlayState.instance.setSongTime(curTime);
						}
						close();
					}
				case 'End Song':
					close();
					PlayState.instance.notes.clear();
					PlayState.instance.unspawnNotes = [];
					PlayState.instance.finishSong(true);
				case 'Toggle Botplay':
					PlayState.instance.cpuControlled = !PlayState.instance.cpuControlled;
					PlayState.changedDifficulty = true;
					PlayState.instance.botplayTxt.visible = PlayState.instance.cpuControlled;
					PlayState.instance.botplayTxt.alpha = 1;
					PlayState.instance.botplaySine = 0;
				case 'Options':
					PlayState.instance.paused = PlayState.instance.closedFromPause = true; // For lua
					PlayState.instance.vocals.volume = 0;
					Funkin.switchState(OptionsState);
					if (ClientPrefs.data.pauseMusic != 'None')
					{
						final volume:Float = pauseMusic.volume;
						final time:Float = pauseMusic.time;
						playSelectedMusic(volume, (music:FlxSound) ->
						{
							FlxTween.tween(music, {volume: 1}, 0.8);
							music.time = time;
						});
					}
					OptionsState.onPlayState = true;
					close();
				case "Exit to menu":
					#if FEATURE_DISCORD_RPC DiscordClient.resetClientID(); #end
					PlayState.deathCounter = 0;
					PlayState.seenCutscene = false;

					Mods.loadTopMod();
					if (PlayState.isStoryMode)
						Funkin.switchState(states.StoryMenuState);
					else
						Funkin.switchState(FreeplayState);
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
					PlayState.changedDifficulty = false;
					PlayState.chartingMode = false;
					FlxG.camera.followLerp = 0;
					PlayState.instance.vocals.destroy();
					PlayState.instance.opponentVocals.destroy();
			}
		}

		#if FEATURE_MOBILE_CONTROLS
		if (touchPad == null) // sometimes it dosent add the vpad, hopefully this fixes it
		{
			addTouchPad(PlayState.chartingMode ? "LEFT_FULL" : "UP_DOWN", "A");
			addTouchPadCamera(false);
		}
		#end
	}

	function deleteSkipTimeText()
	{
		if (skipTimeText != null)
		{
			skipTimeText.kill();
			remove(skipTimeText);
			skipTimeText.destroy();
		}
		skipTimeText = null;
		skipTimeTracker = null;
	}

	public static function restartSong(noTrans:Bool = false)
	{
		PlayState.instance.paused = PlayState.instance.closedFromPause = true; // For lua
		FlxG.sound.music.volume = 0;
		PlayState.instance.vocals.volume = 0;

		if (PlayState.isPixelStage && !noTrans)
		{
			for (cam in FlxG.cameras.list)
				RetroCameraFade.fadeToBlack(cam, 10, 2);
			new FlxTimer().start(2, function(_)
			{
				FlxTransitionableState.skipNextTransIn = true;
				FlxTransitionableState.skipNextTransOut = true;
				Funkin.resetState();
			});
		}
		else
		{
			if (noTrans)
			{
				FlxTransitionableState.skipNextTransIn = true;
				FlxTransitionableState.skipNextTransOut = true;
			}
			Funkin.resetState();
		}
	}

	override function destroy()
	{
		for (tween in pauseTweens)
			if (tween != null)
				tween.cancel();
		pauseTweens = null;

		FlxG.sound.list.remove(pauseMusic);
		pauseMusic.destroy();

		super.destroy();
	}

	function changeSelection(change:Int = 0):Void
	{
		curSelected += change;

		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		if (curSelected < 0)
			curSelected = menuItems.length - 1;
		if (curSelected >= menuItems.length)
			curSelected = 0;

		callOnScripts('onChangeSelection');

		var bullShit:Int = 0;

		for (item in grpMenuShit.members)
		{
			item.targetY = bullShit - curSelected;
			bullShit++;

			item.alpha = 0.6;
			// item.setGraphicSize(Std.int(item.width * 0.8));

			if (item.targetY == 0)
			{
				item.alpha = 1;
				// item.setGraphicSize(Std.int(item.width));

				if (item == skipTimeTracker)
				{
					curTime = Math.max(0, Conductor.songPosition);
					updateSkipTimeText();
				}
			}
		}
		missingText.visible = false;
		missingTextBG.visible = false;
	}

	function regenMenu():Void
	{
		for (i in 0...grpMenuShit.members.length)
		{
			var obj = grpMenuShit.members[0];
			obj.kill();
			grpMenuShit.remove(obj, true);
			obj.destroy();
		}

		for (i in 0...menuItems.length)
		{
			var item = new Alphabet(90, 320, menuItems[i], true);
			item.isMenuItem = true;
			item.targetY = i;
			grpMenuShit.add(item);

			if (menuItems[i] == 'Skip Time')
			{
				skipTimeText = new FlxText(0, 0, 0, '', 64);
				skipTimeText.setFormat(Paths.font("vcr.ttf"), 64, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				skipTimeText.scrollFactor.set();
				skipTimeText.borderSize = 2;
				skipTimeTracker = item;
				add(skipTimeText);

				updateSkipTextStuff();
				updateSkipTimeText();
			}
		}
		curSelected = 0;
		changeSelection();
	}

	function updateSkipTextStuff()
	{
		if (skipTimeText == null || skipTimeTracker == null)
			return;

		skipTimeText.x = skipTimeTracker.x + skipTimeTracker.width + 60;
		skipTimeText.y = skipTimeTracker.y;
		skipTimeText.visible = (skipTimeTracker.alpha >= 1);
	}

	function updateSkipTimeText()
	{
		skipTimeText.text = FlxStringUtil.formatTime(Math.max(0, Math.floor(curTime / 1000)), false)
			+ ' / '
			+ FlxStringUtil.formatTime(Math.max(0, Math.floor(FlxG.sound.music.length / 1000)), false);
	}
}
