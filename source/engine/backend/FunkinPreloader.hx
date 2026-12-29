package backend;

import backend.CoolUtil;
import openfl.Assets;
import openfl.utils.Promise;
import lime.app.Future;
import openfl.events.GamepadButtonEvent;
import openfl.events.MouseEvent;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.Lib;
import flixel.system.FlxBasePreloader;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;
import shaders.VFDOverlay;
import backend.Paths;

using StringTools;

#if TOUCH_HERE_TO_PLAY
@:bitmap('assets/embed/images/preloader/touchHereToPlay.png')
class TouchHereToPlayImage extends BitmapData
{
}
#end

/**
 * On the web the page draws the loading screen, from before the game is downloaded, and this only updates it.
 * Its look is in `templates/webassembly/template/preloader/backend.FunkinPreloader.css`.
 */
class FunkinPreloader extends FlxBasePreloader
{
	static final BASE_WIDTH:Float = 1280;
	static final BASE_HEIGHT:Float = 720;
	static final BAR_PADDING:Float = 20;
	static final BAR_HEIGHT:Int = 12;
	static final PIECES_COUNT:Int = 16;
	static final FADE_TIME:Float = 2.5;
	// The page downloads and compiles the WASM before this starts
	static final STEPS_BEFORE:Int = #if emscripten 2 #else 0 #end;
	static final TOTAL_STEPS:Int = STEPS_BEFORE + 3;
	static final ELLIPSIS_TIME:Float = 0.5;

	static final STATE_NOT_STARTED:String = "NotStarted";
	static final STATE_DOWNLOADING_ASSETS:String = "DownloadingAssets";
	static final STATE_COMPILING_SHADERS:String = "CompilingShaders";
	static final STATE_COMPLETE:String = "Complete";
	#if TOUCH_HERE_TO_PLAY
	static final STATE_TOUCH_HERE_TO_PLAY:String = "TouchHereToPlay";
	#end

	var ratio:Float = 0;

	var currentState:String = STATE_NOT_STARTED;

	private var downloadingAssetsPercent:Float = -1;
	private var downloadingAssetsComplete:Bool = false;

	private var compilingShadersPercent:Float = 0;
	private var compilingShadersComplete:Bool = false;

	private var completeTime:Float = -1;

	#if TOUCH_HERE_TO_PLAY
	var touchedHereToPlay:Bool = false;
	var touchHereToPlay:Bitmap;
	var touchHereSprite:Sprite;
	#end
	#if emscripten
	var pageText:Null<String> = '';
	var pagePercentage:Int = -1;
	#end
	var progressBarPieces:Array<Sprite>;
	var progressLeftText:TextField;
	var progressRightText:TextField;
	var dspText:TextField;
	var fnfText:TextField;
	var enhancedText:TextField;
	var stereoText:TextField;
	var vfdShader:VFDOverlay;
	var vfdBitmap:Bitmap;
	var rTextGroup:Sprite;
	var progressLines:Sprite;

	/**
	 * The height of one line of `progressLeftText` at a ratio of 1, which places it above the bar.
	 */
	var leftTextLineHeight:Float = 0;

	public function new()
	{
		super(0.0);
		lime.utils.Preloader.usesLoadingScreen = true;
		// trace('Initializing custom preloader...');
	}

	override function create():Void
	{
		super.create();

		setupStage();
		#if !emscripten
		setupProgressBar();
		setupTextFields();
		setupRTextGroup();
		setupVFD();
		#end
		#if TOUCH_HERE_TO_PLAY
		setupTouchHereToPlay();
		#end
		updateLayout();

		Lib.current.stage.addEventListener(Event.RESIZE, onResize);
	}

	function onResize(e:Event):Void
	{
		this._width = Lib.current.stage.stageWidth;
		this._height = Lib.current.stage.stageHeight;
		ratio = getRatio();

		updateLayout();
	}

	function getRatio():Float
	{
		#if mobile
		// openfl_dpi_aware already gives us the stage size in physical pixels.
		if (this._width > 0 && this._height > 0)
			return Math.min(this._width / BASE_WIDTH, this._height / BASE_HEIGHT);
		#end
		return 1.0;
	}

