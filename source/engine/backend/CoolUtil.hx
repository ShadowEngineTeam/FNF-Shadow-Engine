package backend;

import backend.Song.SwagSong;
import flixel.util.FlxSave;
import openfl.utils.Assets;
#if linux
import sys.io.Process;
#end

class CoolUtil
{
	public static function quantize(f:Float, snap:Float)
	{
		// changed so this actually works lol
		var m:Float = Math.fround(f * snap);
		// trace(snap);
		return (m / snap);
	}

	public static function capitalize(text:String)
		return text.charAt(0).toUpperCase() + text.substr(1).toLowerCase();

	public static function coolTextFile(path:String):Array<String>
	{
		var daList:String = null;
		var formatted:Array<String> = path.split(':'); // prevent "shared:", "preload:" and other library names on file path
		path = formatted[formatted.length - 1];
		if (FileSystem.exists(path))
			daList = File.getContent(path);
		return daList != null ? listFromString(daList) : [];
	}

	public static function colorFromString(color:String):FlxColor
	{
		var hideChars = ~/[\t\n\r]/;
		var color:String = hideChars.split(color).join('').trim();
		if (color.startsWith('0x'))
			color = color.substring(color.length - 6);

		var colorNum:Null<FlxColor> = FlxColor.fromString(color);
		if (colorNum == null)
			colorNum = FlxColor.fromString('#$color');
		return colorNum != null ? colorNum : FlxColor.WHITE;
	}

	public static function listFromString(string:String):Array<String>
	{
		if (string == null)
			return [""];

		var daList:Array<String> = [];
		daList = string.trim().split('\n');

		for (i in 0...daList.length)
			daList[i] = daList[i].trim();

		return daList;
	}

	public static function floorDecimal(value:Float, decimals:Int):Float
	{
		if (decimals < 1)
			return Math.floor(value);

		var tempMult:Float = 1;
		for (i in 0...decimals)
			tempMult *= 10;

		var newValue:Float = Math.floor(value * tempMult);
		return newValue / tempMult;
	}

	public static function dominantColor(sprite:flixel.FlxSprite):Int
	{
		var countByColor:Map<Int, Int> = [];
		final pixels:openfl.display.BitmapData = sprite.pixels;
		for (col in 0...sprite.frameWidth)
		{
			for (row in 0...sprite.frameHeight)
			{
				var colorOfThisPixel:Int = pixels.getPixel32(col, row);
				if (colorOfThisPixel != 0)
				{
					if (countByColor.exists(colorOfThisPixel))
						countByColor[colorOfThisPixel] = countByColor[colorOfThisPixel] + 1;
					else if (countByColor[colorOfThisPixel] != 13520687 - (2 * 13520687))
						countByColor[colorOfThisPixel] = 1;
				}
			}
		}

		#if USING_GPU_TEXTURES
		// Frees the copy a compressed texture was decoded to.
		if (!pixels.readable)
			pixels.disposeImage();
		#end

		var maxCount = 0;
		var maxKey:Int = 0; // after the loop this will store the max color
		countByColor[FlxColor.BLACK] = 0;
		for (key in countByColor.keys())
		{
			if (countByColor[key] >= maxCount)
			{
				maxCount = countByColor[key];
				maxKey = key;
			}
		}
		countByColor = [];
		return maxKey;
	}

	public static function numberArray(max:Int, ?min = 0):Array<Int>
	{
		var dumbArray:Array<Int> = [];
		for (i in min...max)
			dumbArray.push(i);

		return dumbArray;
	}

	public static function browserLoad(site:String)
	{
		#if linux
		Sys.command('/usr/bin/xdg-open', [site]);
		#else
		FlxG.openURL(site);
		#end
	}

	public static function openFolder(folder:String, absolute:Bool = false)
	{
		if (!absolute)
			folder = Sys.getCwd() + '$folder';

		#if windows
		folder = folder.replace('/', '\\');
		var command:String = 'explorer.exe';
		#elseif mac
		var command:String = '/usr/bin/open';
		#else
		var command:String = '/usr/bin/xdg-open';
		#end
		Sys.command(command, [folder]);
		trace('$command $folder');
	}

	/**
		Helper Function to Fix Save Files for Flixel 5

		-- EDIT: [November 29, 2023] --

		this function is used to get the save path, period.
		since newer flixel versions are being enforced anyways.
		@crowplexus
	**/
	@:access(flixel.util.FlxSave.validate)
	public static function getSavePath():String
	{
		final company:String = FlxG.stage.application.meta.get('company');
		// #if (flixel < "5.0.0") return company; #else
		return '${company}/${flixel.util.FlxSave.validate(FlxG.stage.application.meta.get('file'))}';
		// #end
	}

