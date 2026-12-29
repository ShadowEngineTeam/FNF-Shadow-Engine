package objects;

import shaders.ColorSwap;
import backend.NoteTypesConfig;
import shaders.RGBPalette;
import shaders.RGBPalette.RGBShaderReference;
import objects.StrumNote;
import flixel.addons.effects.FlxSkewedSprite;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxRect;
import openfl.media.Sound;

using StringTools;
using backend.CoolUtil;

typedef EventNote =
{
	strumTime:Float,
	event:String,
	value1:String,
	value2:String
}

typedef NoteSplashData =
{
	disabled:Bool,
	texture:String,
	useGlobalShader:Bool, // breaks r/g/b/a but makes it copy default colors for your custom note
	useRGBShader:Bool,
	antialiasing:Bool,
	r:FlxColor,
	g:FlxColor,
	b:FlxColor,
	a:Float
}

/**
 * The note object used as a data structure to spawn and manage notes during gameplay.
 * 
 * If you want to make a custom note type, you should search for: "function set_noteType"
**/
class Note extends FlxSkewedSprite
{
	public var extraData:Map<String, Dynamic> = new Map<String, Dynamic>();

	public var strumTime:Float = 0;
	public var mustPress:Bool = false;
	public var noteData:Int = 0;
	public var canBeHit:Bool = false;
	public var tooLate:Bool = false;
	public var wasGoodHit:Bool = false;
	public var ignoreNote:Bool = false;
	public var hitByOpponent:Bool = false;
	public var noteWasHit:Bool = false;
	public var prevNote:Note;
	public var nextNote:Note;

	public var spawned:Bool = false;

	public var tail:Array<Note> = []; // for sustains
	public var parent:Note;
	public var blockHit:Bool = false; // only works for player

	public var sustainLength:Float = 0;
	public var isSustainNote:Bool = false;
	public var noteType(default, set):String = null;

	public var eventName:String = '';
	public var eventLength:Int = 0;
	public var eventVal1:String = '';
	public var eventVal2:String = '';

	public var colorSwap:ColorSwap;
	public var rgbShader:RGBShaderReference;

	public static var globalRgbShaders:Array<RGBPalette> = [];

	public var inEditor:Bool = false;

	public var animSuffix:String = '';
	public var gfNote:Bool = false;
	public var earlyHitMult:Float = 1;
	public var lateHitMult:Float = 1;
	public var lowPriority:Bool = false;

	public var noteSplashHue:Float = 0;
	public var noteSplashSaturation:Float = 0;
	public var noteSplashBrightness:Float = 0;

	public static var SUSTAIN_SIZE:Int = 44;
	public static var swagWidth:Float = 160 * 0.7;
	public static var colArray:Array<String> = ['purple', 'blue', 'green', 'red'];
	public static var defaultNoteSkin(get, never):String;

	public static var usePixelTextures(default, set):Null<Bool>;

	public var noteSplashData:NoteSplashData = {
		disabled: false,
		texture: null,
		antialiasing: ClientPrefs.data.antialiasing && !PlayState.isPixelStage.priorityBool(usePixelTextures),
		useGlobalShader: false,
		useRGBShader: (PlayState.SONG != null) ? !(PlayState.SONG.disableNoteCustomColor == true) : true,
		r: -1,
		g: -1,
		b: -1,
		a: ClientPrefs.data.splashAlpha
	};

	public var offsetX:Float = 0;
	public var offsetY:Float = 0;
	public var offsetAngle:Float = 0;
	public var multAlpha:Float = 1;
	public var multSpeed(default, set):Float = 1;

	public var copyX:Bool = true;
	public var copyY:Bool = true;
	public var copyAngle:Bool = true;
	public var copyAlpha:Bool = true;

	public var hitHealth:Float = 0.023;
	public var missHealth:Float = 0.0475;
	public var missed:Bool = false;
	public var rating:String = 'unknown';
	public var ratingMod:Float = 0; // 9 = unknown, 0.25 = shit, 0.5 = bad, 0.75 = good, 1 = sick
	public var ratingDisabled:Bool = false;

	public var texture(default, set):String = null;

	public var noAnimation:Bool = false;
	public var noMissAnimation:Bool = false;
	public var hitCausesMiss:Bool = false;
	public var distance:Float = 2000; // plan on doing scroll directions soon -bb

	public var hitsoundDisabled:Bool = false;
	public var hitsoundChartEditor:Bool = true;
	public var hitsound:String = 'hitsound';

