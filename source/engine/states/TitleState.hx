package states;

import flixel.input.keyboard.FlxKey;
import flixel.graphics.frames.FlxFrame;
import flixel.group.FlxGroup;
import flixel.input.gamepad.FlxGamepad;
import shaders.ColorSwap;
import states.MainMenuState;

typedef TitleData =
{
	titlex:Float,
	titley:Float,
	startx:Float,
	starty:Float,
	gfx:Float,
	gfy:Float,
	backgroundSprite:String,
	bpm:Float
}

class TitleState extends MusicBeatState
{
	public static var muteKeys:Array<FlxKey> = [FlxKey.ZERO];
	public static var volumeDownKeys:Array<FlxKey> = [FlxKey.NUMPADMINUS, FlxKey.MINUS];
	public static var volumeUpKeys:Array<FlxKey> = [FlxKey.NUMPADPLUS, FlxKey.PLUS];

	public static var showIntro:Bool = false;

	public static var ignoreCopy:Bool = false;

	var blackScreen:FlxSprite;
	var credGroup:FlxGroup;
	var credTextShit:Alphabet;
	var textGroup:FlxGroup;
	var spongebobCri:FlxSprite;

	var titleTextColors:Array<FlxColor> = [0xFF33FFFF, 0xFF3333CC];
	var titleTextAlphas:Array<Float> = [1, .64];

	var curWacky:Array<String> = [];

	var wackyImage:FlxSprite;

	var titleJSON:TitleData;

	public static var updateVersion:String = '';

	override public function create():Void
	{
		curWacky = FlxG.random.getObject(getIntroTextShit());

		super.create();

		// IGNORE THIS!!!
		titleJSON = Json.parse(Paths.getTextFromFile('images/gfDanceTitle.json'), 'images/gfDanceTitle.json');

		startIntro();
	}

	var logoBl:FlxSprite;
	var gfDance:FlxSprite;
	var danceLeft:Bool = false;
	var titleText:FlxSprite;

	/**
	 * The "Press Enter to Begin" text. `titleText` is whichever of it and `touchTitleText` is shown.
	 */
	var keyTitleText:FlxSprite;

	#if FEATURE_MOBILE_CONTROLS
	/**
	 * Funkin's "Tap to Begin" text, shown after a touch until a key or a button is pressed.
	 */
	var touchTitleText:Null<FlxAnimate>;

	/**
	 * Whether the touch text was shown last, kept for the next time the title is opened.
	 */
	static var touchTitle:Null<Bool> = null;
	#end
	var swagShader:ColorSwap = null;

