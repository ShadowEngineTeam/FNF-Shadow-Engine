package cutscenes;

import backend.EaseUtil;
import effects.RetroCameraFade;
import flixel.addons.display.FlxBackdrop;
import flixel.addons.text.FlxTypeText;
import objects.Character;

private typedef PixelDialogueLine =
{
	var speaker:String;
	var speakerAnimation:String;
	var box:String;
	var boxAnimation:String;
	var text:Array<String>;
	@:optional var speed:Null<Float>;
	@:optional var sounds:Array<String>;
}

private typedef PixelDialogueGraphic =
{
	var sprite:Character;
	var data:Dynamic;
}

class DialogueBox extends FlxSpriteGroup
{
	public static function readConversation(song:String, name:String, erect:Bool):Null<Dynamic>
	{
		final folder:String = Paths.formatToSongPath(song);
		final names:Array<String> = erect ? [name + '-erect', name] : [name];
		for (file in names)
		{
			final base:String = 'data/$folder/$file';
			var path:String = Paths.getPath(base + '.json', TEXT, null, true);
			if (!ClientPrefs.data.naughtyness)
			{
				final censored:String = Paths.getPath(base + '-censored.json', TEXT, null, true);
				if (FileSystem.exists(censored))
					path = censored;
			}
			final data:Null<Dynamic> = readJson(path);
			if (data != null && data.dialogue is Array && data.dialogue.length > 0
				&& data.dialogue[0]?.speaker is String && data.dialogue[0]?.box is String)
				return data;
		}
		return null;
	}

	public static function readGraphic(name:String, box:Bool = false):Null<Dynamic>
	{
		final folder:String = box ? 'images/dialogueCharacter/box' : 'images/dialogueCharacter';
		return readJson(Paths.getPath('$folder/$name.json', TEXT, null, true));
	}

	static function readJson(path:String):Null<Dynamic>
	{
		if (!FileSystem.exists(path))
			return null;
		try
		{
			final text:Null<String> = File.getContent(path);
			return text == null ? null : Json.parse(text, path);
		}
		catch (error:haxe.Exception)
		{
			trace('Could not read dialogue data from $path: ${error.message}');
			return null;
		}
	}

	public var finishThing:Void->Void;

	final game:PlayState;
	final lines:Array<PixelDialogueLine>;
	final portraits:Map<String, PixelDialogueGraphic> = [];
	final boxes:Map<String, PixelDialogueGraphic> = [];
	final textSounds:Map<String, FlxSound> = [];
	final backdrop:FlxBackdrop;
	final dialogueText:FlxTypeText;
	final backdropAlpha:Float;
	final backdropFade:Float;
	final musicFade:Float;
	final outroFade:Float;
	var dialogueMusic:FlxSound;
	var backdropTween:FlxTween;
	var startCover:FlxSprite;
	var timer:FlxTimer;
	var currentBox:PixelDialogueGraphic;
	var nextLineIndex:Int = 0;
	var acceptingInput:Bool = false;
	var introCameraFading:Bool = false;
	var ending:Bool = false;
	var textStarted:Bool = false;
	var lineComplete:Bool = false;
	var lineSpeed:Float = 1;

	public function new(game:PlayState, data:Dynamic)
	{
		super();
		this.game = game;
		lines = data.dialogue;
		cameras = [game.camOther];

		backdropFade = data.backdrop?.fadeTime ?? 1;
		musicFade = data.music?.fadeTime ?? 1;
		outroFade = data.outro?.fadeTime ?? 1;
		final color:FlxColor = FlxColor.fromString(data.backdrop?.color ?? '#BFB3DFD8') ?? FlxColor.WHITE;
		backdropAlpha = color.alphaFloat;
		backdrop = new FlxBackdrop();
		final backdropAsset:String = data.backdrop?.asset;
		if (data.backdrop?.type != 'solid' && backdropAsset != null && backdropAsset != '')
			backdrop.loadGraphic(Paths.image(backdropAsset));
		else
			backdrop.makeGraphic(FlxG.width, FlxG.height);
		backdrop.color = color;
		backdrop.alpha = 0;
		add(backdrop);

		for (line in lines)
			loadGraphicForDialogue(portraits, line.speaker, false);
		for (line in lines)
			loadGraphicForDialogue(boxes, line.box, true);

		dialogueText = new FlxTypeText();
		add(dialogueText);
		final musicAsset:String = data.music?.asset;
		if (musicAsset != null && musicAsset != '')
		{
			FlxG.sound.playMusic(Paths.music(musicAsset), 0, data.music.looped == true);
			dialogueMusic = FlxG.sound.music;
			dialogueMusic.pause();
		}
	}

