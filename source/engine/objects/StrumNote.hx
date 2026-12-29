package objects;

import flixel.graphics.FlxGraphic;
import flixel.math.FlxRect;
import shaders.ColorSwap;
import shaders.RGBPalette;
import shaders.RGBPalette.RGBShaderReference;

using backend.CoolUtil;

class StrumNote extends FlxAnimate
{
	public var colorSwap:ColorSwap = null;
	public var rgbShader:RGBShaderReference;
	public var resetAnim:Float = 0;

	private var noteData:Int = 0;

	public var direction:Float = 90; // plan on doing scroll directions soon -bb
	public var downScroll:Bool = false; // plan on doing scroll directions soon -bb
	public var sustainReduce:Bool = true;

	// x/y remain the lane origin used by scripts. Every skin draws around this hit point.
	final laneCenter:Float = Note.swagWidth / 2;
	public var hitX(get, never):Float;
	public var hitY(get, never):Float;
	var skinPivotX:Float = 0;
	var skinPivotY:Float = 0;
	var skinPivotMeasured:Bool = false;

	inline function get_hitX():Float
		return x + laneCenter;

	inline function get_hitY():Float
		return y + laneCenter;

	public static function getLaneStartX(player:Int, middleScroll:Bool):Float
	{
		if (!middleScroll)
			return PlayState.STRUM_X;
		// The player's half-screen offset is applied in postAddedToGroup.
		return player == 1 ? -50 - 2 * Note.swagWidth : PlayState.STRUM_X_MIDDLESCROLL;
	}

	public static function getLaneStartY(downScroll:Bool):Float
		return downScroll ? FlxG.height - 50 - Note.swagWidth : 50;

	private var player:Int;

	public var texture(default, set):String = null;

	private function set_texture(value:String):String
	{
		if (texture != value)
		{
			texture = value;
			reloadNote();
		}
		return value;
	}

	public static var _activeStrumNotes:Array<StrumNote> = [];
	
	public static var usePixelTextures(default, set):Null<Bool>;

	private static function set_usePixelTextures(value:Null<Bool>):Null<Bool>
	{
		if (usePixelTextures != value)
		{
			usePixelTextures = value;
			for (note in _activeStrumNotes)
				note.reloadNote();
		}

		return value;
	}

	public var useRGBShader:Bool = true;

	public function new(x:Float, y:Float, leData:Int, player:Int, daTexture:String)
	{
		if (ClientPrefs.data.disableRGBNotes) 
		{
			colorSwap = new ColorSwap();
			shader = colorSwap.shader;
		}
		else
		{
			rgbShader = new RGBShaderReference(this, Note.initializeGlobalRGBShader(leData));
			rgbShader.enabled = false;
			if (PlayState.SONG != null && PlayState.SONG.disableNoteCustomColor)
				useRGBShader = false;

			var arr:Array<FlxColor> = ClientPrefs.data.arrowRGB[leData];
			if (PlayState.isPixelStage.priorityBool(usePixelTextures))
				arr = ClientPrefs.data.arrowRGBPixel[leData];

			if (leData <= arr.length)
			{
				@:bypassAccessor
				{
					rgbShader.r = arr[0];
					rgbShader.g = arr[1];
					rgbShader.b = arr[2];
				}
			}
		}

		noteData = leData;
		this.player = player;
		this.noteData = leData;
		super(x, y);

		_activeStrumNotes.push(this);

		var skinPostfix:String = Note.getNoteSkinPostfix();
		var skin:String = if (daTexture != null && daTexture.length > 1) daTexture else Note.defaultNoteSkin;
		var customSkin:String = skin + skinPostfix;

		if (Paths.fileExists('images/${PlayState.isPixelStage.priorityBool(usePixelTextures) ? 'pixelUI/' : ''}$customSkin.${Paths.IMAGE_EXT}', Paths.getImageAssetType(Paths.IMAGE_EXT)))
			skin = customSkin;
		else
			skin = Note.defaultNoteSkin;

		texture = skin; // Load texture and anims
		scrollFactor.set();
	}

	/** Whether the skin has colors of its own. */
	public var ownColors(default, null):Bool = false;