	function startIntro()
	{
		if (showIntro)
		{
			if (FlxG.sound.music == null)
			{
				FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
			}
		}

		Conductor.bpm = titleJSON.bpm;
		persistentUpdate = true;

		var bg:FlxSprite = new FlxSprite();
		bg.antialiasing = ClientPrefs.data.antialiasing;

		if (titleJSON.backgroundSprite != null && titleJSON.backgroundSprite.length > 0 && titleJSON.backgroundSprite != "none")
		{
			bg.loadGraphic(Paths.image(titleJSON.backgroundSprite));
		}
		else
		{
			bg.makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		}

		// bg.setGraphicSize(Std.int(bg.width * 0.6));
		// bg.updateHitbox();
		add(bg);

		logoBl = new FlxSprite(titleJSON.titlex, titleJSON.titley);
		logoBl.frames = Paths.getSparrowAtlas('logoBumpin');
		logoBl.antialiasing = ClientPrefs.data.antialiasing;

		logoBl.animation.addByPrefix('bump', 'logo bumpin', 24, false);
		logoBl.animation.play('bump');
		logoBl.updateHitbox();
		// logoBl.screenCenter();
		// logoBl.color = FlxColor.BLACK;

		if (ClientPrefs.data.shaders)
			swagShader = new ColorSwap();
		gfDance = new FlxSprite(titleJSON.gfx, titleJSON.gfy);
		gfDance.antialiasing = ClientPrefs.data.antialiasing;
		gfDance.frames = Paths.getSparrowAtlas('gfDanceTitle');
		gfDance.animation.addByIndices('danceLeft', 'gfDance', [30, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14], "", 24, false);
		gfDance.animation.addByIndices('danceRight', 'gfDance', [15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29], "", 24, false);

		add(gfDance);
		add(logoBl);
		if (swagShader != null)
		{
			gfDance.shader = swagShader.shader;
			logoBl.shader = swagShader.shader;
		}

		// Funkin's texture atlas, unless a mod has its own titleEnter
		if (!hasModTitleEnter() && Paths.isTextureAtlas('title-screen-text'))
		{
			newTitle = false;
			titleText = makeAtlasTitleText(titleJSON.startx, titleJSON.starty, 'title-screen-text');
		}
		else
		{
			titleText = new FlxSprite(titleJSON.startx, titleJSON.starty);
			titleText.frames = Paths.getSparrowAtlas('titleEnter');
			var animFrames:Array<FlxFrame> = [];
			@:privateAccess {
				titleText.animation.findByPrefix(animFrames, "ENTER IDLE");
				titleText.animation.findByPrefix(animFrames, "ENTER FREEZE");
			}

			if (animFrames.length > 0)
			{
				newTitle = true;

				titleText.animation.addByPrefix('idle', "ENTER IDLE", 24);
				titleText.animation.addByPrefix('press', ClientPrefs.data.flashing ? "ENTER PRESSED" : "ENTER FREEZE", 24);
			}
			else
			{
				newTitle = false;

				titleText.animation.addByPrefix('idle', "Press Enter to Begin", 24);
				titleText.animation.addByPrefix('press', "ENTER PRESSED", 24);
			}

			titleText.animation.play('idle');
			titleText.updateHitbox();
		}

		// titleText.screenCenter(X);
		add(titleText);
		keyTitleText = titleText;

		#if FEATURE_MOBILE_CONTROLS
		if (Paths.isTextureAtlas('title-screen-text-mobile'))
		{
			// Funkin's mobile text sits 50 pixels further left to be centered.
			touchTitleText = makeAtlasTitleText(titleJSON.startx - 50, titleJSON.starty, 'title-screen-text-mobile');
			add(touchTitleText);

			setTouchTitle(touchTitle ?? TouchUtil.detected);
		}
		#end

		// FlxTween.tween(logoBl, {y: logoBl.y + 50}, 0.6, {ease: FlxEase.quadInOut, type: PINGPONG});
		// FlxTween.tween(logo, {y: logoBl.y + 50}, 0.6, {ease: FlxEase.quadInOut, type: PINGPONG, startDelay: 0.1});

		credGroup = new FlxGroup();
		add(credGroup);
		textGroup = new FlxGroup();

		blackScreen = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		credGroup.add(blackScreen);

		credTextShit = new Alphabet(0, 0, "", true);
		credTextShit.screenCenter();

		// credTextShit.alignment = CENTER;

		credTextShit.visible = false;

		spongebobCri = new FlxSprite(0, FlxG.height * 0.52).loadGraphic(Paths.image('spong'));
		add(spongebobCri);
		spongebobCri.visible = false;
		spongebobCri.setGraphicSize(Std.int(spongebobCri.width * 0.8));
		spongebobCri.updateHitbox();
		spongebobCri.screenCenter(X);
		spongebobCri.antialiasing = ClientPrefs.data.antialiasing;

		callOnScripts('onStartIntro');

		if (!showIntro)
			skipIntro();
		else
			showIntro = false;

		Paths.clearUnusedMemory();
		// credGroup.add(credTextShit);
	}

	function getIntroTextShit():Array<Array<String>>
	{
		var firstArray:Array<String> = Mods.mergeAllTextsNamed('data/introText.txt', Paths.getPreloadPath());
		var swagGoodArray:Array<Array<String>> = [];

		for (i in firstArray)
		{
			swagGoodArray.push(i.split('--'));
		}

		return swagGoodArray;
	}

	var transitioning:Bool = false;

	private static var playJingle:Bool = false;

	var newTitle:Bool = false;
	var titleTimer:Float = 0;

	override function update(elapsed:Float)
	{
		if (FlxG.sound.music != null)
			Conductor.songPosition = FlxG.sound.music.time;
		// FlxG.watch.addQuick('amp', FlxG.sound.music.amplitude);

		#if FEATURE_MOBILE_CONTROLS
		// The text follows what was used last, so a keyboard or a controller brings back "Press Enter".
		if (touchTitleText != null && !transitioning)
		{
			if (TouchUtil.justPressed)
				setTouchTitle(true);
			else if (FlxG.keys.justPressed.ANY || FlxG.gamepads.anyJustPressed(ANY))
				setTouchTitle(false);
		}
		#end

		var pressedEnter:Bool = FlxG.keys.justPressed.ENTER || Funkin.controls.ACCEPT;

		#if FEATURE_MOBILE_CONTROLS
		for (touch in FlxG.touches.list)
		{
			if (touch.justPressed)
			{
				pressedEnter = true;
			}
		}
		#end

		var gamepad:FlxGamepad = FlxG.gamepads.lastActive;

		if (gamepad != null)
		{
			if (gamepad.justPressed.START)
				pressedEnter = true;

			if (gamepad.justPressed.B)
				pressedEnter = true;
		}

		if (newTitle)
		{
			titleTimer += FlxMath.bound(elapsed, 0, 1);
			if (titleTimer > 2)
				titleTimer -= 2;
		}

		if (!transitioning && skippedIntro)
		{
			if (newTitle && !pressedEnter && titleText == keyTitleText)
			{
				var timer:Float = titleTimer;
				if (timer >= 1)
					timer = (-timer) + 2;

				timer = FlxEase.quadInOut(timer);

				titleText.color = FlxColor.interpolate(titleTextColors[0], titleTextColors[1], timer);
				titleText.alpha = FlxMath.lerp(titleTextAlphas[0], titleTextAlphas[1], timer);
			}

			if (pressedEnter)
			{
				titleText.color = FlxColor.WHITE;
				titleText.alpha = 1;

				if (titleText != null)
					titleText.animation.play('press');

				FlxG.camera.flash(ClientPrefs.data.flashing ? FlxColor.WHITE : 0x4CFFFFFF, 1);
				FlxG.sound.play(Paths.sound('confirmMenu'), 0.7);
				HapticUtil.vibrate(0.1, 0.5, 0.5, 1, MENU);

				transitioning = true;
				// FlxG.sound.music.stop();

				new FlxTimer().start(1, function(tmr:FlxTimer)
				{
					Funkin.switchState(MainMenuState);
				});
				// FlxG.sound.play(Paths.music('titleShoot'), 0.7);
			}
		}

		if (pressedEnter && !skippedIntro)
		{
			skipIntro();
		}

		if (swagShader != null)
		{
			if (Funkin.controls.UI_LEFT)
				swagShader.hue -= elapsed * 0.1;
			if (Funkin.controls.UI_RIGHT)
				swagShader.hue += elapsed * 0.1;
		}

		super.update(elapsed);
	}

