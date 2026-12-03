package options;

import states.MainMenuState;
import backend.StageData;
import flixel.addons.transition.FlxTransitionableState;
import mobile.substates.MobileControlSelectSubState;
import backend.ui.ShadowStyle;
import options.*;
#if FEATURE_MULTITHREADING
#end

class OptionsState extends MusicBeatState
{
	var options:Array<String> = [
		'Note Colors',
		'Controls',
		'Adjust Delay and Combo',
		'Graphics',
		'Visuals and UI',
		'Gameplay',
		#if (mobile || FEATURE_MOBILE_CONTROLS)
		'Mobile'
		#end
	];
	private var grpOptions:FlxTypedGroup<Alphabet>;

	private static var curSelected:Int = 0;
	public static var menuBG:FlxSprite;
	public static var onPlayState:Bool = false;

	var tipText:FlxText;

	// Which key goes to the mobile controls menu depends on whether touch is detected, which can change while
	// this is open (the web build only knows after the first touch), so it is checked every frame
	function getMobileText():String
	{
		#if FEATURE_MOBILE_CONTROLS
		final mobileKey:String = Funkin.controls.mobileC ? #if android 'X' #else 'C' #end : 'CTRL';
		return 'Press ${mobileKey} to Go Mobile Controls Menu';
		#else
		return '';
		#end
	}

	function openSelectedSubstate(label:String)
	{
		persistentUpdate = false;
		#if FEATURE_MOBILE_CONTROLS
		if (label != "Adjust Delay and Combo")
			removeTouchPad(); // because Adjust Delay and Combo is not a substate
		#end
		switch (label)
		{
			case 'Note Colors':
				if (ClientPrefs.data.disableRGBNotes)
					switchSubState(NotesSubStateOld);
				else
					switchSubState(NotesSubState);
			case 'Controls':
				switchSubState(ControlsSubState);
			case 'Graphics':
				switchSubState(GraphicsSettingsSubState);
			case 'Visuals and UI':
				switchSubState(VisualsUISubState);
			case 'Gameplay':
				switchSubState(GameplaySettingsSubState);
			case 'Adjust Delay and Combo':
				StageData.forceNextDirectory = 'week1';
				LoadingState.loadAndSwitchState(NoteOffsetState);
			#if (mobile || FEATURE_MOBILE_CONTROLS)
			case 'Mobile':
				switchSubState(mobile.options.MobileSettingsSubState);
			#end
		}
	}

	var selectorLeft:Alphabet;
	var selectorRight:Alphabet;

	override function create()
	{
		#if FEATURE_DISCORD_RPC
		DiscordClient.changePresence("Options Menu", null);
		#end

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.color = 0xFFea71fd;
		bg.updateHitbox();
		bg.screenCenter();
		add(bg);

		var tipY:Int = FlxG.height - 24;

		tipText = new FlxText(150, tipY, 0, getMobileText(), 16);
		tipText.setFormat(Paths.font("vcr.ttf"), 17, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		tipText.borderSize = 1.25;
		tipText.scrollFactor.set();
		tipText.antialiasing = ClientPrefs.data.antialiasing;
		add(tipText);

		grpOptions = new FlxTypedGroup<Alphabet>();
		add(grpOptions);

		for (i in 0...options.length)
		{
			var optionText:Alphabet = new Alphabet(0, 0, options[i], true);
			optionText.screenCenter();
			optionText.y += (100 * (i - (options.length / 2))) + 50;
			grpOptions.add(optionText);
		}

		selectorLeft = new Alphabet(0, 0, '>', true);
		add(selectorLeft);
		selectorRight = new Alphabet(0, 0, '<', true);
		add(selectorRight);

		changeSelection();
		ClientPrefs.saveSettings();

		#if FEATURE_MOBILE_CONTROLS
		addTouchPad("UP_DOWN", #if android "A_B_X_Y" #else "A_B_C" #end);
		#end

		// Streamed music needs no wait
		#if !lime_miniaudio
		for (i in VisualsUISubState.pauseMusics)
			if (i.toLowerCase() != "none")
				Paths.loadSoundAsync('music', Paths.formatToSongPath(i), _ -> {});
		#end

		super.create();
	}

	override function closeSubState()
	{
		super.closeSubState();
		#if FEATURE_DISCORD_RPC
		DiscordClient.changePresence("Options Menu", null);
		#end
		ClientPrefs.saveSettings();
		ClientPrefs.loadPrefs();
		ShadowStyle.applySavedTheme();
		#if FEATURE_MOBILE_CONTROLS
		removeTouchPad();
		addTouchPad("UP_DOWN", #if android "A_B_X_Y" #else "A_B_C" #end);
		#end
		persistentUpdate = true;
	}

	var exiting:Bool = false;

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		#if FEATURE_MOBILE_CONTROLS
		final mobileText:String = getMobileText();
		if (tipText.text != mobileText)
			tipText.text = mobileText;
		#end

		if (!exiting)
		{
			if (Funkin.controls.UI_UP_P)
			{
				changeSelection(-1);
			}
			if (Funkin.controls.UI_DOWN_P)
			{
				changeSelection(1);
			}

			#if FEATURE_MOBILE_CONTROLS
			if ((#if android touchPad.buttonX.justPressed #else touchPad.buttonC.justPressed #end || FlxG.keys.justPressed.CONTROL))
			{
				persistentUpdate = false;
				switchSubState(MobileControlSelectSubState);
			}
			#end

			if (Funkin.controls.BACK)
			{
				exiting = true;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				if (onPlayState)
				{
					StageData.loadDirectory(PlayState.SONG);
					LoadingState.loadAndSwitchState(PlayState);
					FlxG.sound.music.volume = 0;
				}
				else
					Funkin.switchState(MainMenuState);
			}
			else if (Funkin.controls.ACCEPT)
				openSelectedSubstate(options[curSelected]);
		}
	}

	function changeSelection(change:Int = 0)
	{
		curSelected += change;
		if (curSelected < 0)
			curSelected = options.length - 1;
		if (curSelected >= options.length)
			curSelected = 0;

		var bullShit:Int = 0;

		for (item in grpOptions.members)
		{
			item.targetY = bullShit - curSelected;
			bullShit++;

			item.alpha = 0.6;
			if (item.targetY == 0)
			{
				item.alpha = 1;
				selectorLeft.x = item.x - 63;
				selectorLeft.y = item.y;
				selectorRight.x = item.x + item.width + 15;
				selectorRight.y = item.y;
			}
		}
		FlxG.sound.play(Paths.sound('scrollMenu'));
	}

	override function destroy()
	{
		ClientPrefs.loadPrefs();
		ShadowStyle.applySavedTheme();
		super.destroy();
	}
}