	public function reloadNote()
	{
		if (ownColors != Note.hasOwnColors(texture))
		{
			ownColors = !ownColors;
			useRGBShader = !ownColors && !PlayState.SONG?.disableNoteCustomColor;
			if (ownColors && rgbShader != null)
				rgbShader.enabled = false;
		}

		skinPivotMeasured = false;
		var lastAnim:String = null;
		if (animation.curAnim != null)
			lastAnim = animation.curAnim.name;

		if (PlayState.isPixelStage.priorityBool(usePixelTextures))
		{
			var original:String = 'pixelUI/' + texture;
			var receptor:String = 'pixelUI/receptors/' + texture;
			var useReceptor:Bool = Paths.fileExists('images/$receptor.${Paths.IMAGE_EXT}', Paths.getImageAssetType(Paths.IMAGE_EXT));
			#if FEATURE_MODS
			if (FileSystem.exists(Paths.modsImages(original)) && !FileSystem.exists(Paths.modsImages(receptor)))
				useReceptor = false;
			#end
			var graphic:FlxGraphic = Paths.image(useReceptor ? receptor : original);
			var columns:Int = StringTools.endsWith(texture, '_ODD') ? 1 : 4;
			var lane:Int = noteData % columns;
			var frameSize:Int = Std.int(graphic.width / columns);
			loadGraphic(graphic, true, frameSize, frameSize);
			antialiasing = false;
			setGraphicSize(Std.int(width * PlayState.daPixelZoom));

			for (i in 0...4)
				animation.add(['purple', 'blue', 'green', 'red'][i], [columns + i % columns]);
			animation.add('static', [lane]);
			animation.add('pressed', [columns + lane, 2 * columns + lane], 12, false);
			if (Std.int(graphic.height / frameSize) >= 6)
			{
				var flash:Int = 3 * columns + lane;
				var returning:Int = 4 * columns + lane;
				var settled:Int = 5 * columns + lane;
				animation.add('confirm', [flash, returning, settled, settled], 24, false);
				animation.add('confirm-hold', [returning, settled, settled], 24, false);
			}
			else
			{
				animation.add('confirm', [3 * columns + lane, 4 * columns + lane], lane == 2 ? 12 : 24, false);
				animation.add('confirm-hold', [3 * columns + lane, 4 * columns + lane], lane == 2 ? 12 : 24, false);
			}
		}
		else if (hasReceptorAtlas())
		{
			frames = Paths.getTextureAtlas('receptors/' + texture);
			var directions = ['Left', 'Down', 'Up', 'Right'];
			var direction = directions[noteData % 4];
			anim.addByFrameLabel('static', direction + ' Static', 24, false);
			anim.addByFrameLabel('pressed', direction + ' Pressed', 24, false);
			anim.addByFrameLabel('confirm', direction + ' Confirm', 24, false);
			anim.addByFrameLabel('confirm-hold', direction + ' Confirm Hold', 24, false);
			for (i in 0...4)
				anim.addByFrameLabel(['purple', 'blue', 'green', 'red'][i], directions[i] + ' Static', 24, false);
			scale.set(0.7, 0.7);
			antialiasing = ClientPrefs.data.antialiasing;
		}
		else
		{
			frames = Paths.getSparrowAtlas(texture);
			animation.addByPrefix('green', 'arrowUP');
			animation.addByPrefix('blue', 'arrowDOWN');
			animation.addByPrefix('purple', 'arrowLEFT');
			animation.addByPrefix('red', 'arrowRIGHT');

			antialiasing = ClientPrefs.data.antialiasing;
			setGraphicSize(Std.int(width * 0.7));

			switch (Math.abs(noteData) % 4)
			{
				case 0:
					animation.addByPrefix('static', 'arrowLEFT');
					animation.addByPrefix('pressed', 'left press', 24, false);
					animation.addByPrefix('confirm', 'left confirm', 24, false);
				case 1:
					animation.addByPrefix('static', 'arrowDOWN');
					animation.addByPrefix('pressed', 'down press', 24, false);
					animation.addByPrefix('confirm', 'down confirm', 24, false);
				case 2:
					animation.addByPrefix('static', 'arrowUP');
					animation.addByPrefix('pressed', 'up press', 24, false);
					animation.addByPrefix('confirm', 'up confirm', 24, false);
				case 3:
					animation.addByPrefix('static', 'arrowRIGHT');
					animation.addByPrefix('pressed', 'right press', 24, false);
					animation.addByPrefix('confirm', 'right confirm', 24, false);
			}
		}
		updateHitbox();

		if (lastAnim != null)
		{
			playAnim('static', true);
			playAnim(lastAnim == 'confirm-hold' && animation.getByName(lastAnim) == null ? 'confirm' : lastAnim, true);
		}
	}