	public static function loadSong(?name:String = null, ?difficultyNum:Int = -1)
	{
		if (name == null || name.length < 1)
			name = PlayState.SONG.song;
		if (difficultyNum == -1)
			difficultyNum = PlayState.storyDifficulty;

		var poop:String = Highscore.formatSong(name, difficultyNum);
		Song.loadFromJsonAsync(poop, name, (song:SwagSong) ->
		{
			PlayState.SONG = song;
			PlayState.storyDifficulty = difficultyNum;
			LoadingState.prepareToSong();
			LoadingState.loadAndSwitchState(PlayState);
		}, (error:Dynamic) -> trace('ERROR! Could not load song chart: $error'));

		// FlxG.sound.music.pause();
		// FlxG.sound.music.volume = 0;
	}

	public static function setTextBorderFromString(text:FlxText, border:String)
	{
		switch (border.toLowerCase().trim())
		{
			case 'shadow':
				text.borderStyle = SHADOW;
			case 'outline':
				text.borderStyle = OUTLINE;
			case 'outline_fast', 'outlinefast':
				text.borderStyle = OUTLINE_FAST;
			default:
				text.borderStyle = NONE;
		}
	}

	/**
	 * Pass it to `FlxSave.bind()`. A save that can't be read would leave the game without save data, so it is
	 * put aside in `logs` and an empty one takes its place.
	 */
	public static function replaceBrokenSave(contents:String, error:haxe.Exception):Null<Any>
	{
		final file:String = 'logs/broken-save-${Std.int(Date.now().getTime() / 1000)}-${Std.random(1000)}.txt';
		var kept:String = 'A copy of it is in $file.';

		try
		{
			if (!FileSystem.exists('logs'))
				FileSystem.createDirectory('logs');
			File.saveContent(file, contents);
		}
		catch (e:haxe.Exception)
			kept = 'It could not be copied: ${e.message}';

		showPopUp('A save file is damaged and was reset. $kept\n\n${error.message}', 'Save data');
		return {};
	}

	public static function showPopUp(message:String, title:String):Void
	{
		/*#if android
		AndroidTools.showAlertDialog(title, message, {name: "OK", func: null}, null);
		#else*/
		// The pop-up blocks the game, but not the audio thread
		@:privateAccess FlxG.sound?.onFocusLost();

		// There is no window yet when the game crashes early
		final app:lime.app.Application = lime.app.Application.current;
		if (app.window != null)
			app.window.alert(message, title);
		else
			app.alert(message, title);

		@:privateAccess FlxG.sound?.onFocus();
		//#end
	}

	private static var sizeLabels:Array<String> = ["B", "KB", "MB", "GB", "TB"];

	public static inline function addZeros(str:String, num:Int):String
		return StringTools.lpad(str, '0', num);

	public static inline function getFPSRatio(ratio:Float, ?delta:Float):Float
		return FlxMath.getElapsedLerp(ratio, delta ?? FlxG.elapsed);

	public static inline function fpsLerp(v1:Float, v2:Float, ratio:Float):Float
		return FlxMath.lerp(v1, v2, getFPSRatio(ratio));

	public static function getSizeString(size:Float):String
		return getSizeString64(size);

	public static function getSizeString64(size:cpp.Float64):String
	{
		var rSize:cpp.Float64 = size;
		var label:Int = 0;
		final len:Int = sizeLabels.length;
		while (rSize >= 1024 && label < len - 1)
		{
			label++;
			rSize /= 1024;
		}
		return Std.int(rSize) + ((label <= 1) ? "" : "." + addZeros(Std.string(Std.int((rSize % 1) * 100)), 2)) + sizeLabels[label];
	}

	public static function easeInOutCirc(x:Float):Float
		return Math.isNaN(x) ? 1.0 : FlxEase.circInOut(FlxMath.bound(x, 0, 1));

	public static function easeInBack(x:Float, ?c:Float = 1.70158):Float
	{
		if (x <= 0.0)
			return 0.0;
		if (x >= 1.0)
			return 1.0;
		if (c == 1.70158)
			return FlxEase.backIn(x);
		return (1 + c) * x * x * x - c * x * x;
	}

	public static function easeOutBack(x:Float, ?c:Float = 1.70158):Float
	{
		if (x <= 0.0)
			return 0.0;
		if (x >= 1.0)
			return 1.0;
		if (c == 1.70158)
			return FlxEase.backOut(x);
		return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2);
	}

	public static function priorityBool(a:Bool, ?b:Null<Bool>):Bool
	{
		return b == null ? a : b;
	}
}