	// Cache hitsounds per song to avoid filesystem lookups on note presses.
	static var _hitsoundCache:Map<String, Sound> = [];
	static var _customSkinCache:Map<String, Bool> = [];

	public static function getHitsound(key:String):Null<Sound>
	{
		if (_hitsoundCache.exists(key))
			return _hitsoundCache.get(key);

		final snd:Null<Sound> = Paths.sound(key);
		_hitsoundCache.set(key, snd);
		return snd;
	}

	private static var _activeNotes:Array<Note> = [];
	private static var notePool:Array<Note> = [];

	// Tracks the swap-removal position. Active-note order is insignificant.
	private var _activeIndex:Int = -1;

	/** True while this note is sitting in `notePool`, so it can't be pooled twice. */
	private var _pooled:Bool = false;

	static function activateNote(note:Note):Void
	{
		if (note._activeIndex >= 0)
			return;
		note._activeIndex = _activeNotes.length;
		_activeNotes.push(note);
	}

	static function deactivateNote(note:Note):Void
	{
		final index:Int = note._activeIndex;
		if (index < 0)
			return;

		note._activeIndex = -1;

		final last:Int = _activeNotes.length - 1;
		if (index != last)
		{
			final moved:Note = _activeNotes[last];
			_activeNotes[index] = moved;
			if (moved != null)
				moved._activeIndex = index;
		}
		_activeNotes.pop();
	}

	public static function getNote(strumTime:Float, noteData:Int, ?prevNote:Note, ?sustainNote:Bool = false, ?inEditor:Bool = false, ?createdFrom:Dynamic = null):Note
	{
		var note = notePool.pop();
		if (note == null)
			note = new Note();
		note._pooled = false;
		note.resetNote(strumTime, noteData, prevNote, sustainNote, inEditor, createdFrom);
		return note;
	}

	public static function clearPool():Void
	{
		for (note in notePool)
		{
			note._pooled = false;
			note.destroy();
		}
		notePool = [];
		_hitsoundCache.clear();
		_customSkinCache.clear();
		for (note in _activeNotes)
			if (note != null)
				note._activeIndex = -1;
		_activeNotes = [];
	}

	public function recycle():Void
	{
		// A late-note cleanup and a miss sweep can invalidate the same note twice.
		if (_pooled)
			return;
		_pooled = true;

		deactivateNote(this);
		kill();

		// don't carry over shader/colorSwap state from the note's previous life -
		// the next reuse may have a different noteData/skin and needs to rebind
		colorSwap = null;
		rgbShader = null;
		shader = null;

		notePool.push(this);
	}

	private static function set_usePixelTextures(value:Null<Bool>):Null<Bool>
	{
		if (usePixelTextures != value)
		{
			usePixelTextures = value;
			for (note in _activeNotes)
				note.reloadNote(note.texture);
		}
		
		return value;
	}

	private function set_multSpeed(value:Float):Float
	{
		resizeByRatio(value / multSpeed);
		multSpeed = value;
		// trace('fuck cock');
		return value;
	}

	public function resizeByRatio(ratio:Float) // haha funny twitter shit
	{
		if (isSustainNote && animation.curAnim != null && !animation.curAnim.name.endsWith('end'))
		{
			scale.y *= ratio;
			updateHitbox();
		}
	}

	private function set_texture(value:String):String
	{
		if (texture != value)
			reloadNote(value);

		texture = value;
		return value;
	}

	public function defaultRGB()
	{
		var arr:Array<FlxColor> = ClientPrefs.data.arrowRGB[noteData];
		if (PlayState.isPixelStage.priorityBool(usePixelTextures))
			arr = ClientPrefs.data.arrowRGBPixel[noteData];

		if (noteData > -1 && noteData <= arr.length)
		{
			rgbShader.r = arr[0];
			rgbShader.g = arr[1];
			rgbShader.b = arr[2];
		}
	}

