package backend;

#if ON_DEMAND_ASSETS
import backend.io.AssetIndex;
import haxe.io.Bytes;
import haxe.io.BytesData;
import lime.utils.AssetLibrary;
import lime.utils.Assets as LimeAssets;

/**
 * Downloads the asset libraries and files the web build does not preload.
 *
 * Libraries are downloaded whole. Song audio, videos and characters are downloaded
 * one file at a time, and freed once they are decoded.
 */
@:access(lime.utils.AssetLibrary)
@:access(lime.utils.Assets)
@:headerCode("#include <emscripten.h>")
@:cppFileCode("
#include <stdlib.h>

EM_JS (int, se_fetch_sync, (const char *url, unsigned char **data), {

	var request = new XMLHttpRequest ();
	request.open ('GET', UTF8ToString (url), false);
	request.overrideMimeType ('text/plain; charset=x-user-defined');

	try {

		request.send (null);

	} catch (e) {

		return -1;

	}

	if (request.status != 200) return -1;

	var text = request.responseText;
	var pointer = _malloc (text.length + 1);

	for (var i = 0; i < text.length; i++) HEAPU8[pointer + i] = text.charCodeAt (i) & 0xFF;

	HEAPU32[data >> 2] = pointer;
	return text.length;

});

static ::Array<unsigned char> se_fetch_sync_bytes (::String url) {

	unsigned char *data = 0;
	int length = se_fetch_sync (url.utf8_str (), &data);

	if (length < 0) return null ();

	::Array<unsigned char> bytes = ::Array_obj<unsigned char>::fromData (data, length);
	free (data);
	return bytes;

}
")
class WebAssets
{
	static final loadedLibraries:Array<String> = [];
	static final warnedMainThreadDownloads:Map<String, Bool> = [];
	static inline final LIBRARY_LOAD_ATTEMPTS:Int = 3;

	/**
	 * Leaves only the images of the best format the device has, ASTC, then BC, then PNG, so the others are never downloaded.
	 * Has to be called after the libraries are registered, and before any is loaded.
	 */
	public static function pickImageFormat():Void
	{
		#if USING_GPU_TEXTURES
		final context:openfl.display3D.Context3D = openfl.Lib.current.stage.context3D;
		final format:String = context.isASTCSupported() ? 'astc' : context.isBCSupported(BC7) ? 'dds' : 'png';
		trace('Image format: $format');

		for (library in LimeAssets.libraries)
		{
			for (id in [for (id in library.paths.keys()) id])
			{
				final base:String = haxe.io.Path.withoutExtension(id);
				final unused:Bool = switch (haxe.io.Path.extension(id))
				{
					case extension = 'astc' | 'dds': extension != format && (library.paths.exists('$base.$format') || library.paths.exists('$base.png'));
					case 'png': format != 'png' && library.paths.exists('$base.$format');
					default: false;
				}

				if (!unused)
					continue;

				if (library.preload.get(id) == true)
					library.bytesTotal -= library.sizes.get(id);
				library.paths.remove(id);
				library.preload.remove(id);
				library.sizes.remove(id);
				library.types.remove(id);
			}
		}

		AssetIndex.invalidate();
		#end
	}

	public static function exists(library:String):Bool
		return LimeAssets.getLibrary(library) != null;

	public static function isLibraryLoaded(library:String):Bool
		return loadedLibraries.contains(library) || !exists(library);

	/**
	 * Downloads `library`, then calls `callback`, also when it fails.
	 */
	public static function loadLibrary(library:String, callback:Void->Void):Void
		loadLibraryAttempt(library, callback, 1);

	static function loadLibraryAttempt(library:String, callback:Void->Void, attempt:Int):Void
	{
		if (isLibraryLoaded(library))
		{
			callback();
			return;
		}

		LimeAssets.loadLibrary(library).onComplete(_ ->
		{
			if (!loadedLibraries.contains(library))
				loadedLibraries.push(library);
			callback();
		}).onError(error ->
		{
			if (attempt < LIBRARY_LOAD_ATTEMPTS)
			{
				final delay:Int = attempt * 500;
				trace('WARNING! Could not download library $library (attempt $attempt/$LIBRARY_LOAD_ATTEMPTS): $error. Retrying in ${delay}ms');
				haxe.Timer.delay(() -> loadLibraryAttempt(library, callback, attempt + 1), delay);
			}
			else
			{
				trace('ERROR! Could not download library $library after $attempt attempts: $error');
				callback();
			}
		});
	}

	public static function unloadLibrary(library:String):Void
	{
		if (!loadedLibraries.remove(library))
			return;

		LimeAssets.getLibrary(library)?.unload();
	}

	/**
	 * Unloads every library but `shared` and the ones in `keep`.
	 */
	public static function unloadLibrariesExcept(keep:Array<String>):Void
	{
		for (library in loadedLibraries.copy())
			if (library != "shared" && !keep.contains(library))
				unloadLibrary(library);
	}

	// `path` is looked up whatever its case, so every function below that has one starts by taking the id as it is spelled
	static function libraryOf(path:String):Null<AssetLibrary>
	{
		for (name => library in LimeAssets.libraries)
			if (name != "default" && library.exists(path, null))
				return library;
		return null;
	}

	/**
	 * `path` with the library that has it in front, such as `videos:assets/videos/intro.mp4`, so OpenFL finds its URL.
	 * Paths in no library stay as they are.
	 */
	public static function assetId(path:String):String
	{
		path = AssetIndex.resolve(path);

		for (name => library in LimeAssets.libraries)
			if (name != "default" && library.exists(path, null))
				return '$name:$path';
		return path;
	}

	/**
	 * Whether `path` is a file that is only downloaded when it is asked for, and is not downloaded yet.
	 */
	public static function needsDownload(path:String):Bool
	{
		path = AssetIndex.resolve(path);

		final library:Null<AssetLibrary> = libraryOf(path);
		return library != null && library.preload.get(path) != true && !library.cachedBytes.exists(path);
	}

	/**
	 * The files named `path` with any extension, or inside the folder `path`, that are not downloaded yet.
	 */
	public static function filesToDownload(path:String):Array<String>
	{
		final files:Array<String> = [];
		final lower:String = path.toLowerCase();
		for (name => library in LimeAssets.libraries)
		{
			if (name == "default")
				continue;

			for (id in library.types.keys())
			{
				final matches:Bool = id.startsWith('$path.') || id.startsWith('$path/') || (id.toLowerCase().startsWith('$lower.') || id.toLowerCase().startsWith('$lower/'));
				if (matches && library.preload.get(id) != true && !library.cachedBytes.exists(id))
					files.push(id);
			}
		}
		return files;
	}

	/**
	 * Downloads `path` so it can be read, then calls `callback`, also when it fails.
	 */
	public static function download(path:String, callback:Void->Void):Void
	{
		path = AssetIndex.resolve(path);

		final library:Null<AssetLibrary> = libraryOf(path);
		if (library == null || library.cachedBytes.exists(path))
		{
			callback();
			return;
		}

		library.__loadFile(path).onComplete(bytes ->
		{
			if (bytes != null)
				library.cachedBytes.set(path, bytes);
			callback();
		}).onError(error ->
		{
			trace('ERROR! Could not download $path: $error');
			callback();
		});
	}

	/**
	 * Downloads `path` while the game waits, for code that has to read it right away. Preloading it is faster.
	 */
	public static function downloadSync(path:String):Null<Bytes>
	{
		path = AssetIndex.resolve(path);

		// Synchronous XHR blocks the browser main thread, preventing input, rendering, audio scheduling and worker
		// proxy replies from being processed. LoadingState should have downloaded every asset needed by a state first.
		if (TaskHandler.isMainThread())
		{
			if (!warnedMainThreadDownloads.exists(path))
			{
				warnedMainThreadDownloads.set(path, true);
				trace('ERROR! A web asset was not preloaded before main-thread use: $path. Add it to the loading state preload list.');
			}
			return null;
		}

		final library:Null<AssetLibrary> = libraryOf(path);
		if (library == null)
			return null;

		trace('WARNING: $path was not preloaded, downloading it now');

		final data:Null<BytesData> = untyped __cpp__("se_fetch_sync_bytes ({0})", library.getPath(path));
		return data != null ? library.__decompress(path, lime.utils.Bytes.ofData(data)) : null;
	}

	/**
	 * Frees what `download()` got for `path`, once it is decoded.
	 */
	public static function release(path:String):Void
	{
		path = AssetIndex.resolve(path);

		final library:Null<AssetLibrary> = libraryOf(path);
		if (library != null && library.preload.get(path) != true)
			library.cachedBytes.remove(path);
	}

	/**
	 * Frees the audio files of every song but the one in the folder `song`. They stream from memory, so they stay in it.
	 */
	public static function releaseSongsExcept(song:Null<String>):Void
	{
		final library:Null<AssetLibrary> = LimeAssets.getLibrary('songs');
		if (library == null)
			return;

		for (path in [for (path in library.cachedBytes.keys()) path])
			if (library.preload.get(path) != true && (song == null || !path.contains('/songs/$song/')))
				library.cachedBytes.remove(path);
	}
}
#end
