package backend;

import flixel.system.FlxAssets;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.graphics.atlas.TexturePackerAtlas;
import flixel.graphics.FlxGraphic;
import flixel.math.FlxRect;
import openfl.display.BitmapData;
import openfl.display3D.textures.RectangleTexture;
import openfl.utils.AssetType;
import openfl.utils.Assets;
import openfl.system.System;
import openfl.geom.Rectangle;
import openfl.media.Sound;
import backend.TaskHandler;

class Paths
{
	public static final IMAGE_EXT:String = "png";
	#if USING_GPU_TEXTURES
	public static final GPU_IMAGE_EXTS:Array<String> = [#if desktop 'dds', 'astc' #else 'astc', 'dds' #end];
	#end
	#if FEATURE_VIDEOS
	public static final VIDEO_EXTS:Array<String> = ["mkv", "mp4"];
	#end
	public static final SOUND_EXTS:Array<String> = ['ogg', 'mp3', 'opus', 'flac', 'wav'];

	public static final dumpExclusions:Array<String> = [
		'assets/shared/images/touchpad/bg.$IMAGE_EXT',
		#if USING_GPU_TEXTURES
		#if BC
		'assets/shared/images/touchpad/bg.dds',
		#elseif ASTC
		'assets/shared/images/touchpad/bg.astc',
		#end
		#end
		'assets/images/ui/cursor.png',
		'assets/images/ui/cursorCross.png',
		'assets/music/freakyMenu.ogg'
	];

	public static final currentTrackedAssets:Map<String, FlxGraphic> = [];
	public static final currentTrackedSounds:Map<String, Sound> = [];
	public static var localTrackedAssets:Array<String> = [];

	// `localTrackedAssets` is scanned on every Paths.image()/Paths.sound() call, and it grows to
	// hundreds of entries during a song. A linear `Array.contains` there costs a string compare per
	// entry on hot paths like the per-note hitsound, so keep an O(1) membership index next to it.
	// The array stays public and in sync so mod scripts reflecting into it keep working.
	static var localTrackedSet:Map<String, Bool> = [];

	inline static function trackLocalAsset(key:String):Void
	{
		if (!localTrackedSet.exists(key))
		{
			localTrackedSet.set(key, true);
			localTrackedAssets.push(key);
		}
	}

	inline public static function isLocallyTracked(key:String):Bool
		return localTrackedSet.exists(key);

	// Resolving an image key costs a FileSystem.exists() per mod folder per format, and sprites
	// re-request the same images constantly (hold covers do it for every sustain note), so remember
	// which file each loaded key resolved to. Entries are only trusted while that graphic is still
	// tracked, and are dropped with the other path caches on clearStoredMemory().
	static final imagePathMemo:Map<String, String> = [];

	// Files the thread pool parsed while preloading, by path, until something takes them or
	// clearUnusedMemory() drops them.
	static final parsedFiles:Map<String, Dynamic> = [];

	inline static function imageMemoKey(key:String, library:String):String
		return #if FEATURE_MODS '${Mods.currentModDirectory}|' + #end '$currentLevel|$library|$key';

	/**
	 * Forgets every remembered path lookup (resolved image keys and the filesystem's directory
	 * listings). Call it after files are added or moved behind the engine's back, or after the
	 * active mods change.
	 */
	public static function clearPathCaches():Void
	{
		imagePathMemo.clear();
		FileSystem.clearCache();
	}

	// haya I love you for the base cache dump I took to the max
	public static function excludeAsset(key:String):Void
	{
		if (!dumpExclusions.contains(key))
			dumpExclusions.push(key);
	}

	public static function clearUnusedMemory():Void
	{
		// clears non local assets in the tracked assets list
		for (key in currentTrackedAssets.keys())
		{
			// if it is not currently contained within the used local assets
			if (!localTrackedSet.exists(key) && !dumpExclusions.contains(key))
			{
				final obj:FlxGraphic = currentTrackedAssets.get(key);
				if (obj == null)
					continue;
				obj.persist = false;
				obj.destroyOnNoUse = true;
				FlxG.bitmap.remove(obj);
				currentTrackedAssets.remove(key);
			}
		}

		parsedFiles.clear();

		// run the garbage collector after
		System.gc();
		#if cpp
		cpp.NativeGc.run(true);
		#end
	}

	public static function clearStoredMemory():Void
	{
		final keysToRemove:Array<String> = [];
		// clears anything not in the tracked assets list
		@:privateAccess
		for (key in FlxG.bitmap._cache.keys())
		{
			if (!currentTrackedAssets.exists(key))
				keysToRemove.push(key);
		}

		for (key in keysToRemove)
			FlxG.bitmap.removeByKey(key);

		// clear all sounds that are cached
		for (key => asset in currentTrackedSounds)
		{
			if (!localTrackedSet.exists(key) && !dumpExclusions.contains(key) && asset != null)
			{
				Assets.cache.clear(key);
				currentTrackedSounds.remove(key);
			}
		}

		localTrackedAssets = [];
		localTrackedSet = [];
		openfl.Assets.cache.clear("songs");
		clearPathCaches();
	}

	public static function getPath(file:String, ?type:AssetType = TEXT, ?library:Null<String> = null, ?modsAllowed:Bool = false):String
	{
		#if USING_GPU_TEXTURES
		// Guard on the extension *before* building the candidate paths - this runs for every
		// getPath() call including sounds/text, and the old order allocated a string per GPU
		// extension every time only to throw them away.
		if (file.endsWith(IMAGE_EXT))
		{
			final base:String = haxe.io.Path.withoutExtension(file);
			for (ext in GPU_IMAGE_EXTS)
			{
				var gpuPath:String = '$base.$ext';
				if (FileSystem.exists(gpuPath))
				{
					file = gpuPath;
					break;
				}
			}
		}
		#end

		#if FEATURE_MODS
		if (modsAllowed)
		{
			var customFile:String = file;
			if (library != null)
				customFile = '$library/$file';

			var modded:String = modFolders(customFile);
			if (FileSystem.exists(modded))
				return modded;
		}
		#end

		if (library == "mobile")
			return getSharedPath('mobile/$file');

		if (library != null)
			return getLibraryPath(file, library);

		for (folder in baseFolders)
		{
			final path:String = folder + file;
			if (FileSystem.fileExists(path))
				return path;
		}

		// Texture atlases are folders
		for (folder in baseFolders)
		{
			final path:String = folder + file;
			if (FileSystem.exists(path))
				return path;
		}

		return getPreloadPath(file);
	}

	/**
	 * The library the current state's files come from first, like `week4`, or null for none.
	 */
	public static var currentLevel(default, null):Null<String> = null;

	static var baseFolders:Array<String> = [getSharedPath(), getPreloadPath()];

	public static function setCurrentLevel(name:Null<String>):Void
	{
		currentLevel = (name != null && name.length > 0) ? name.toLowerCase() : null;

		baseFolders = [getSharedPath(), getPreloadPath()];
		if (currentLevel != null && currentLevel != "shared" && currentLevel != "preload")
			baseFolders.unshift(getFolderPath('', currentLevel));
	}

	/**
	 * The folders the base game's files are looked up in: the current level, shared, then preload.
	 */
	inline public static function getBaseFolders():Array<String>
		return baseFolders.copy();

	public static function getLibraryPath(file:String, library:String = "shared"):String
	{
		return switch (library)
		{
			case "shared": getSharedPath(file);
			case "preload" | "default": getPreloadPath(file);
			default: getFolderPath(file, library);
		}
	}

	inline public static function getSharedPath(file:String = ''):String
	{
		return 'assets/shared/$file';
	}

	inline public static function getPreloadPath(file:String = ''):String
	{
		return 'assets/$file';
	}

	inline public static function getFolderPath(file:String, folder:String = "shared"):String
	{
		return 'assets/$folder/$file';
	}

	inline public static function txt(key:String, ?library:String):String
	{
		return getPath('data/$key.txt', TEXT, library);
	}

	inline public static function xml(key:String, ?library:String):String
	{
		return getPath('data/$key.xml', TEXT, library);
	}

	inline public static function json(key:String, ?library:String):String
	{
		return getPath('data/$key.json', TEXT, library);
	}

	inline public static function shaderFragment(key:String, ?library:String):String
	{
		return getPath('shaders/$key.frag', TEXT, library);
	}

	inline public static function shaderVertex(key:String, ?library:String):String
	{
		return getPath('shaders/$key.vert', TEXT, library);
	}

	inline public static function lua(key:String, ?library:String):String
	{
		return getPath('$key.lua', TEXT, library);
	}

	inline public static function luau(key:String, ?library:String):String
	{
		return getPath('$key.luau', TEXT, library);
	}

	#if FEATURE_VIDEOS
	public static function video(key:String):String
	{
		#if FEATURE_MODS
		for (ext in VIDEO_EXTS)
		{
			final file:String = modsVideo(key, ext);
			if (FileSystem.exists(file))
				return file;
		}
		#end
		for (ext in VIDEO_EXTS)
		{
			final file:String = getPath('videos/$key.$ext', BINARY);
			if (FileSystem.exists(file))
				return file;
		}
		return 'assets/videos/$key.${VIDEO_EXTS[0]}';
	}
	#end

	inline public static function font(key:String):String
	{
		#if FEATURE_MODS
		var file:String = modsFont(key);
		if (FileSystem.exists(file))
			return file;
		#end
		return 'assets/fonts/$key';
	}

	public static function fileExists(key:String, type:AssetType, ?ignoreMods:Bool = false, ?library:String = null):Bool
	{
		var path:String = getPath(key, type, library, false);

		#if FEATURE_MODS
		if (!ignoreMods)
		{
			var modKey:String = key;
			for (mod in Mods.getGlobalMods())
				if (FileSystem.exists(mods('$mod/$modKey')))
					return true;

			if (FileSystem.exists(mods(Mods.currentModDirectory + '/' + modKey)) || FileSystem.exists(mods(modKey)))
				return true;

			#if USING_GPU_TEXTURES
			if (modKey.endsWith(IMAGE_EXT))
			{
				for (ext in GPU_IMAGE_EXTS)
				{
					var gpuModKey:String = haxe.io.Path.withoutExtension(modKey) + '.$ext';

					for (mod in Mods.getGlobalMods())
						if (FileSystem.exists(mods('$mod/$gpuModKey')))
							return true;

					if (FileSystem.exists(mods(Mods.currentModDirectory + '/' + gpuModKey)) || FileSystem.exists(mods(gpuModKey)))
						return true;
				}
			}
			#end
		}
		#end

		#if USING_GPU_TEXTURES
		if (path.endsWith(IMAGE_EXT))
		{
			for (ext in GPU_IMAGE_EXTS)
				if (FileSystem.exists(haxe.io.Path.withoutExtension(path) + '.$ext'))
					return true;
		}
		#end

		return FileSystem.exists(path);
	}

	public static function getImageAssetType(ext:String):AssetType
	{
		return switch (ext.toLowerCase())
		{
			case 'png' | 'jpg' | 'jpeg': IMAGE;
			default: BINARY;
		}
	}

	#if USING_GPU_TEXTURES
	public static function isGpuImageExt(file:String):Bool
	{
		for (ext in GPU_IMAGE_EXTS)
			if (file.endsWith('.$ext'))
				return true;
		return false;
	}
	#end

	public static function image(key:String, ?library:String = null):FlxGraphic
	{
		var bitmap:BitmapData = null;
		var file:String = null;

		final memoKey:String = imageMemoKey(key, library);
		final memoFile:Null<String> = imagePathMemo.get(memoKey);
		if (memoFile != null && currentTrackedAssets.exists(memoFile))
		{
			trackLocalAsset(memoFile);
			return currentTrackedAssets.get(memoFile);
		}

		#if FEATURE_MODS
		file = modsImages(key);
		if (currentTrackedAssets.exists(file))
		{
			trackLocalAsset(file);
			imagePathMemo.set(memoKey, file);
			return currentTrackedAssets.get(file);
		}
		else if (FileSystem.exists(file))
		{
			bitmap = BitmapData.fromBytes(File.getBytes(file));
		}
		else
		#end
		{
			var exts:Array<String> = [];
			#if USING_GPU_TEXTURES
			for (e in GPU_IMAGE_EXTS)
				exts.push(e);
			#end
			exts.push(IMAGE_EXT);
			for (ext in exts)
			{
				file = getPath('images/$key.$ext', getImageAssetType(ext), library);
				if (currentTrackedAssets.exists(file))
				{
					trackLocalAsset(file);
					imagePathMemo.set(memoKey, file);
					return currentTrackedAssets.get(file);
				}
				else if (FileSystem.exists(file))
					bitmap = #if html5 openfl.Assets.getBitmapData(file) #else BitmapData.fromBytes(File.getBytes(file)) #end;

				if (bitmap != null)
					break;
			}
		}

		if (bitmap != null)
		{
			var retVal = cacheBitmap(file, bitmap);
			if (retVal != null)
			{
				imagePathMemo.set(memoKey, file);
				return retVal;
			}
		}

		trace('Failed to load image: $file');
		return noTexture();
	}

	/**
	 * The graphic shown in place of an image that could not be loaded.
	 */
	public static function noTexture():FlxGraphic
	{
		if (currentTrackedAssets.exists('__no_texture'))
		{
			trackLocalAsset('__no_texture');
			return currentTrackedAssets.get('__no_texture');
		}

		return cacheBitmap('__no_texture', FlxAssets.getBitmapFromClass(NoTexture));
	}

	public static function cacheBitmap(file:String, ?bitmap:BitmapData = null):FlxGraphic
	{
		if (bitmap == null)
		{
			if (FileSystem.exists(file))
				bitmap = BitmapData.fromBytes(File.getBytes(file));

			if (bitmap == null)
				return null;
		}

		#if USING_GPU_TEXTURES
		if (!bitmap.readable && bitmap.compressedSource == null && isGpuImageExt(file) && FileSystem.exists(file))
			bitmap.compressedSource = () -> File.getBytes(file);
		#end

		trackLocalAsset(file);
		/*if (bitmap.readable)
		{
			var texture:RectangleTexture = FlxG.stage.context3D.createRectangleTexture(bitmap.width, bitmap.height, BGRA, true);
			texture.uploadFromBitmapData(bitmap);
			bitmap.image.data = null;
			bitmap.dispose();
			bitmap.disposeImage();
			bitmap = BitmapData.fromTexture(texture);
		}*/
		var newGraphic:FlxGraphic = FlxGraphic.fromBitmapData(bitmap, false, file);
		newGraphic.persist = true;
		newGraphic.destroyOnNoUse = false;
		currentTrackedAssets.set(file, newGraphic);
		return newGraphic;
	}

	/**
	 * Finds the file `image()` would load for `key`, without touching the caches, so it can run off the main thread.
	 * @return The file, or null if there is none.
	 */
	public static function findImageFile(key:String, ?library:String = null):Null<String>
	{
		#if FEATURE_MODS
		final modFile:String = modsImages(key);
		if (FileSystem.exists(modFile))
			return modFile;
		#end

		#if USING_GPU_TEXTURES
		for (ext in GPU_IMAGE_EXTS)
		{
			final file:String = getPath('images/$key.$ext', getImageAssetType(ext), library);
			if (FileSystem.exists(file))
				return file;
		}
		#end

		final file:String = getPath('images/$key.$IMAGE_EXT', getImageAssetType(IMAGE_EXT), library);
		return FileSystem.exists(file) ? file : null;
	}

	/**
	 * Stores what the thread pool parsed from `file`, for `takeParsed()`. Main thread only.
	 */
	public static function storeParsed(file:String, data:Dynamic):Void
	{
		if (data != null)
			parsedFiles.set(file, data);
	}

	/**
	 * Takes what preloading parsed from `file`, or null if it didn't. Each file is handed out once.
	 */
	public static function takeParsed(file:String):Null<Dynamic>
	{
		final data:Null<Dynamic> = parsedFiles.get(file);
		if (data != null)
			parsedFiles.remove(file);
		return data;
	}

	/**
	 * Finds the Sparrow xml or TexturePacker json `getAtlas()` would read for `key`, without touching
	 * the caches, so it can run off the main thread.
	 */
	public static function findAtlasFile(key:String, ?library:String = null):Null<String>
	{
		#if FEATURE_MODS
		final modXml:String = modsXml(key);
		if (FileSystem.exists(modXml))
			return modXml;
		#end

		final xmlPath:String = getPath('images/$key.xml', TEXT, library);
		if (FileSystem.exists(xmlPath))
			return xmlPath;

		#if FEATURE_MODS
		final modJson:String = modsImagesJson(key);
		if (FileSystem.exists(modJson))
			return modJson;
		#end

		final jsonPath:String = getPath('images/$key.json', TEXT, library);
		return FileSystem.exists(jsonPath) ? jsonPath : null;
	}

	/**
	 * Reads and parses an atlas file `findAtlasFile()` found. Safe off the main thread.
	 */
	public static function parseAtlasFile(file:String):Dynamic
	{
		final content:String = File.getContent(file);
		return file.endsWith('.xml') ? Xml.parse(content) : Json.parse(content, file);
	}

	static function atlasXml(file:String):FlxXmlAsset
	{
		final xml:Null<Xml> = takeParsed(file);
		if (xml != null)
			return xml;
		return File.getContent(file);
	}

	static function atlasJson(file:String):FlxTexturePackerJsonAsset
	{
		final json:Null<TexturePackerAtlas> = takeParsed(file);
		if (json != null)
			return json;
		return File.getContent(file);
	}

	public static function getTextFromFile(key:String, ?ignoreMods:Bool = false):String
	{
		#if FEATURE_MODS
		if (!ignoreMods)
		{
			var modPath:String = modFolders(key);
			if (FileSystem.exists(modPath))
				return File.getContent(modPath);
		}
		#end

		var path:String = getPath(key, TEXT);
		if (FileSystem.exists(path))
			return File.getContent(path);

		return null;
	}

	public static function sound(key:String, ?library:String):Sound
	{
		return returnSound('sounds', key, library);
	}

	inline public static function soundRandom(key:String, min:Int, max:Int, ?library:String):Sound
	{
		return sound(key + FlxG.random.int(min, max), library);
	}

	/**
	 * @param stream Whether to decode the music while it plays, see `streamSound()`. Pass false to cache it decoded.
	 */
	inline public static function music(key:String, ?library:String, stream:Bool = true):Sound
	{
		return returnSound('music', key, library, stream);
	}

	inline public static function voices(song:String, postfix:String = null, stream:Bool = false):Any
	{
		var songKey:String = 'songs/${formatToSongPath(song)}/Voices${postfix != null ? '-$postfix' : ''}';
		return returnSound(null, songKey, null, stream);
	}

	inline public static function inst(song:String, postfix:String = null, stream:Bool = false):Sound
	{
		return returnSound(null, instKey(song, postfix), null, stream);
	}

	inline public static function instKey(song:String, postfix:String = null):String
	{
		return 'songs/${formatToSongPath(song)}/Inst${postfix != null ? '-$postfix' : ''}';
	}

	public static function returnSound(path:Null<String>, key:String, ?library:String, stream:Bool = false):Sound
	{
		if (stream)
			return streamSound(path, key, library);

		#if FEATURE_MODS
		var modLibPath:String = '';
		if (library != null)
			modLibPath = '$library/';
		if (path != null)
			modLibPath += '$path';

		var file:String = modsSounds(modLibPath, key);
		if (FileSystem.exists(file))
		{
			if (!currentTrackedSounds.exists(file))
				currentTrackedSounds.set(file, Sound.fromFile(file));
			trackLocalAsset(file);
			return currentTrackedSounds.get(file);
		}
		#end

		for (ext in SOUND_EXTS)
		{
			var gottenPath:String = '$key.$ext';
			if (path != null)
				gottenPath = '$path/$gottenPath';
			gottenPath = getPath(gottenPath, SOUND, library);
			gottenPath = gottenPath.substring(gottenPath.indexOf(':') + 1, gottenPath.length);

			if (!currentTrackedSounds.exists(gottenPath))
			{
				var retKey:String = (path != null) ? '$path/$key' : key;
				retKey = getPath('$retKey.$ext', SOUND, library);
				if (FileSystem.exists(retKey))
					currentTrackedSounds.set(gottenPath, #if html5 openfl.Assets.getSound(retKey) #else Sound.fromBytes(File.getBytes(retKey)) #end);
			}

			if (currentTrackedSounds.exists(gottenPath))
			{
				trackLocalAsset(gottenPath);
				return currentTrackedSounds.get(gottenPath);
			}
		}

		return null;
	}

	/**
	 * Gets a sound that is decoded while it plays instead of all at once, so it is ready right away and holds only
	 * its compressed data. A decoded copy is used instead when one is cached already.
	 *
	 * A streamed sound is not cached: it plays from one place at a time, and the `FlxSound` playing it closes it
	 * when it is done with it. Its `url` is the file it streams from.
	 */
	public static function streamSound(path:Null<String>, key:String, ?library:String):Null<Sound>
	{
		#if lime_miniaudio
		final found:Null<{key:String, file:String, mod:Bool}> = findSoundFile(path, key, library);
		if (found == null)
			return null;

		if (currentTrackedSounds.exists(found.key))
			return cacheSound(found.key, currentTrackedSounds.get(found.key));

		var sound:Null<Sound> = null;
		try
		{
			if (found.mod)
				sound = Sound.fromFile(found.file, true);
			else
			{
				final bytes:Null<haxe.io.Bytes> = File.getBytes(found.file);
				final buffer:Null<lime.media.AudioBuffer> = bytes != null ? lime.media.AudioBuffer.fromBytes(bytes, true) : null;
				if (buffer != null)
					sound = Sound.fromAudioBuffer(buffer);
			}
		}
		catch (e:Dynamic)
			trace('ERROR! fail on streaming sound ${found.file}: $e');

		if (sound != null)
			@:privateAccess sound.url = found.file;
		return sound;
		#else
		return returnSound(path, key, library);
		#end
	}

	/**
	 * Gets a sound to play, streamed when miniaudio can stream it, and otherwise decoded on the thread pool like
	 * `loadSoundAsync()`.
	 * @param callback Runs on the main thread with the sound, or null if there is none. Right away unless it has to
	 * be downloaded or decoded first.
	 */
	public static function loadStreamedSoundAsync(path:Null<String>, key:String, callback:Null<Sound>->Void, ?library:String):Void
	{
		#if lime_miniaudio
		#if ON_DEMAND_ASSETS
		final found:Null<{key:String, file:String, mod:Bool}> = findSoundFile(path, key, library);
		if (found != null && !found.mod && WebAssets.needsDownload(found.file))
		{
			WebAssets.download(found.file, () ->
			{
				final sound:Null<Sound> = streamSound(path, key, library);
				// The sound holds the bytes now
				WebAssets.release(found.file);
				callback(sound);
			});
			return;
		}
		#end
		callback(streamSound(path, key, library));
		#else
		loadSoundAsync(path, key, callback, library);
		#end
	}

	/**
	 * Whether `a` and `b` play the same file: the same cached sound, or streamed from the same file.
	 */
	public static function isSameSound(a:Null<Sound>, b:Null<Sound>):Bool
	{
		return a == b || (a != null && b != null && a.url != null && a.url == b.url);
	}

	/**
	 * Finds the file `returnSound()` would load, without touching the caches, so it can run off the main thread.
	 * @return The key `currentTrackedSounds` stores it under, the file to load and whether it is a mod's file
	 * (loaded straight from disk, like `returnSound()` does), or null if there is none.
	 */
	public static function findSoundFile(path:Null<String>, key:String, ?library:String):Null<{key:String, file:String, mod:Bool}>
	{
		#if FEATURE_MODS
		var modLibPath:String = '';
		if (library != null)
			modLibPath = '$library/';
		if (path != null)
			modLibPath += '$path';

		final modFile:String = modsSounds(modLibPath, key);
		if (FileSystem.exists(modFile))
			return {key: modFile, file: modFile, mod: true};
		#end

		for (ext in SOUND_EXTS)
		{
			var gottenPath:String = '$key.$ext';
			if (path != null)
				gottenPath = '$path/$gottenPath';
			gottenPath = getPath(gottenPath, SOUND, library);
			gottenPath = gottenPath.substring(gottenPath.indexOf(':') + 1, gottenPath.length);

			var retKey:String = (path != null) ? '$path/$key' : key;
			retKey = getPath('$retKey.$ext', SOUND, library);
			if (FileSystem.exists(retKey))
				return {key: gottenPath, file: retKey, mod: false};
		}

		return null;
	}

	/**
	 * Stores `sound` under `key` like `returnSound()` does, unless something is there already.
	 * @return The sound stored under `key`.
	 */
	public static function cacheSound(key:String, sound:Sound):Sound
	{
		if (!currentTrackedSounds.exists(key))
			currentTrackedSounds.set(key, sound);
		trackLocalAsset(key);
		return currentTrackedSounds.get(key);
	}

	/**
	 * Gets a sound like `returnSound()` does, but decodes it on the thread pool.
	 * @param callback Runs on the main thread with the sound, or null if there is none. Right away if it is cached.
	 */
	public static function loadSoundAsync(path:Null<String>, key:String, callback:Null<Sound>->Void, ?library:String):Void
	{
		// Found here, as it depends on the current mod directory.
		final found:Null<{key:String, file:String, mod:Bool}> = findSoundFile(path, key, library);
		if (found == null)
		{
			callback(null);
			return;
		}

		if (currentTrackedSounds.exists(found.key))
		{
			callback(cacheSound(found.key, currentTrackedSounds.get(found.key)));
			return;
		}

		#if ON_DEMAND_ASSETS
		if (!found.mod && WebAssets.needsDownload(found.file))
		{
			WebAssets.download(found.file, () -> decodeSoundAsync(found, callback));
			return;
		}
		#end

		decodeSoundAsync(found, callback);
	}

	static function decodeSoundAsync(found:{key:String, file:String, mod:Bool}, callback:Null<Sound>->Void):Void
	{
		TaskHandler.run(() ->
		{
			var sound:Null<Sound> = null;
			try
			{
				sound = found.mod ? Sound.fromFile(found.file) : Sound.fromBytes(File.getBytes(found.file));
			}
			catch (e:Dynamic)
				trace('ERROR! fail on loading sound ${found.file}: $e');

			TaskHandler.toMainThread(() ->
			{
				#if ON_DEMAND_ASSETS
				if (!found.mod)
					WebAssets.release(found.file);
				#end
				callback(sound != null ? cacheSound(found.key, sound) : null);
			});
		});
	}

	// FlxAtlasFrames.fromSparrow() & co. return the frames already parsed for a graphic and ignore the
	// description they are given, so once an image has frames, finding and reading its xml/json/txt
	// again is wasted filesystem work.
	inline static function cachedAtlasFrames(graphic:FlxGraphic):Null<FlxAtlasFrames>
		return graphic != null ? FlxAtlasFrames.findFrame(graphic) : null;

	public static function getAtlas(key:String, ?library:String = null):FlxAtlasFrames
	{
		var imageLoaded:FlxGraphic = image(key, library);
		var cached:Null<FlxAtlasFrames> = cachedAtlasFrames(imageLoaded);
		if (cached != null)
			return cached;

		var xmlPath:String = getPath('images/$key.xml', TEXT, library, true);
		#if FEATURE_MODS
		var modXml:String = modsXml(key);
		if (FileSystem.exists(modXml))
			return FlxAtlasFrames.fromSparrow(imageLoaded, atlasXml(modXml));
		#end

		if (FileSystem.exists(xmlPath))
			return FlxAtlasFrames.fromSparrow(imageLoaded, atlasXml(xmlPath));

		var jsonPath:String = getPath('images/$key.json', TEXT, library, true);
		#if FEATURE_MODS
		var modJson:String = modsImagesJson(key);
		if (FileSystem.exists(modJson))
			return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, atlasJson(modJson));
		#end

		if (FileSystem.exists(jsonPath))
			return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, atlasJson(jsonPath));

		return getPackerAtlas(key, library);
	}