	private function set_noteType(value:String):String
	{
		noteSplashData.texture = PlayState.SONG != null ? PlayState.SONG.splashSkin : 'noteSplashes';
		if (ClientPrefs.data.disableRGBNotes)
		{
			if (noteData > -1 && noteData < ClientPrefs.data.arrowHSV.length)
			{
				noteSplashHue = ClientPrefs.data.arrowHSV[noteData][0] / 360;
				noteSplashSaturation = ClientPrefs.data.arrowHSV[noteData][1] / 100;
				noteSplashBrightness = ClientPrefs.data.arrowHSV[noteData][2] / 100;
				setColorSwap(noteSplashHue, noteSplashSaturation, noteSplashBrightness);
			}
		}
		else
			defaultRGB();

		if (noteData > -1 && noteType != value)
		{
			switch (value)
			{
				case 'Hurt Note':
					ignoreNote = mustPress;

					if (ClientPrefs.data.disableRGBNotes || ownColors)
					{
						reloadNote('HURTNOTE_assets');
						// note and splash data colors
						noteSplashHue = noteSplashSaturation = noteSplashBrightness = 0;
						setColorSwap(0, 0, 0);

						noteSplashData.texture = 'HURTnoteSplashes';
					}
					else
					{
						// note colors
						rgbShader.r = 0xFF101010;
						rgbShader.g = 0xFFFF0000;
						rgbShader.b = 0xFF990022;

						// splash data and colors
						noteSplashData.r = 0xFFFF0000;
						noteSplashData.g = 0xFF101010;
						noteSplashData.texture = 'noteSplashes/noteSplashes-electric';
					}

					// gameplay data
					lowPriority = true;
					missHealth = isSustainNote ? 0.25 : 0.1;
					hitCausesMiss = true;
					hitsound = 'cancelMenu';
					hitsoundChartEditor = false;
				case 'Alt Animation':
					animSuffix = '-alt';
				case 'No Animation':
					noAnimation = true;
					noMissAnimation = true;
				case 'GF Sing':
					gfNote = true;
			}
			if (value != null && value.length > 1)
				NoteTypesConfig.applyNoteTypeData(this, value);
			if (hitsound != 'hitsound' && ClientPrefs.data.hitsoundVolume > 0)
				getHitsound(hitsound); // precache new sound for being idiot-proof
			noteType = value;
		}

		return value;
	}

	public function new(?strumTime:Float = 0, ?noteData:Int = 0, ?prevNote:Note = null, ?sustainNote:Bool = false, ?inEditor:Bool = false, ?createdFrom:Dynamic = null)
	{
		super();
		if (prevNote != null || sustainNote || inEditor || createdFrom != null)
			resetNote(strumTime, noteData, prevNote, sustainNote, inEditor, createdFrom);
	}

	function resetNote(strumTime:Float, noteData:Int, ?prevNote:Note, ?sustainNote:Bool = false, ?inEditor:Bool = false, ?createdFrom:Dynamic = null):Void
	{
		revive();
		activateNote(this);

		antialiasing = ClientPrefs.data.antialiasing;
		if (createdFrom == null)
			createdFrom = PlayState.instance;

		if (prevNote == null)
			prevNote = this;

		this.prevNote = prevNote;
		isSustainNote = sustainNote;
		this.inEditor = inEditor;
		this.moves = false;
		offsetX = offsetY = correctionOffset = 0;
		clipRect = null;
		flipY = false;
		angle = 0;
		copyAngle = true;

		x += (ClientPrefs.data.middleScroll ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X) + 50;
		// MAKE SURE ITS DEFINITELY OFF SCREEN?
		y -= 2000;
		this.strumTime = strumTime;
		if (!inEditor)
			this.strumTime += ClientPrefs.data.noteOffset;

		this.noteData = noteData;

		if (noteData > -1)
		{
			texture = '';
			if (ClientPrefs.data.disableRGBNotes)
			{
				if (colorSwap == null)
				{
					colorSwap = initializeGlobalColorSwap(noteData);
					shader = colorSwap.shader;
				}
			}
			else
			{
				if (rgbShader == null)
					rgbShader = new RGBShaderReference(this, initializeGlobalRGBShader(noteData));
				if (ownColors || (PlayState.SONG != null && PlayState.SONG.disableNoteCustomColor))
					rgbShader.enabled = false;
			}

			x += swagWidth * (noteData);
			if (!isSustainNote && noteData < colArray.length) // Doing this 'if' check to fix the warnings on Senpai songs
			{
				var animToPlay:String = '';
				animToPlay = colArray[noteData % colArray.length];
				animation.play(animToPlay + 'Scroll');
			}
		}

		if (prevNote != null)
			prevNote.nextNote = this;

		if (isSustainNote && prevNote != null)
		{
			alpha = 0.6;
			multAlpha = 0.6;
			hitsoundDisabled = true;
			if (ClientPrefs.data.downScroll)
				flipY = true;

			copyAngle = false;
			animation.play(colArray[noteData % colArray.length] + 'holdend');
			updateHitbox();

			if (prevNote.isSustainNote)
			{
				prevNote.animation.play(colArray[prevNote.noteData % colArray.length] + 'hold');

				prevNote.scale.y *= Conductor.stepCrochet / 100 * 1.05;
				if (createdFrom != null && createdFrom.songSpeed != null)
					prevNote.scale.y *= createdFrom.songSpeed;

				if (PlayState.isPixelStage.priorityBool(usePixelTextures))
				{
					prevNote.scale.y *= 1.19;
					prevNote.scale.y *= (6 / height); // Auto adjust note size
				}
				prevNote.updateHitbox();
				// prevNote.setGraphicSize();
			}

			if (PlayState.isPixelStage.priorityBool(usePixelTextures))
			{
				scale.y *= PlayState.daPixelZoom;
				updateHitbox();
			}
			earlyHitMult = 0;
		}
		else if (!isSustainNote)
		{
			centerOffsets();
			centerOrigin();
		}
		x += offsetX;
	}