	private function hasReceptorAtlas():Bool
	{
		var key = 'receptors/' + texture;
		#if FEATURE_MODS
		if (FileSystem.exists(Paths.modsImages(texture)) && !FileSystem.exists(Paths.modFolders('images/' + key + '/Animation.json')))
			return false;
		#end
		return Paths.isTextureAtlas(key);
	}

	public function postAddedToGroup()
	{
		playAnim('static');
		x += Note.swagWidth * noteData;
		x += 50;
		x += ((FlxG.width / 2) * player);
		ID = noteData;
	}

	override function update(elapsed:Float)
	{
		if (resetAnim > 0)
		{
			resetAnim -= elapsed;
			if (resetAnim <= 0)
			{
				playAnim('static');
				resetAnim = 0;
			}
		}
		super.update(elapsed);
	}

	public function isConfirming():Bool
	{
		var current = animation.curAnim;
		return current != null && (current.name == 'confirm' || current.name == 'confirm-hold');
	}

	public function confirmHit(sustain:Bool)
	{
		if (sustain && isConfirming() && animation.getByName('confirm-hold') != null)
		{
			if (animation.curAnim.name == 'confirm' && animation.curAnim.finished)
				playAnim('confirm-hold');
			return;
		}
		playAnim('confirm', true);
	}

	public function playAnim(anim:String, ?force:Bool = false)
	{
		animation.play(anim, force);
		if (animation.curAnim != null)
		{
			if (isAnimate && animation.curAnim.name == 'static' && !skinPivotMeasured)
				measureSkinPivot();

			applySkinPivot();
		}
		if (ClientPrefs.data.disableRGBNotes)
		{
			if (animation.curAnim == null || animation.curAnim.name == 'static')
			{
				colorSwap.hue = 0;
				colorSwap.saturation = 0;
				colorSwap.brightness = 0;
			}
			else
			{
				if (noteData > -1 && noteData < ClientPrefs.data.arrowHSV.length)
				{
					colorSwap.hue = ClientPrefs.data.arrowHSV[noteData][0] / 360;
					colorSwap.saturation = ClientPrefs.data.arrowHSV[noteData][1] / 100;
					colorSwap.brightness = ClientPrefs.data.arrowHSV[noteData][2] / 100;
				}
			}
		}
		else if (useRGBShader)
			rgbShader.enabled = (animation.curAnim != null && animation.curAnim.name != 'static');
	}

	override public function updateHitbox():Void
	{
		super.updateHitbox();
		if (origin != null && offset != null)
			applySkinPivot();
	}

	function applySkinPivot():Void
	{
		origin.set(isAnimate && skinPivotMeasured ? skinPivotX : frameWidth / 2,
			isAnimate && skinPivotMeasured ? skinPivotY : frameHeight / 2);
		offset.set(origin.x - laneCenter, origin.y - laneCenter);
	}

	function measureSkinPivot():Void
	{
		if (scale.x == 0 || scale.y == 0)
			return;

		// Convert the idle frame bounds back to the unscaled registration space.
		final camera:FlxCamera = FlxG.camera;
		final previousAngle:Float = angle;
		angle = 0;
		final bounds:FlxRect = getCurrentFrameBounds(null, camera);
		angle = previousAngle;
		final position:FlxPoint = getScreenPosition(null, camera);
		skinPivotX = origin.x + (bounds.x + bounds.width / 2 - position.x - origin.x + offset.x) / scale.x;
		skinPivotY = origin.y + (bounds.y + bounds.height / 2 - position.y - origin.y + offset.y) / scale.y;
		skinPivotMeasured = bounds.width > 0 && bounds.height > 0;
		position.put();
		bounds.put();
	}

	override function destroy():Void
	{
		_activeStrumNotes.remove(this);
		super.destroy();
	}
}
