package backend;

#if (desktop || emscripten)
import flixel.input.keyboard.FlxKey;
import haxe.Timer;
import haxe.io.Bytes;
#if !emscripten
import haxe.io.Path;
import lime.system.System;
#end
import lime.graphics.Image;
#if emscripten
import lime.ui.FileDialog;
import lime.ui.FileDialogFilter;
#end
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.events.KeyboardEvent;

class ScreenshotCapture extends Sprite
{
	#if !emscripten
	static inline final FOLDER:String = 'screenshots';
	#end
	static inline final PREVIEW_WIDTH:Int = 240;
	static inline final PREVIEW_HEIGHT:Int = 150;

	final preview:Bitmap = new Bitmap();
	var previewTimer:Null<Timer>;
	var captureTimer:Null<Timer>;
	var captureId:Int = 0;
	var saving:Bool = false;

	public function new()
	{
		super();
		mouseEnabled = mouseChildren = false;
		addChild(preview);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyUp);
	}

	function onKeyUp(event:KeyboardEvent):Void
	{
		if (event.ctrlKey || event.altKey || event.commandKey || FlxG.state?.subState is options.ControlsSubState)
			return;

		final key:FlxKey = cast event.keyCode;
		if (ClientPrefs.keyBinds.get('screenshot')?.contains(key) != true)
			return;

		if (event.shiftKey)
		{
			#if !emscripten
			final folder:String = screenshotFolder();
			try
			{
				FileSystem.createDirectory(folder);
				CoolUtil.openFolder(folder, true);
			}
			catch (error:haxe.Exception)
			{
				trace('Could not open screenshots folder: ${error.message}');
			}
			#end
			return;
		}

		if (captureTimer != null || saving || FlxG.stage.window?.context == null)
			return;

		clearPreview();
		final id:Int = ++captureId;
		captureTimer = Timer.delay(() ->
		{
			captureTimer = null;
			trace('Screenshot capture timed out');
		}, 3000);
		FlxG.stage.window.readPixelsAsync((image:Null<Image>) ->
		{
			if (id != captureId || captureTimer == null)
				return;
			captureTimer.stop();
			captureTimer = null;
			if (image == null || image.width <= 0 || image.height <= 0)
			{
				trace('The renderer did not return screenshot pixels');
				return;
			}
			save(image);
		});
	}

	function save(image:Image):Void
	{
		saving = true;
		TaskHandler.run(() ->
		{
			try
			{
				final name:String = DateTools.format(Date.now(), '%Y-%m-%d_%H-%M-%S');
				final png:Null<Bytes> = image.encode();
				if (png == null)
					throw 'PNG encoding failed';

				#if !emscripten
				final folder:String = screenshotFolder();
				FileSystem.createDirectory(folder);
				var path:String = Path.join([folder, 'screenshot-$name.png']);
				var index:Int = 1;
				while (FileSystem.exists(path))
					path = Path.join([folder, 'screenshot-$name-${index++}.png']);
				File.saveBytes(path, png);
				trace('Screenshot saved to $path');
				#end

				final scale:Float = Math.min(1, Math.min(PREVIEW_WIDTH / image.width, PREVIEW_HEIGHT / image.height));
				if (scale < 1)
					image.resize(Std.int(Math.max(1, image.width * scale)), Std.int(Math.max(1, image.height * scale)));
				TaskHandler.toMainThread(() ->
				{
					#if emscripten
					FileDialog.saveFile(FlxG.stage.window, 'Save screenshot', (path:Null<String>, _:FileDialogFilter) ->
					{
						saving = false;
						if (path != null)
						{
							try
							{
								File.saveBytes(path, png);
							}
							catch (error:haxe.Exception)
							{
								trace('Could not write screenshot: ${error.message}');
							}
						}
					}, [new FileDialogFilter('PNG image', 'png')], 'screenshot-$name.png');
					#else
					saving = false;
					#end
					preview.bitmapData = BitmapData.fromImage(image);
					preview.x = FlxG.stage.stageWidth - preview.width - 12;
					preview.y = 12;
					previewTimer = Timer.delay(clearPreview, 2000);
				});
			}
			catch (error:haxe.Exception)
			{
				trace('Could not finish screenshot: ${error.message}');
				TaskHandler.toMainThread(() -> saving = false);
			}
		});
	}

	#if !emscripten
	static function screenshotFolder():String
		return Path.join([System.applicationStorageDirectory ?? Sys.getCwd(), FOLDER]);
	#end

	function clearPreview():Void
	{
		previewTimer?.stop();
		previewTimer = null;
		final bitmap:Null<BitmapData> = preview.bitmapData;
		preview.bitmapData = null;
		bitmap?.dispose();
	}
}
#else
/**
 * Phones take screenshots themselves.
 */
class ScreenshotCapture extends openfl.display.Sprite {}
#end