	function updateLayout():Void
	{
		final window:lime.ui.Window = Lib.current.stage.window;
		final safeArea:lime.math.Rectangle = window.safeArea;
		final toStage:Float = window.width > 0 ? this._width / window.width : 1.0;
		final leftInset:Float = safeArea.x * toStage;
		final rightInset:Float = (window.width - (safeArea.x + safeArea.width)) * toStage;

		if (progressLines != null)
		{
			progressLines.graphics.clear();
			progressLines.graphics.lineStyle(2, 0xFFA4FF11);
			progressLines.graphics.drawRect(-2, 0, this._width + 4, 30);
			progressLines.y = this._height * 0.67;
		}

		if (progressBarPieces != null)
		{
			final pieceGap:Int = 8;
			final pieceWidth:Float = (this._width - BAR_PADDING * 2 + pieceGap) / PIECES_COUNT;

			for (i => piece in progressBarPieces)
			{
				piece.graphics.clear();
				piece.graphics.beginFill(0xFFA4FF11);
				piece.graphics.drawRoundRect(0, 0, pieceWidth - pieceGap, BAR_HEIGHT, 4, 4);
				piece.graphics.endFill();
				piece.x = BAR_PADDING + i * pieceWidth;
				piece.y = progressLines.y + 8;
			}
		}

		final textWidth:Float = (this._width - leftInset - rightInset) / ratio - BAR_PADDING * 2;
		if (progressLeftText != null)
		{
			progressLeftText.scaleX = progressLeftText.scaleY = ratio;
			progressLeftText.x = BAR_PADDING * ratio + leftInset;
			progressLeftText.y = progressLines.y - leftTextLineHeight * 2.5 * ratio;
			progressLeftText.width = textWidth;
		}

		if (progressRightText != null)
		{
			progressRightText.scaleX = progressRightText.scaleY = ratio;
			progressRightText.x = progressLeftText.x;
			progressRightText.y = this._height - (BAR_PADDING + BAR_HEIGHT + 16 + 4) * ratio;
			progressRightText.width = textWidth;
		}

		if (rTextGroup != null)
		{
			rTextGroup.scaleX = rTextGroup.scaleY = ratio;
			rTextGroup.x = this._width * 0.64 - rightInset;
			rTextGroup.y = progressLeftText.y;
		}

		if (vfdBitmap != null)
			vfdBitmap.bitmapData = new BitmapData(this._width, this._height, true, 0xFFFFFFFF);

		#if TOUCH_HERE_TO_PLAY
		if (touchHereToPlay != null)
			scaleAndCenter(touchHereToPlay, ratio * 0.5);
		#end
	}

	function setupStage():Void
	{
		Lib.current.stage.color = 0xFF000000;
		Lib.current.stage.frameRate = 60;
		this._width = Lib.current.stage.stageWidth;
		this._height = Lib.current.stage.stageHeight;
		ratio = getRatio();
	}

	function setupProgressBar():Void
	{
		progressBarPieces = [];

		progressLines = new Sprite();
		addChild(progressLines);

		for (i in 0...PIECES_COUNT)
		{
			var piece = new Sprite();
			addChild(piece);
			progressBarPieces.push(piece);
		}
	}

	function setupTextFields():Void
	{
		progressLeftText = new TextField();
		var progressLeftTextFormat:TextFormat = new TextFormat("DS-Digital", 32, 0xFFA4FF11, true);
		progressLeftTextFormat.align = TextFormatAlign.LEFT;
		progressLeftText.defaultTextFormat = progressLeftTextFormat;
		progressLeftText.selectable = false;
		progressLeftText.text = 'Downloading assets...';
		addChild(progressLeftText);
		leftTextLineHeight = progressLeftText.textHeight;

		progressRightText = new TextField();
		var progressRightTextFormat = new TextFormat("DS-Digital", 16, 0xFFA4FF11, true);
		progressRightTextFormat.align = TextFormatAlign.RIGHT;
		progressRightText.defaultTextFormat = progressRightTextFormat;
		progressRightText.selectable = false;
		progressRightText.text = '0%';
		addChild(progressRightText);
	}

	function setupRTextGroup():Void
	{
		rTextGroup = new Sprite();
		rTextGroup.graphics.beginFill(0xFFA4FF11, 1);
		rTextGroup.graphics.drawRoundRect(0, 40, 64, 20, 5, 5);
		rTextGroup.graphics.drawRoundRect(70, 40, 58, 20, 5, 5);
		rTextGroup.graphics.endFill();
		rTextGroup.graphics.beginFill(0xFFA4FF11, 0.1);
		rTextGroup.graphics.drawRoundRect(0, 40, 128, 20, 5, 5);
		rTextGroup.graphics.endFill();
		addChild(rTextGroup);

		dspText = makeText(10, 33, 'DSP', 0x000000);
		dspText.height = 30;
		rTextGroup.addChild(dspText);

		fnfText = makeText(78, 33, 'FNF', 0x000000);
		fnfText.height = 30;
		rTextGroup.addChild(fnfText);

		enhancedText = makeText(138, 40, 'ENHANCED', 0xFFA4FF11);
		enhancedText.height = 100;
		rTextGroup.addChild(enhancedText);

		stereoText = makeText(0, 0, 'STEREO', 0xFFA4FF11);
		stereoText.height = 100;
		rTextGroup.addChild(stereoText);
	}