	function loadGraphicForDialogue(graphics:Map<String, PixelDialogueGraphic>, name:String, box:Bool):Void
	{
		if (name == null || graphics.exists(name))
			return;
		final data:Dynamic = readGraphic(name, box);
		if (data == null)
			return;
		final sprite:Character = new Character(0, 0, 'blank');
		sprite.loadCharacterFile(data);
		sprite.alpha = 0;
		add(sprite);
		graphics.set(name, {sprite: sprite, data: data});
	}

	public function start(fadeIn:Bool):Void
	{
		if (!fadeIn)
		{
			timer = new FlxTimer().start(1, (_) -> startDialogue());
			return;
		}
		startCover = new FlxSprite(-20, -20).makeGraphic(Std.int(FlxG.width * 1.5), Std.int(FlxG.height * 1.5), FlxColor.BLACK);
		add(startCover);
		timer = new FlxTimer().start(0.25, (_) ->
		{
			remove(startCover, true);
			startCover = FlxDestroyUtil.destroy(startCover);
			introCameraFading = true;
			timer = RetroCameraFade.fadeBlack(game.camGame, 12, 2, startDialogue);
		});
	}

	function startDialogue():Void
	{
		introCameraFading = false;
		acceptingInput = true;
		backdropTween = FlxTween.tween(backdrop, {alpha: backdropAlpha}, backdropFade, {ease: EaseUtil.stepped(10)});
		if (dialogueMusic != null)
			dialogueMusic.fadeIn(musicFade, 0, 1);
		showNextLine();
		game.callOnScripts('onDialogueStart');
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (!acceptingInput)
			return;

		var advance:Bool = FlxG.keys.justPressed.ENTER || Funkin.controls.ACCEPT;
		#if FEATURE_MOBILE_CONTROLS
		for (touch in FlxG.touches.list)
			if (touch.justPressed)
				advance = true;
		#end
		if (!advance)
			return;
		final clickSound:String = currentBox?.data.clickSound;
		FlxG.sound.play(Paths.sound(clickSound ?? 'weeb/textboxClick'), clickSound != null ? 0.6 : 0.8);
		if (!lineComplete)
		{
			beginLineText();
			dialogueText.skip();
		}
		else if (nextLineIndex == lines.length)
			finishDialogue();
		else
		{
			showNextLine();
			currentBox?.sprite.playAnim('click');
		}
	}

	function showNextLine():Void
	{
		final line:PixelDialogueLine = lines[nextLineIndex];
		lineComplete = textStarted = false;
		lineSpeed = line.speed ?? 1;
		dialogueText.resetText(line.text?.join('\n') ?? '');
		dialogueText.completeCallback = completeLine;

		final portrait:Null<PixelDialogueGraphic> = portraits.get(line.speaker);
		for (entry in portraits)
			entry.sprite.alpha = entry == portrait ? 1 : 0;
		if (portrait != null)
		{
			portrait.sprite.anim.play(line.speakerAnimation);
			positionGraphic(portrait.sprite);
		}

		currentBox = boxes.get(line.box);
		for (entry in boxes)
		{
			entry.sprite.alpha = entry == currentBox ? 1 : 0;
			entry.sprite.anim.onFinish.removeAll();
		}
		formatText(currentBox?.data.text, line.sounds);
		if (currentBox != null)
		{
			final sprite:Character = currentBox.sprite;
			sprite.anim.play(line.boxAnimation, true);
			positionGraphic(sprite);
			if (sprite.isAnimationNull() || sprite.isAnimationFinished())
				beginLineText();
			else
				sprite.anim.onFinish.addOnce((_) -> beginLineText());
			sprite.anim.onFinish.add((animation:String) ->
			{
				if ((animation == 'click' || animation == 'angrySenpai') && sprite.animOffsets.exists('next'))
					sprite.playAnim('next');
				else if (animation == 'sentenceEnd')
					sprite.playAnim('wait');
			});
		}
		else
			beginLineText();

		game.callOnScripts('onNextDialogue', [nextLineIndex++]);
	}