	/** Share ColorSwap shaders by direction to preserve draw batching. */
	public static var globalColorSwaps:Array<ColorSwap> = [];

	public static function initializeGlobalColorSwap(noteData:Int):ColorSwap
	{
		if (globalColorSwaps[noteData] == null)
		{
			final newSwap:ColorSwap = new ColorSwap();
			globalColorSwaps[noteData] = newSwap;

			if (noteData > -1 && noteData < ClientPrefs.data.arrowHSV.length)
			{
				final arr:Array<Int> = ClientPrefs.data.arrowHSV[noteData];
				newSwap.hue = arr[0] / 360;
				newSwap.saturation = arr[1] / 100;
				newSwap.brightness = arr[2] / 100;
			}
		}
		return globalColorSwaps[noteData];
	}

	/** Clone a shared ColorSwap before changing this note's colors. */
	function setColorSwap(hue:Float, saturation:Float, brightness:Float):Void
	{
		if (colorSwap == null)
			return;

		if (colorSwap.hue == hue && colorSwap.saturation == saturation && colorSwap.brightness == brightness)
			return;

		if (noteData > -1 && colorSwap == globalColorSwaps[noteData])
		{
			final ownSwap:ColorSwap = new ColorSwap();
			ownSwap.hue = colorSwap.hue;
			ownSwap.saturation = colorSwap.saturation;
			ownSwap.brightness = colorSwap.brightness;
			colorSwap = ownSwap;
			shader = ownSwap.shader;
		}

		colorSwap.hue = hue;
		colorSwap.saturation = saturation;
		colorSwap.brightness = brightness;
	}

	public static function initializeGlobalRGBShader(noteData:Int)
	{
		if (globalRgbShaders[noteData] == null)
		{
			var newRGB:RGBPalette = new RGBPalette();
			globalRgbShaders[noteData] = newRGB;

			var arr:Array<FlxColor> = (!PlayState.isPixelStage.priorityBool(usePixelTextures)) ? ClientPrefs.data.arrowRGB[noteData] : ClientPrefs.data.arrowRGBPixel[noteData];
			if (noteData > -1 && noteData <= arr.length)
			{
				newRGB.r = arr[0];
				newRGB.g = arr[1];
				newRGB.b = arr[2];
			}
		}
		return globalRgbShaders[noteData];
	}

	public var originalHeight:Float = 6;
	public var correctionOffset:Float = 0; // dont mess with this

	/** Whether the skin has colors of its own. */
	public var ownColors(default, null):Bool = false;

