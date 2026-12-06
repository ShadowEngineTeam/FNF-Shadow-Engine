package backend.io;

#if USE_OPENFL_FILESYSTEM
import lime.utils.Assets as LimeAssets;
import openfl.Assets as OpenFLAssets;
#if FEATURE_MULTITHREADING
import sys.thread.Mutex;
#end

using StringTools;

/**
 * What the OpenFL assets hold, as a file system would show it.
 *
 * An asset id only names a file and has to be spelled exactly, so folders were never listed, and content made on
 * a system that does not mind the case does not work on one that does, like the web and Linux. This answers for
 * folders, with the names in them, and finds the asset whatever the case of the path.
 *
 * Built from `Assets.list()` on first use, and again when a library is added or removed.
 */
@:access(lime.utils.Assets)
class AssetIndex
{
	// Every id, so a path that is spelled right is told apart from one that needs looking up
	static final ids:Map<String, Bool> = [];
	// Lowercase id -> id
	static final byLowerCase:Map<String, String> = [];
	// Lowercase folder -> what is in it, spelled as it is
	static final folders:Map<String, Array<String>> = [];
	// Lowercase "folder/name", so a name is listed once
	static final listed:Map<String, Bool> = [];
	static var libraryCount:Int = -1;

	#if FEATURE_MULTITHREADING
	static final mutex:Mutex = new Mutex();
	#end

	/**
	 * `path` spelled as its asset id is, or `path` as it is when there is no such asset.
	 * A `library:` in front stays in front.
	 */
	public static function resolve(path:String):String
	{
		lock();
		final skip:Int = libraryPrefix(path);
		final id:String = path.substr(skip);
		var resolved:String = path;

		if (!ids.exists(id))
		{
			final found:Null<String> = byLowerCase.get(id.toLowerCase());
			if (found != null)
				resolved = path.substr(0, skip) + found;
		}

		unlock();
		return resolved;
	}

	/**
	 * Whether `path` is a folder with assets in it, whatever its case, with or without a slash at the end.
	 */
	public static function isFolder(path:String):Bool
	{
		lock();
		final result:Bool = folders.exists(folderKey(path));
		unlock();
		return result;
	}

	/**
	 * The names in the folder `path`, files and folders, or null when there is no such folder.
	 */
	public static function list(path:String):Null<Array<String>>
	{
		lock();
		final names:Null<Array<String>> = folders.get(folderKey(path));
		final result:Null<Array<String>> = names == null ? null : names.copy();
		unlock();
		return result;
	}

	/**
	 * Builds the index again the next time it is asked.
	 */
	public static function invalidate():Void
	{
		#if FEATURE_MULTITHREADING
		mutex.acquire();
		#end
		libraryCount = -1;
		#if FEATURE_MULTITHREADING
		mutex.release();
		#end
	}

	// Takes the lock, and brings the index up to date. Every public function ends with unlock().
	static function lock():Void
	{
		#if FEATURE_MULTITHREADING
		mutex.acquire();
		#end

		var count:Int = 0;
		for (library in LimeAssets.libraries)
			count++;

		if (count == libraryCount)
			return;

		libraryCount = count;
		ids.clear();
		byLowerCase.clear();
		folders.clear();
		listed.clear();

		for (id in OpenFLAssets.list())
			add(id);
	}

	static inline function unlock():Void
	{
		#if FEATURE_MULTITHREADING
		mutex.release();
		#end
	}

	static function add(id:String):Void
	{
		if (ids.exists(id))
			return;

		ids.set(id, true);

		final lower:String = id.toLowerCase();
		if (!byLowerCase.exists(lower)) // The first one wins
			byLowerCase.set(lower, id);

		// The name goes in its folder, and the folder in the one above it, up to the root
		var folder:String = parentOf(id);
		var name:String = nameOf(id);
		while (true)
		{
			final key:String = folder.toLowerCase();
			final entry:String = key + '/' + name.toLowerCase();

			// Already listed, and so is everything above it
			if (listed.exists(entry))
				break;

			listed.set(entry, true);

			var names:Null<Array<String>> = folders.get(key);
			if (names == null)
			{
				names = [];
				folders.set(key, names);
			}
			names.push(name);

			if (folder == '')
				break;

			name = nameOf(folder);
			folder = parentOf(folder);
		}
	}

	static inline function parentOf(path:String):String
	{
		final slash:Int = path.lastIndexOf('/');
		return slash < 0 ? '' : path.substr(0, slash);
	}

	static inline function nameOf(path:String):String
		return path.substr(path.lastIndexOf('/') + 1);

	// The length of a leading "library:", or 0 when there is none
	static function libraryPrefix(path:String):Int
	{
		final colon:Int = path.indexOf(':');
		return (colon > 0 && LimeAssets.libraries.exists(path.substr(0, colon))) ? colon + 1 : 0;
	}

	static function folderKey(path:String):String
	{
		var key:String = path.substr(libraryPrefix(path)).toLowerCase();
		while (key.endsWith('/'))
			key = key.substr(0, key.length - 1);
		return key;
	}
}
#end