	public static function getSparrowAtlas(key:String, ?library:String = null):FlxAtlasFrames
	{
		var imageLoaded:FlxGraphic = image(key, library);
		var cached:Null<FlxAtlasFrames> = cachedAtlasFrames(imageLoaded);
		if (cached != null)
			return cached;

		#if FEATURE_MODS
		var modXml:String = modsXml(key);
		if (FileSystem.exists(modXml))
			return FlxAtlasFrames.fromSparrow(imageLoaded, atlasXml(modXml));
		#end

		var xmlPath:String = getPath('images/$key.xml', library);
		return FlxAtlasFrames.fromSparrow(imageLoaded, atlasXml(xmlPath));
	}

	public static function getPackerAtlas(key:String, ?library:String = null):FlxAtlasFrames
	{
		var imageLoaded:FlxGraphic = image(key, library);
		var cached:Null<FlxAtlasFrames> = cachedAtlasFrames(imageLoaded);
		if (cached != null)
			return cached;

		#if FEATURE_MODS
		var modTxt:String = modsTxt(key);
		if (FileSystem.exists(modTxt))
			return FlxAtlasFrames.fromSpriteSheetPacker(imageLoaded, File.getContent(modTxt));
		#end

		var txtPath:String = getPath('images/$key.txt', library);
		return FlxAtlasFrames.fromSpriteSheetPacker(imageLoaded, File.getContent(txtPath));
	}