	function makeText(txtX:Float, txtY:Float, txt:String, color:Int):TextField
	{
		final text:TextField = new TextField();
		text.selectable = false;
		text.width = this._width;
		text.x = txtX;
		text.y = txtY;
		text.text = txt;
		text.textColor = color;
		return text;
	}

	function setupVFD():Void
	{
		vfdBitmap = new Bitmap();
		addChild(vfdBitmap);
		vfdShader = new VFDOverlay();
		vfdBitmap.shader = vfdShader;
	}

	#if TOUCH_HERE_TO_PLAY
	function setupTouchHereToPlay():Void
	{
		touchHereToPlay = createBitmap(TouchHereToPlayImage, function(bmp:Bitmap)
		{
			scaleAndCenter(bmp, ratio * 0.5);
		});
		touchHereToPlay.alpha = 0.0;

		touchHereSprite = new Sprite();
		touchHereSprite.buttonMode = false;
		touchHereSprite.addChild(touchHereToPlay);
		addChild(touchHereSprite);
	}
	#end

	var lastElapsed:Float = 0.0;

	override function update(percent:Float):Void
	{
		var elapsed:Float = (Date.now().getTime() - this._startTime) / 1000.0;
		if (vfdShader != null)
			vfdShader.update(elapsed * 100);
		downloadingAssetsPercent = percent;
		var loadPercent:Float = updateState(percent, elapsed);
		updateGraphics(loadPercent, elapsed);
		lastElapsed = elapsed;
	}

	function updateState(percent:Float, elapsed:Float):Float
	{
		if (currentState == STATE_NOT_STARTED)
		{
			if (downloadingAssetsPercent > 0.0)
				currentState = STATE_DOWNLOADING_ASSETS;
			return percent;
		}

		if (currentState == STATE_DOWNLOADING_ASSETS)
		{
			if (downloadingAssetsPercent >= 1.0 || (elapsed > 0.0 && downloadingAssetsComplete))
			{
				currentState = STATE_COMPILING_SHADERS;
				compileShaders();
			}
			return percent;
		}

		if (currentState == STATE_COMPILING_SHADERS)
		{
			if (compilingShadersComplete)
				currentState = STATE_COMPLETE;
			return compilingShadersPercent;
		}

		if (currentState == STATE_COMPLETE)
		{
			if (completeTime < 0)
				completeTime = elapsed;
			return 1.0;
		}

		#if TOUCH_HERE_TO_PLAY
		if (currentState == STATE_TOUCH_HERE_TO_PLAY)
		{
			if (completeTime < 0)
				completeTime = elapsed;
			if (touchHereToPlay.alpha < 1.0)
			{
				touchHereSprite.buttonMode = true;
				touchHereToPlay.alpha = 1.0;
				touchHereSprite.addEventListener(MouseEvent.MOUSE_DOWN, mouseDownTouchHereToPlay);
				touchHereSprite.addEventListener(GamepadButtonEvent.BUTTON_DOWN, mouseDownTouchHereToPlay);
			}
			return 1.0;
		}
		#end

		return 0.0;
	}

	function compileShaders():Void
	{
		try
		{
			shaders.ShaderPrecompiler.compileAll(function(done:Int, total:Int):Void
			{
				compilingShadersPercent = done / total;
			}, function():Void
			{
				compilingShadersComplete = true;
			});
		}
		catch (e:haxe.Exception)
		{
			trace('Could not pre-compile shaders: ${e.details()}');
			compilingShadersComplete = true;
		}
	}

	#if TOUCH_HERE_TO_PLAY
	function mouseDownTouchHereToPlay(_event:Event):Void
	{
		if (touchedHereToPlay)
			return;

		touchedHereToPlay = true;

		haxe.Timer.delay(function():Void
		{
			touchHereSprite.removeEventListener(MouseEvent.MOUSE_DOWN, mouseDownTouchHereToPlay);
			touchHereSprite.removeEventListener(GamepadButtonEvent.BUTTON_DOWN, mouseDownTouchHereToPlay);
			immediatelyStartGame();
		}, 1000);
	}

	function scaleAndCenter(bmp:Bitmap, scale:Float):Void
	{
		bmp.scaleX = bmp.scaleY = scale;
		bmp.x = (this._width - bmp.width) / 2;
		bmp.y = (this._height - bmp.height) / 2;
	}
	#end