	public function reloadNote(texture:String = '', postfix:String = '')
	{
		if (texture == null)
			texture = '';
		if (postfix == null)
			postfix = '';

		var skin:String = texture;
		if (texture.length < 1)
		{
			skin = PlayState.SONG != null ? PlayState.SONG.playerArrowSkin : null;
			if (skin == null || skin.length < 1)
				skin = defaultNoteSkin;
		}

		var animName:String = null;
		if (animation.curAnim != null)
		{
			animName = animation.curAnim.name;
		}

		var skinPixel:String = skin;
		var lastScaleY:Float = scale.y;
		var skinPostfix:String = getNoteSkinPostfix();
		var customSkin:String = skin + skinPostfix;
		var path:String = (PlayState.isPixelStage.priorityBool(usePixelTextures)) ? 'pixelUI/' : '';

		var fullPath:String = 'images/' + path + customSkin;

		if (skinPostfix.length > 0)
		{
			var customExists:Null<Bool> = _customSkinCache.get(fullPath);
			if (customExists == null)
				_customSkinCache.set(fullPath, customExists = Paths.fileExists(fullPath + '.${Paths.IMAGE_EXT}', Paths.getImageAssetType(Paths.IMAGE_EXT)));
			if (customExists)
				skin = customSkin;
		}

		if (ownColors != hasOwnColors(skin))
		{
			ownColors = !ownColors;
			if (rgbShader != null)
				rgbShader.enabled = !ownColors && !PlayState.SONG?.disableNoteCustomColor;
		}

		var graphic:FlxGraphic;

		if (PlayState.isPixelStage.priorityBool(usePixelTextures))
		{
			var imgPath = 'pixelUI/' + skinPixel + (skinPostfix != '' ? skinPostfix : '');
			if (isSustainNote)
			{
				graphic = Paths.image(imgPath + 'ENDS');
				loadGraphic(graphic, true, Math.floor(graphic.width / 4), Math.floor(graphic.height / 2));
				originalHeight = graphic.height / 2;
			}
			else
			{
				graphic = Paths.image(imgPath);
				loadGraphic(graphic, true, Math.floor(graphic.width / 4), Math.floor(graphic.height / 5));
			}

			setGraphicSize(Std.int(width * PlayState.daPixelZoom));
			loadPixelNoteAnims();
			antialiasing = false;
		}
		else
		{
			frames = Paths.getSparrowAtlas(skin);
			loadNoteAnims();
			if (!isSustainNote)
			{
				centerOffsets();
				centerOrigin();
			}
		}

		if (isSustainNote)
			scale.y = lastScaleY;

		updateHitbox();

		if (animName != null)
			animation.play(animName, true);
	}

	public static function getNoteSkinPostfix()
	{
		var skin:String = '';
		if (ClientPrefs.data.noteSkin != ClientPrefs.defaultData.noteSkin)
			skin = '-' + ClientPrefs.data.noteSkin.trim().toLowerCase().replace(' ', '_');
		return skin;
	}

	function loadNoteAnims()
	{
		if (isSustainNote)
		{
			attemptToAddAnimationByPrefix('purpleholdend', 'pruple end hold', 24, true); // this fixes some restarted typo from the original note fla
			animation.addByPrefix(colArray[noteData] + 'holdend', colArray[noteData] + ' hold end', 24, true);
			animation.addByPrefix(colArray[noteData] + 'hold', colArray[noteData] + ' hold piece', 24, true);
		}
		else
			animation.addByPrefix(colArray[noteData] + 'Scroll', colArray[noteData] + '0');

		setGraphicSize(Std.int(width * 0.7));
		updateHitbox();
	}

	function loadPixelNoteAnims()
	{
		if (isSustainNote)
		{
			animation.add(colArray[noteData] + 'holdend', [noteData + 4], 24, true);
			animation.add(colArray[noteData] + 'hold', [noteData], 24, true);
		}
		else
			animation.add(colArray[noteData] + 'Scroll', [noteData + 4], 24, true);
	}

	function attemptToAddAnimationByPrefix(name:String, prefix:String, framerate:Float = 24, doLoop:Bool = true)
	{
		var animFrames = [];
		@:privateAccess
		animation.findByPrefix(animFrames, prefix); // adds valid frames to animFrames
		if (animFrames.length < 1)
			return;

		animation.addByPrefix(name, prefix, framerate, doLoop);
	}

	/**
	 * Whether a press at `songTime` is inside this note's hit window. `canBeHit` is this for the song position
	 * of the last update, so a press between frames is checked with its own time instead.
	 */
	public function isInHitWindow(songTime:Float):Bool
	{
		return strumTime > songTime - (Conductor.safeZoneOffset * lateHitMult)
			&& strumTime < songTime + (Conductor.safeZoneOffset * earlyHitMult);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (mustPress)
		{
			canBeHit = isInHitWindow(Conductor.songPosition);

			if (strumTime < Conductor.songPosition - Conductor.safeZoneOffset && !wasGoodHit)
				tooLate = true;
		}
		else
		{
			canBeHit = false;

			if (strumTime < Conductor.songPosition + (Conductor.safeZoneOffset * earlyHitMult))
			{
				if ((isSustainNote && prevNote.wasGoodHit) || strumTime <= Conductor.songPosition)
					wasGoodHit = true;
			}
		}

		if (tooLate && !inEditor)
		{
			if (alpha > 0.3)
				alpha = 0.3;
		}
	}