	function makeAtlasTitleText(x:Float, y:Float, key:String):FlxAnimate
	{
		final text:FlxAnimate = new FlxAnimate(x, y);
		text.frames = Paths.getTextureAtlas(key, null, {cacheOnLoad: true});
		text.anim.addByFrameLabel('idle', "Idle", 24);
		text.anim.addByFrameLabel('press', "Confirm", 24);
		text.antialiasing = ClientPrefs.data.antialiasing;
		text.anim.play('idle');
		text.updateHitbox();
		return text;
	}

	function hasModTitleEnter():Bool
	{
		#if FEATURE_MODS
		return FileSystem.exists(Paths.modsXml('titleEnter'));
		#else
		return false;
		#end
	}

	#if FEATURE_MOBILE_CONTROLS
	function setTouchTitle(touch:Bool):Void
	{
		if (touchTitleText == null)
			return;

		touchTitle = touch;
		keyTitleText.visible = !touch;
		touchTitleText.visible = touch;
		titleText = touch ? touchTitleText : keyTitleText;
	}
	#end

	function createCoolText(textArray:Array<String>, ?offset:Float = 0)
	{
		for (i in 0...textArray.length)
		{
			var money:Alphabet = new Alphabet(0, 0, textArray[i], true);
			money.screenCenter(X);
			money.y += (i * 60) + 200 + offset;
			if (credGroup != null && textGroup != null)
			{
				credGroup.add(money);
				textGroup.add(money);
			}
		}
	}

	function addMoreText(text:String, ?offset:Float = 0)
	{
		if (textGroup != null && credGroup != null)
		{
			HapticUtil.vibrate(0.1, 0.1, 0.5, 1, MENU);

			var coolText:Alphabet = new Alphabet(0, 0, text, true);
			coolText.screenCenter(X);
			coolText.y += (textGroup.length * 60) + 200 + offset;
			credGroup.add(coolText);
			textGroup.add(coolText);
		}
	}

	function deleteCoolText()
	{
		while (textGroup.members.length > 0)
		{
			credGroup.remove(textGroup.members[0], true);
			textGroup.remove(textGroup.members[0], true);
		}
	}

	private var sickBeats:Int = 0;

	override function beatHit()
	{
		super.beatHit();

		if (logoBl != null)
			logoBl.animation.play('bump', true);

		if (gfDance != null)
		{
			danceLeft = !danceLeft;
			if (danceLeft)
				gfDance.animation.play('danceRight');
			else
				gfDance.animation.play('danceLeft');
		}

		if (!skippedIntro)
		{
			sickBeats++;
			switch (sickBeats)
			{
				case 1:
					// FlxG.sound.music.stop();
					FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
					FlxG.sound.music.fadeIn(4, 0, 0.7);
				case 2:
					createCoolText(['Shadow Engine by'], 40);
				case 4:
					addMoreText('Homura', 40);
					addMoreText('Karim', 40);
				case 5:
					deleteCoolText();
				case 6:
					createCoolText(['Not associated', 'with'], -40);
				case 8:
					addMoreText('your mom', -40);
					spongebobCri.visible = true;
				case 9:
					deleteCoolText();
					spongebobCri.visible = false;
				case 10:
					createCoolText([curWacky[0]]);
				case 12:
					addMoreText(curWacky[1]);
				case 13:
					deleteCoolText();
				case 14:
					addMoreText('Friday');
				case 15:
					addMoreText('Night');
				case 16:
					addMoreText('Funkin'); // credTextShit.text += '\nFunkin';

				case 17:
					skipIntro();
			}
		}
	}

	var skippedIntro:Bool = false;
	var increaseVolume:Bool = false;

	function skipIntro():Void
	{
		if (!skippedIntro)
		{
			remove(spongebobCri);
			remove(credGroup);
			FlxG.camera.flash(FlxColor.WHITE, 4);
			skippedIntro = true;
			callOnScripts('onSkipIntro');
		}
	}
}