	function updateGraphics(percent:Float, elapsed:Float):Void
	{
		#if emscripten
		if (currentState == STATE_COMPLETE && completeTime > 0.0 && elapsed - completeTime > FADE_TIME)
			currentState = STATE_TOUCH_HERE_TO_PLAY;

		// One bar for both steps
		if (currentState == STATE_NOT_STARTED || currentState == STATE_DOWNLOADING_ASSETS)
			percent *= 0.5;
		else if (currentState == STATE_COMPILING_SHADERS)
			percent = 0.5 + compilingShadersPercent * 0.5;
		#else
		if (completeTime > 0.0)
		{
			var elapsedFinished:Float = renderDisplayFadeOut(elapsed);
			if (elapsedFinished > FADE_TIME)
			{
				immediatelyStartGame();
			}
		}
		else
		{
			var piecesToRender:Int = Std.int(percent * progressBarPieces.length);
			for (i => piece in progressBarPieces)
			{
				piece.alpha = i <= piecesToRender ? 0.9 : 0.1;
			}
		}
		#end

		var ellipsisCount:Int = Std.int(elapsed / ELLIPSIS_TIME) % 3 + 1;
		// The page has its own dots
		var ellipsis:String = #if emscripten '' #else [for (i in 0...ellipsisCount) '.'].join('') #end;
		var percentage:Int = Math.floor(percent * 100);

		var statusText:String;
		if (currentState == STATE_NOT_STARTED)
			statusText = #if emscripten 'Downloading assets \n${STEPS_BEFORE + 1}/$TOTAL_STEPS ' #else 'Loading \n0/$TOTAL_STEPS ' #end + ellipsis;
		else if (currentState == STATE_DOWNLOADING_ASSETS)
			statusText = 'Downloading assets \n${STEPS_BEFORE + 1}/$TOTAL_STEPS ' + ellipsis;
		else if (currentState == STATE_COMPILING_SHADERS)
			statusText = 'Compiling shaders \n${STEPS_BEFORE + 2}/$TOTAL_STEPS ' + ellipsis;
		else if (currentState == STATE_COMPLETE)
			statusText = 'Finishing up \n$TOTAL_STEPS/$TOTAL_STEPS ' + ellipsis;
		else
			statusText = null;

		#if emscripten
		if (statusText != pageText || percentage != pagePercentage)
		{
			pageText = statusText;
			pagePercentage = percentage;
			lime.utils.Preloader.setLoadingScreen(statusText ?? '', percent);
			// It fades out with its text still there
			if (currentState == STATE_COMPLETE)
				lime.utils.Preloader.hideLoadingScreen();
		}
		#else
		updateProgressLeftText(statusText);
		progressRightText.text = '$percentage%';
		#end

		#if TOUCH_HERE_TO_PLAY
		if (currentState == STATE_TOUCH_HERE_TO_PLAY && touchHereToPlay != null)
		{
			var targetScale:Float = ratio * 0.5;

			if (touchedHereToPlay)
				targetScale = ratio * 0.45;
			else if (touchHereSprite.hitTestPoint(Lib.current.stage.mouseX, Lib.current.stage.mouseY))
				targetScale = ratio * 0.55;

			scaleAndCenter(touchHereToPlay, touchHereToPlay.scaleX + (targetScale - touchHereToPlay.scaleX) * 0.15);
		}
		#end

		super.update(percent);
	}

	function updateProgressLeftText(text:Null<String>):Void
	{
		if (progressLeftText != null)
		{
			if (text == null)
			{
				progressLeftText.alpha = 0.0;
			}
			else if (progressLeftText.text != text)
			{
				progressLeftText.text = text;

				dspText.defaultTextFormat = new TextFormat("Quantico", 20, 0x000000, false);
				dspText.text = 'DSP';
				dspText.textColor = 0x000000;

				fnfText.defaultTextFormat = new TextFormat("Quantico", 20, 0x000000, false);
				fnfText.text = 'FNF';
				fnfText.textColor = 0x000000;

				enhancedText.defaultTextFormat = new TextFormat("Inconsolata Black", 16, 0xFFA4FF11, false);
				enhancedText.text = 'ENHANCED';
				enhancedText.textColor = 0xFFA4FF11;

				stereoText.defaultTextFormat = new TextFormat("Inconsolata Bold", 36, 0xFFA4FF11, false);
				stereoText.text = 'NATURAL STEREO';
			}
		}
	}

	function immediatelyStartGame():Void
	{
		_loaded = true;
	}

	function renderDisplayFadeOut(elapsed:Float):Float
	{
		var elapsedFinished:Float = elapsed - completeTime;
		var alphaToFade:Float = 1.0 - CoolUtil.easeInOutCirc(elapsedFinished / FADE_TIME);

		progressLeftText.alpha = alphaToFade;
		progressRightText.alpha = alphaToFade;
		rTextGroup.alpha = alphaToFade;
		progressLines.alpha = alphaToFade;

		for (piece in progressBarPieces)
			piece.alpha = alphaToFade;

		return elapsedFinished;
	}

	override function onLoaded():Void
	{
		super.onLoaded();
		_loaded = false;
		downloadingAssetsComplete = true;
	}
}