	function beginLineText():Void
	{
		if (textStarted)
			return;
		textStarted = true;
		dialogueText.start(lineSpeed > 0 ? 0.04 / lineSpeed : 0, true);
	}

	function completeLine():Void
	{
		lineComplete = true;
		if (currentBox != null)
		{
			final sprite:Character = currentBox.sprite;
			sprite.playAnim(sprite.animOffsets.exists('sentenceEnd') ? 'sentenceEnd' : 'wait');
		}
	}

	function formatText(data:Dynamic, lineSounds:Null<Array<String>>):Void
	{
		final offsets:Null<Array<Dynamic>> = data?.offsets;
		final x:Float = offsets != null && offsets[0] != null ? offsets[0] : 0;
		final y:Float = offsets != null && offsets[1] != null ? offsets[1] : 0;
		dialogueText.setPosition(x, y);
		dialogueText.fieldWidth = data?.width ?? 0;
		final font:String = data?.fontFamily ?? (data?.font != null ? Paths.font(data.font) : 'Arial');
		final color:FlxColor = FlxColor.fromString(data?.color ?? '#ffffff') ?? FlxColor.WHITE;
		final shadow:FlxColor = FlxColor.fromString(data?.shadowColor ?? '#000000') ?? FlxColor.BLACK;
		dialogueText.setFormat(font, 32, color, LEFT, FlxTextBorderStyle.SHADOW, shadow);
		dialogueText.borderSize = data?.shadowWidth ?? 1;
		final boxSounds:Null<Array<String>> = data?.sounds;
		final sounds:Array<String> = lineSounds ?? boxSounds ?? [];
		dialogueText.sounds = [];
		for (name in sounds)
		{
			var sound:FlxSound = textSounds.get(name);
			if (sound == null)
			{
				sound = FlxG.sound.load(Paths.sound(name));
				if (sound == null)
					continue;
				textSounds.set(name, sound);
			}
			dialogueText.sounds.push(sound);
		}
		// FlxTypeText plays a random one, which must exist
		if (dialogueText.sounds.length == 0)
			dialogueText.sounds = null;
	}

	function positionGraphic(sprite:Character):Void
	{
		final offset:Array<Dynamic> = sprite.animOffsets.get(sprite.getAnimationName()) ?? [0, 0];
		sprite.setPosition(640 + sprite.positionArray[0] - offset[0], 360 + sprite.positionArray[1] - offset[1]);
	}

	public function finishDialogue():Void
	{
		if (ending)
			return;
		ending = true;
		acceptingInput = false;
		timer?.cancel();
		if (startCover != null)
			startCover.visible = false;
		if (introCameraFading)
		{
			introCameraFading = false;
			RetroCameraFade.clearFade(game.camGame);
		}
		if (dialogueMusic != null)
			dialogueMusic.fadeOut(outroFade, 0);
		if (currentBox != null)
		{
			currentBox.sprite.anim.onFinish.removeAll();
			currentBox.sprite.playAnim('exit');
		}
		dialogueText.visible = dialogueText.active = false;
		backdropTween?.cancel();
		backdropTween = FlxTween.tween(backdrop, {alpha: 0}, outroFade, {ease: EaseUtil.stepped(8), onComplete: (_) -> visible = false});
		timer = new FlxTimer().start(outroFade + 0.2, (_) ->
		{
			if (finishThing != null)
				finishThing();
		});
		game.callOnScripts('onDialogueEnd');
	}

	override public function destroy():Void
	{
		finishThing = null;
		timer?.cancel();
		backdropTween?.cancel();
		for (sound in textSounds)
		{
			FlxG.sound.list.remove(sound, true);
			sound.destroy();
		}
		super.destroy();
	}
}
