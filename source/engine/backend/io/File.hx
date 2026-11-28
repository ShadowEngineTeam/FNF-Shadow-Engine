package backend.io;

#if USE_OPENFL_FILESYSTEM
import lime.utils.Assets as LimeAssets;
import openfl.Assets as OpenFLAssets;
import openfl.utils.ByteArray as OpenFLByteArray;
#end
#if mobile
import mobile.backend.io.Assets as MobileAssets;
#end
#if (sys && FEATURE_MODS)
import sys.FileSystem as SysFileSystem;
import sys.FileStat;
import sys.io.File as SysFile;
import sys.io.FileInput;
import sys.io.FileOutput;
#end

/**
 * Unified file class that works with both native file access and OpenFL assets.
 * @see https://github.com/Psych-Slice/P-Slice/blob/master/source/mikolka/funkin/custom/NativeFileSystem.hx
 */
class File
{
	inline static function cwd(path:String):String
	{
		/*if (path.startsWith(Sys.getCwd()) || path.startsWith(lime.system.System.applicationStorageDirectory))
			return path;
		else
			return Sys.getCwd() + path;*/
		return path;
	}

	#if USE_OPENFL_FILESYSTEM
	static function openflcwd(path:String):String
	{
		#if !FEATURE_EMBED_ASSETS
		@:privateAccess
		for (library in LimeAssets.libraries.keys())
			if (OpenFLAssets.exists('$library:$path') && !path.startsWith('$library:'))
				return '$library:$path';
		#end

		return path;
	}
	#end

	public static function getContent(path:String):Null<String>
	{
		#if FEATURE_MODS
		#if (linux || webassembly)
		var actualPath:String = cwd(path);
		actualPath = getCaseInsensitivePath(path);
		if (actualPath == null)
			actualPath = path;
		if (SysFileSystem.exists(actualPath))
			return SysFile.getContent(actualPath);
		#else
		if (SysFileSystem.exists(cwd(path)))
			return SysFile.getContent(cwd(path));
		#end
		#end

		#if ON_DEMAND_ASSETS
		if (backend.WebAssets.needsDownload(path))
			return backend.WebAssets.downloadSync(path)?.toString();
		#end

		#if USE_OPENFL_FILESYSTEM
		if (OpenFLAssets.exists(openflcwd(path)))
			return OpenFLAssets.getText(openflcwd(path));
		#end

		#if mobile
		if (MobileAssets.exists(path))
			return MobileAssets.getContent(path);
		#end

		return null;
	}

	public static function getBytes(path:String):Null<haxe.io.Bytes>
	{
		#if FEATURE_MODS
		#if (linux || webassembly)
		var actualPath:String = cwd(path);
		actualPath = getCaseInsensitivePath(path);
		if (actualPath == null)
			actualPath = path;
		if (SysFileSystem.exists(actualPath))
			return SysFile.getBytes(actualPath);
		#else
		if (SysFileSystem.exists(cwd(path)))
			return SysFile.getBytes(cwd(path));
		#end
		#end

		#if ON_DEMAND_ASSETS
		if (backend.WebAssets.needsDownload(path))
			return backend.WebAssets.downloadSync(path);
		#end

		#if USE_OPENFL_FILESYSTEM
		if (OpenFLAssets.exists(openflcwd(path)))
			switch (haxe.io.Path.extension(path).toLowerCase())
			{
				case 'otf' | 'ttf':
					return OpenFLByteArray.fromFile(openflcwd(path));
				default:
					return OpenFLAssets.getBytes(openflcwd(path));
			}
		#end

		#if mobile
		if (MobileAssets.exists(path))
			return MobileAssets.getBytes(path);
		#end

		return null;
	}

	public static function saveContent(path:String, content:String):Void
	{
		#if FEATURE_MODS
		SysFile.saveContent(cwd(path), cwd(content));
		#end

		FileSystem.clearCache();
	}

	public static function saveBytes(path:String, bytes:haxe.io.Bytes):Void
	{
		#if FEATURE_MODS
		SysFile.saveBytes(cwd(path), bytes);
		#end

		FileSystem.clearCache();
	}

	public static function read(path:String, binary:Bool = true):Null<#if (sys && FEATURE_MODS) FileInput #else Dynamic #end>
	{
		#if FEATURE_MODS
		#if (linux || webassembly)
		var actualPath:String = cwd(path);
		actualPath = getCaseInsensitivePath(path);
		if (actualPath == null)
			actualPath = path;
		return SysFile.read(actualPath, binary);
		#else
		return SysFile.read(cwd(path), binary);
		#end
		#else
		#if mobile
		// return MobileAssets.read(path, binary);
		#end
		return null;
		#end
	}

	public static function write(path:String, binary:Bool = true):Null<#if (sys && FEATURE_MODS) FileOutput #else Dynamic #end>
	{
		FileSystem.clearCache();

		#if FEATURE_MODS
		#if (linux || webassembly)
		var actualPath:String = cwd(path);
		actualPath = getCaseInsensitivePath(path);
		if (actualPath == null)
			actualPath = path;
		return SysFile.write(actualPath, binary);
		#else
		return SysFile.write(cwd(path), binary);
		#end
		#else
		return null;
		#end
	}

	public static function append(path:String, binary:Bool = true):Null<#if (sys && FEATURE_MODS) FileOutput #else Dynamic #end>
	{
		FileSystem.clearCache();

		#if FEATURE_MODS
		#if (linux || webassembly)
		var actualPath:String = cwd(path);
		actualPath = getCaseInsensitivePath(path);
		if (actualPath == null)
			actualPath = path;
		return SysFile.append(actualPath, binary);
		#else
		return SysFile.append(cwd(path), binary);
		#end
		#else
		return null;
		#end
	}

	public static function update(path:String, binary:Bool = true):Null<#if (sys && FEATURE_MODS) FileOutput #else Dynamic #end>
	{
		FileSystem.clearCache();

		#if FEATURE_MODS
		#if (linux || webassembly)
		var actualPath:String = cwd(path);
		actualPath = getCaseInsensitivePath(path);
		if (actualPath == null)
			actualPath = path;
		return SysFile.update(actualPath, binary);
		#else
		return SysFile.update(cwd(path), binary);
		#end
		#else
		return null;
		#end
	}

	public static function copy(srcPath:String, dstPath:String):Void
	{
		#if FEATURE_MODS
		#if (linux || webassembly)
		var actualSrc:String = cwd(srcPath);
		actualSrc = getCaseInsensitivePath(actualSrc);
		if (actualSrc == null)
			actualSrc = srcPath;
		SysFile.copy(actualSrc, cwd(dstPath));
		#else
		SysFile.copy(srcPath, cwd(dstPath));
		#end
		#end

		FileSystem.clearCache();
	}

	#if ((linux || webassembly) && FEATURE_MODS)
	inline static function getCaseInsensitivePath(path:String):String
		return FileSystem.getCaseInsensitivePath(path);
	#end
}