	public function followStrumNote(myStrum:StrumNote, fakeCrochet:Float, songSpeed:Float = 1, ?songPosition:Float)
	{
		distance = (0.45 * ((songPosition ?? Conductor.songPosition) - strumTime) * songSpeed * multSpeed);
		if (!myStrum.downScroll)
			distance *= -1;

		final angleDir:Float = myStrum.direction * Math.PI / 180;
		if (copyAngle)
			angle = myStrum.direction - 90 + myStrum.angle + offsetAngle;

		if (copyAlpha)
			alpha = myStrum.alpha * multAlpha;

		// Tap notes meet the lane at their center. Hold segments meet it at the edge facing the receptor.
		final anchorX:Float = (frameWidth / 2 - origin.x) * scale.x;
		final localY:Float = isSustainNote ? (myStrum.downScroll == (scale.y >= 0) ? frameHeight : 0) : frameHeight / 2;
		final anchorY:Float = (localY - origin.y) * scale.y;
		final rotation:Float = angle * Math.PI / 180;
		final cos:Float = angle == 0 ? 1 : Math.cos(rotation);
		final sin:Float = angle == 0 ? 0 : Math.sin(rotation);

		if (copyX)
			x = myStrum.hitX + offsetX + Math.cos(angleDir) * distance - (origin.x - offset.x + anchorX * cos - anchorY * sin);

		if (copyY)
			y = myStrum.hitY + offsetY + correctionOffset + Math.sin(angleDir) * distance - (origin.y - offset.y + anchorX * sin + anchorY * cos);
	}

	public function clipToStrumNote(myStrum:StrumNote):Void
	{
		if (!isSustainNote || (!mustPress && ignoreNote) || (mustPress && !wasGoodHit && (prevNote == null || !prevNote.wasGoodHit || canBeHit)))
			return;

		final scaleY:Float = Math.abs(scale.y);
		if (scaleY == 0 || frameHeight <= 0)
			return;

		// Find where the lane's hit point crosses the drawn sustain frame.
		final firstEdge:Float = -origin.y * scale.y;
		final lastEdge:Float = (frameHeight - origin.y) * scale.y;
		final top:Float = y + origin.y - offset.y + Math.min(firstEdge, lastEdge);
		final cut:Float = FlxMath.bound((myStrum.hitY - top) / scaleY, 0, frameHeight);
		final flipped:Bool = (flipY != (animation.curAnim?.flipY == true)) != (scale.y < 0);
		final sourceCut:Float = flipped ? frameHeight - cut : cut;
		final keepTop:Bool = myStrum.downScroll != flipped;
		final cropY:Float = keepTop ? 0 : sourceCut;
		final cropHeight:Float = keepTop ? sourceCut : frameHeight - sourceCut;
		if (cropHeight == frameHeight)
		{
			if (clipRect != null)
				clipRect = null;
			return;
		}

		final rect:FlxRect = clipRect ?? new FlxRect();
		if (clipRect == null || rect.y != cropY || rect.height != cropHeight || rect.width != frameWidth)
			clipRect = rect.set(0, cropY, frameWidth, cropHeight);
	}

	override function destroy():Void
	{
		deactivateNote(this);
		super.destroy();
	}

	@:noCompletion
	override function set_clipRect(rect:FlxRect):FlxRect
	{
		clipRect = rect;

		if (frames != null)
			frame = frames.frames[animation.frameIndex];

		return rect;
	}

	private static function get_defaultNoteSkin():String
		return !ClientPrefs.data.disableRGBNotes && !modReplaces('NOTE_assets', 'noteSkins/NOTE_assets') ? 'noteSkins/NOTE_assets' : 'NOTE_assets';

	/** Skins were outside of these folders before 0.7, and had colors of their own that the shader must not change. */
	public static function hasOwnColors(skin:String):Bool
		return skin != null && !skin.startsWith('noteSkins/') && !skin.startsWith('noteSplashes/');

	/** Whether the mod has the picture where it was before 0.7, and not where it is now. */
	public static function modReplaces(old:String, current:String):Bool
	{
		#if FEATURE_MODS
		final folder:String = PlayState.isPixelStage.priorityBool(usePixelTextures) ? 'pixelUI/' : '';
		final key:String = '${Mods.currentModDirectory}:$folder$old';
		var replaces:Null<Bool> = _customSkinCache.get(key);
		if (replaces == null)
			_customSkinCache.set(key, replaces = FileSystem.exists(Paths.modsImages(folder + old)) && !FileSystem.exists(Paths.modsImages(folder + current)));
		return replaces;
		#else
		return false;
		#end
	}
}