	public static function getAsepriteAtlas(key:String, ?library:String = null):FlxAtlasFrames
	{
		var imageLoaded:FlxGraphic = image(key, library);
		var cached:Null<FlxAtlasFrames> = cachedAtlasFrames(imageLoaded);
		if (cached != null)
			return cached;

		#if FEATURE_MODS
		var modJson:String = modsImagesJson(key);
		if (FileSystem.exists(modJson))
			return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, atlasJson(modJson));
		#end

		var jsonPath:String = getPath('images/$key.json', library);
		return FlxAtlasFrames.fromTexturePackerJson(imageLoaded, atlasJson(jsonPath));
	}

	public static function getTextureAtlas(key:String, ?library:String = null, ?settings:FlxAnimateSettings):FlxAnimateFrames
	{
		if (settings == null)
			settings = {};

		if (settings.filterQuality == null && ClientPrefs.data.lowQuality)
			settings.filterQuality = FilterQuality.LOW;

		var animateFolder:String = getPath('images/$key', library);

		#if FEATURE_MODS
		var modFolder:String = modFolders('images/' + key);
		if (FileSystem.exists(modFolder) && FileSystem.isDirectory(modFolder))
			animateFolder = modFolder;
		#end

		final frames:FlxAnimateFrames = FlxAnimateFrames.fromAnimate(animateFolder, settings);
		trackSpritemaps(frames);
		return frames;
	}

	// flixel-animate gets its spritemaps from FlxG.bitmap, so ones preloaded into the cache have to be marked as used here,
	// or clearUnusedMemory() destroys them under the atlas.
	static function trackSpritemaps(frames:Null<FlxAnimateFrames>):Void
	{
		if (frames == null || !(frames.parent is FlxAnimateSpritemapCollection))
			return;

		@:privateAccess
		for (spritemap in cast(frames.parent, FlxAnimateSpritemapCollection).spritemaps)
			if (spritemap.key != null && currentTrackedAssets.exists(spritemap.key))
				trackLocalAsset(spritemap.key);
	}

	public static function isTextureAtlas(key:String, ?library:String = null):Bool
	{
		return fileExists('images/$key/Animation.json', TEXT, false, library)
			|| fileExists('images/$key/spritemap1.json', TEXT, false, library);
	}

	public static function getMixedAtlas(keys:Array<String>, ?library:String = null, ?settings:FlxAnimateSettings):FlxAtlasFrames
	{
		var atlases:Array<FlxAtlasFrames> = [];
		for (key in keys)
		{
			var atlas:FlxAtlasFrames = isTextureAtlas(key, library) ? getTextureAtlas(key, library, settings) : getAtlas(key, library);
			if (atlas != null)
				atlases.push(atlas);
		}

		if (atlases.length == 0)
			return null;
		if (atlases.length == 1)
			return atlases[0];

		var base:FlxAtlasFrames = null;
		for (atlas in atlases)
			if (atlas is FlxAnimateFrames)
			{
				base = atlas;
				break;
			}
		if (base == null)
			base = atlases[0];

		for (atlas in atlases)
			if (atlas != base)
				base.addAtlas(atlas);

		return base;
	}

	public static function formatToSongPath(path:String):String
	{
		var invalidChars = ~/[~&\\;:<>#]/;
		var hideChars = ~/[.,'"%?!]/;

		var formattedPath = invalidChars.split(path.replace(' ', '-')).join("-");
		return hideChars.split(formattedPath).join("").toLowerCase();
	}

	#if FEATURE_MODS
	inline public static function mods(key:String = ''):String
	{
		return #if mobile Sys.getCwd() + #end 'mods/' + key;
	}

	inline public static function modsFont(key:String):String
	{
		return modFolders('fonts/' + key);
	}

	inline public static function modsJson(key:String):String
	{
		return modFolders('data/' + key + '.json');
	}

	#if FEATURE_VIDEOS
	inline public static function modsVideo(key:String, ?ext:String):String
	{
		return modFolders('videos/' + key + '.' + (ext ?? VIDEO_EXTS[0]));
	}
	#end

	public static function modsSounds(path:String, key:String):String
	{
		for (ext in SOUND_EXTS)
		{
			var file:String = modFolders(path + '/' + key + '.' + ext);
			if (FileSystem.exists(file))
				return file;
		}
		return modFolders(path + '/' + key + '.ogg');
	}

	public static function modsImages(key:String):String
	{
		#if USING_GPU_TEXTURES
		for (ext in GPU_IMAGE_EXTS)
		{
			var gpuFile:String = modFolders('images/' + key + '.$ext');
			if (FileSystem.exists(gpuFile))
				return gpuFile;
		}
		#end

		return modFolders('images/' + key + '.${IMAGE_EXT}');
	}

	inline public static function modsXml(key:String):String
	{
		return modFolders('images/' + key + '.xml');
	}

	inline public static function modsTxt(key:String):String
	{
		return modFolders('images/' + key + '.txt');
	}

	inline public static function modsImagesJson(key:String):String
	{
		return modFolders('images/' + key + '.json');
	}

	public static function modFolders(key:String):String
	{
		if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
		{
			var fileToCheck:String = mods(Mods.currentModDirectory + '/' + key);
			if (FileSystem.exists(fileToCheck))
				return fileToCheck;
		}

		for (mod in Mods.getGlobalMods())
		{
			var fileToCheck:String = mods(mod + '/' + key);
			if (FileSystem.exists(fileToCheck))
				return fileToCheck;
		}

		return #if mobile Sys.getCwd() + #end 'mods/' + key;
	}
	#end
}

@:bitmap('assets/embed/images/no_texture.png')
class NoTexture extends BitmapData
{
}
