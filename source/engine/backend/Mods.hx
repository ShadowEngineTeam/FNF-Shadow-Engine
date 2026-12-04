package backend;

typedef ZipEntry =
{
	name:String,
	method:Int,
	encrypted:Bool,
	compressedSize:Float,
	offset:Float
};

typedef ModsList =
{
	enabled:Array<String>,
	disabled:Array<String>,
	all:Array<String>
};

class Mods
{
	static public var currentModDirectory:String = '';
	public static var ignoreModFolders:Array<String> = [
		'achievements',
		'characters',
		'custom_events',
		'custom_notetypes',
		'data',
		'songs',
		'music',
		'sounds',
		'shaders',
		'videos',
		'images',
		'stages',
		'weeks',
		'fonts',
		'scripts',
		'statescripts',
		'substatescripts'
	];

	private static var globalMods:Array<String> = [];

	inline public static function getGlobalMods()
		return globalMods;

	inline public static function pushGlobalMods() // prob a better way to do this but idc
	{
		// Remembered image paths assume the current set of global mods.
		Paths.clearPathCaches();

		globalMods = [];
		for (mod in parseList().enabled)
		{
			var pack:Dynamic = getPack(mod);
			if (pack != null && pack.runsGlobally)
				globalMods.push(mod);
		}
		return globalMods;
	}

	inline public static function getModDirectories():Array<String>
	{
		var list:Array<String> = [];
		#if FEATURE_MODS
		var modsFolder:String = Paths.mods();
		if (FileSystem.exists(modsFolder))
		{
			for (folder in FileSystem.readDirectory(modsFolder))
			{
				var path = haxe.io.Path.join([modsFolder, folder]);
				if (FileSystem.isDirectory(path) && !ignoreModFolders.contains(folder.toLowerCase()) && !list.contains(folder))
					list.push(folder);
			}
		}
		#end
		return list;
	}

	inline public static function mergeAllTextsNamed(path:String, ?defaultDirectory:String = null, allowDuplicates:Bool = false)
	{
		if (defaultDirectory == null)
			defaultDirectory = Paths.getPreloadPath();
		defaultDirectory = defaultDirectory.trim();
		if (!defaultDirectory.endsWith('/'))
			defaultDirectory += '/';
		if (!defaultDirectory.startsWith('assets/'))
			defaultDirectory = 'assets/$defaultDirectory';

		if (path.indexOf(defaultDirectory) == 0)
			path = path.substr(defaultDirectory.length);

		var mergedList:Array<String> = [];
		var paths:Array<String> = directoriesWithFile(defaultDirectory, path);

		var defaultPath:String = defaultDirectory + path;
		if (paths.contains(defaultPath))
		{
			paths.remove(defaultPath);
			paths.insert(0, defaultPath);
		}

		for (file in paths)
		{
			var list:Array<String> = CoolUtil.coolTextFile(file);
			for (value in list)
				if ((allowDuplicates || !mergedList.contains(value)) && value.length > 0)
					mergedList.push(value);
		}
		return mergedList;
	}

	inline public static function directoriesWithFile(path:String, fileToFind:String, mods:Bool = true)
	{
		var foldersToCheck:Array<String> = [];

		if (FileSystem.exists(path + fileToFind))
			foldersToCheck.push(path + fileToFind);

		#if FEATURE_MODS
		if (mods)
		{
			// Global mods first
			for (mod in Mods.getGlobalMods())
			{
				var folder:String = Paths.mods(mod + '/' + fileToFind);
				if (FileSystem.exists(folder) && !foldersToCheck.contains(folder))
					foldersToCheck.push(folder);
			}

			// Then "ShadowEngine/mods/" main folder
			var folder:String = Paths.mods(fileToFind);
			if (FileSystem.exists(folder) && !foldersToCheck.contains(folder))
				foldersToCheck.push(Paths.mods(fileToFind));

			// And lastly, the loaded mod's folder
			if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			{
				var folder:String = Paths.mods(Mods.currentModDirectory + '/' + fileToFind);
				if (FileSystem.exists(folder) && !foldersToCheck.contains(folder))
					foldersToCheck.push(folder);
			}
		}
		#end
		return foldersToCheck;
	}

	public static function getPack(?folder:String = null):Dynamic
	{
		#if FEATURE_MODS
		if (folder == null)
			folder = Mods.currentModDirectory;

		var path = Paths.mods(folder + '/pack.json');
		if (FileSystem.exists(path))
		{
			try
			{
				var rawJson:String = File.getContent(path);
				if (rawJson != null && rawJson.length > 0)
					return Json.parse(rawJson, path);
			}
			catch (e:Dynamic)
			{
				trace(e);
			}
		}
		#end
		return null;
	}

	public static var updatedOnState:Bool = false;

	inline public static function parseList():ModsList
	{
		if (!updatedOnState)
			updateModList();
		var list:ModsList = {enabled: [], disabled: [], all: []};

		#if FEATURE_MODS
		try
		{
			for (mod in CoolUtil.coolTextFile(#if mobile Sys.getCwd() + #end 'modsList.txt'))
			{
				// trace('Mod: $mod');
				if (mod.trim().length < 1)
					continue;

				var dat = mod.split("|");
				list.all.push(dat[0]);
				if (dat[1] == "1")
					list.enabled.push(dat[0]);
				else
					list.disabled.push(dat[0]);
			}
		}
		catch (e)
		{
			trace(e);
		}
		#end
		return list;
	}

	private static function updateModList()
	{
		#if FEATURE_MODS
		// Find all that are already ordered
		var list:Array<Array<Dynamic>> = [];
		var added:Array<String> = [];
		try
		{
			for (mod in CoolUtil.coolTextFile(#if mobile Sys.getCwd() + #end 'modsList.txt'))
			{
				var dat:Array<String> = mod.split("|");
				var folder:String = dat[0];
				if (folder.trim().length > 0
					&& FileSystem.exists(Paths.mods(folder))
					&& FileSystem.isDirectory(Paths.mods(folder))
					&& !added.contains(folder))
				{
					added.push(folder);
					list.push([folder, (dat[1] == "1")]);
				}
			}
		}
		catch (e)
		{
			trace(e);
		}

		// Scan for folders that aren't on modsList.txt yet
		for (folder in getModDirectories())
		{
			if (folder.trim().length > 0
				&& FileSystem.exists(Paths.mods(folder))
				&& FileSystem.isDirectory(Paths.mods(folder))
				&& !ignoreModFolders.contains(folder.toLowerCase())
				&& !added.contains(folder))
			{
				added.push(folder);
				list.push([folder, true]); // i like it false by default. -bb //Well, i like it True! -Shadow Mario (2022)
				// Shadow Mario (2023): What the fuck was bb thinking
			}
		}

		// Now save file
		var fileStr:String = '';
		for (values in list)
		{
			if (fileStr.length > 0)
				fileStr += '\n';
			fileStr += values[0] + '|' + (values[1] ? '1' : '0');
		}

		File.saveContent(#if mobile Sys.getCwd() + #end 'modsList.txt', fileStr);
		updatedOnState = true;
		// trace('Saved modsList.txt');
		#end
	}

	#if FEATURE_MODS
	/**
	 * The name of a zip without its extension, from its path or, on Android, the content:// address the file picker gives.
	 * The address has the file's path, encoded, as its last part, like `primary%3ADownload%2Fmod.zip`.
	 */
	static function zipName(path:String):String
	{
		var name:String = path.replace('\\', '/');
		if (name.startsWith('content://'))
			name = StringTools.urlDecode(name.substr(name.lastIndexOf('/') + 1));

		name = haxe.io.Path.withoutDirectory(name);
		name = name.substr(name.lastIndexOf(':') + 1);
		return haxe.io.Path.withoutExtension(name);
	}

	/**
	 * Installs a mod zip into the mods folder. The mod can sit at the root of the zip
	 * (installed under the zip's name) or inside a single folder (installed under that folder's name).
	 * The zip is read a part at a time and each file is written straight into the mod's folder,
	 * so mods bigger than the memory there is can be installed.
	 * @return The installed folder, or throws with the reason the zip was refused.
	 */
	public static function installZip(path:String):String
	{
		final input:Null<lime.utils.FileInput> = lime.utils.FileInput.open(path);
		if (input == null)
			throw 'Could not read the file.';

		try
		{
			final folder:String = installZipFrom(path, input);
			input.close();
			return folder;
		}
		catch (e:Dynamic)
		{
			input.close();
			throw e;
		}
	}

	static function installZipFrom(path:String, input:lime.utils.FileInput):String
	{
		final entries:Array<ZipEntry> = readZipEntries(input);

		var files:Array<{name:String, entry:ZipEntry}> = [];
		for (entry in entries)
		{
			var name:String = entry.name.replace('\\', '/');
			while (name.startsWith('./'))
				name = name.substr(2);
			if (name.length == 0 || name.endsWith('/') || name.startsWith('__MACOSX/') || haxe.io.Path.withoutDirectory(name) == '.DS_Store')
				continue;
			if (name.startsWith('/') || name.indexOf(':') != -1 || name.split('/').contains('..'))
				throw 'The zip has an unsafe path: $name';
			if (entry.encrypted)
				throw 'The zip is password protected.';
			if (entry.method != 0 && entry.method != 8)
				throw 'The zip uses a compression this can not read.';
			files.push({name: name, entry: entry});
		}

		if (files.length == 0)
			throw 'The zip is empty.';

		var isModRoot:String->Bool = function(prefix:String):Bool
		{
			for (file in files)
			{
				if (!file.name.startsWith(prefix))
					continue;
				var parts:Array<String> = file.name.substr(prefix.length).split('/');
				if ((parts.length == 1 && parts[0] == 'pack.json') || (parts.length > 1 && ignoreModFolders.contains(parts[0].toLowerCase())))
					return true;
			}
			return false;
		}

		var folder:String;
		var prefix:String = '';
		if (isModRoot(''))
			folder = zipName(path);
		else
		{
			var top:String = files[0].name.split('/')[0];
			for (file in files)
				if (!file.name.startsWith(top + '/'))
					throw 'The zip has no mod in it.';
			prefix = top + '/';
			if (!isModRoot(prefix))
				throw 'The zip has no mod in it.';
			folder = top;
		}

		folder = folder.trim();
		if (folder.length == 0 || folder == '.' || ignoreModFolders.contains(folder.toLowerCase()))
			throw 'The mod folder name "$folder" can not be used.';

		final buffer:haxe.io.Bytes = haxe.io.Bytes.alloc(ZIP_CHUNK);
		final inflated:haxe.io.Bytes = haxe.io.Bytes.alloc(ZIP_CHUNK);
		for (file in files)
		{
			var target:String = Paths.mods(folder + '/' + file.name.substr(prefix.length));
			FileSystem.createDirectory(haxe.io.Path.directory(target));
			extractZipEntry(input, file.entry, target, buffer, inflated);
		}

		return folder;
	}

	/**
	 * Deletes an installed mod's folder and everything in it.
	 */
	public static function deleteMod(folder:String):Void
	{
		if (folder.trim().length == 0 || folder.indexOf('/') != -1 || folder.indexOf('\\') != -1 || folder.indexOf('..') != -1)
			throw 'The mod folder name "$folder" can not be deleted.';

		deletePath(haxe.io.Path.removeTrailingSlashes(Paths.mods(folder)));
	}

	static function deletePath(path:String):Void
	{
		if (FileSystem.isDirectory(path))
		{
			for (name in FileSystem.readDirectory(path))
				deletePath(path + '/' + name);
			FileSystem.deleteDirectory(path);
		}
		else
			FileSystem.deleteFile(path);
	}

	static inline final ZIP_CHUNK:Int = 1 << 16;

	// Reads the zip's central directory, which lists every file with its sizes and where its data is
	static function readZipEntries(input:lime.utils.FileInput):Array<ZipEntry>
	{
		final size:Float = input.length;
		if (size < 22)
			throw 'This is not a valid zip file.';

		// The end of central directory record is in the last 22 bytes, or before them if the zip has a comment
		final tailLength:Int = Std.int(Math.min(size, 22 + 0xFFFF));
		final tail:haxe.io.Bytes = haxe.io.Bytes.alloc(tailLength);
		input.seek(size - tailLength);
		input.readFullBytes(tail, 0, tailLength);

		var end:Int = tailLength - 22;
		while (end >= 0 && tail.getInt32(end) != 0x06054b50)
			end--;
		if (end < 0)
			throw 'This is not a valid zip file.';

		final count:Int = tail.getUInt16(end + 10);
		final directorySize:Float = readUInt32(tail, end + 12);
		final directoryOffset:Float = readUInt32(tail, end + 16);
		if (count == 0xFFFF || directoryOffset == 4294967295.0 || directorySize == 4294967295.0)
			throw 'The zip is too big to read (zip64).';
		if (directoryOffset + directorySize > size)
			throw 'This is not a valid zip file.';

		final directory:haxe.io.Bytes = haxe.io.Bytes.alloc(Std.int(directorySize));
		input.seek(directoryOffset);
		input.readFullBytes(directory, 0, directory.length);

		final entries:Array<ZipEntry> = [];
		var pos:Int = 0;
		for (i in 0...count)
		{
			if (pos + 46 > directory.length || directory.getInt32(pos) != 0x02014b50)
				throw 'This is not a valid zip file.';

			final nameLength:Int = directory.getUInt16(pos + 28);
			final extraLength:Int = directory.getUInt16(pos + 30);
			final commentLength:Int = directory.getUInt16(pos + 32);
			if (pos + 46 + nameLength > directory.length)
				throw 'This is not a valid zip file.';

			final compressedSize:Float = readUInt32(directory, pos + 20);
			final offset:Float = readUInt32(directory, pos + 42);
			if (compressedSize == 4294967295.0 || offset == 4294967295.0)
				throw 'The zip is too big to read (zip64).';

			entries.push({
				name: directory.getString(pos + 46, nameLength),
				method: directory.getUInt16(pos + 10),
				encrypted: (directory.getUInt16(pos + 8) & 1) != 0,
				compressedSize: compressedSize,
				offset: offset
			});

			pos += 46 + nameLength + extraLength + commentLength;
		}

		return entries;
	}

	static function extractZipEntry(input:lime.utils.FileInput, entry:ZipEntry, target:String, buffer:haxe.io.Bytes, inflated:haxe.io.Bytes):Void
	{
		// The file's data follows its local header, whose name and extra field can differ in length from the directory's
		final header:haxe.io.Bytes = haxe.io.Bytes.alloc(30);
		input.seek(entry.offset);
		input.readFullBytes(header, 0, 30);
		if (header.getInt32(0) != 0x04034b50)
			throw 'This is not a valid zip file.';
		input.seek(entry.offset + 30 + header.getUInt16(26) + header.getUInt16(28));

		final output:Null<sys.io.FileOutput> = File.write(target, true);
		if (output == null)
			throw 'Could not write $target';

		try
		{
			var remaining:Float = entry.compressedSize;
			if (entry.method == 0)
			{
				while (remaining > 0)
				{
					final length:Int = Std.int(Math.min(remaining, buffer.length));
					input.readFullBytes(buffer, 0, length);
					output.writeBytes(buffer, 0, length);
					remaining -= length;
				}
			}
			else
			{
				final inflate:haxe.zip.Uncompress = new haxe.zip.Uncompress(-15);
				inflate.setFlushMode(haxe.zip.FlushMode.SYNC);

				var available:Int = 0;
				var pos:Int = 0;
				var done:Bool = false;
				while (!done)
				{
					if (pos == available)
					{
						if (remaining <= 0)
							throw 'The zip is damaged: $target';
						available = Std.int(Math.min(remaining, buffer.length));
						input.readFullBytes(buffer, 0, available);
						remaining -= available;
						pos = 0;
					}

					// A full output can leave more waiting, which the next read's call gives, or this one at the end of the file
					var full:Bool = false;
					do
					{
						final result:{done:Bool, read:Int, write:Int} = inflate.execute(buffer, pos, inflated, 0);
						output.writeBytes(inflated, 0, result.write);
						pos += result.read;
						done = result.done;
						full = result.write == inflated.length;
						if (!done && result.read == 0 && result.write == 0)
							throw 'The zip is damaged: $target';
					}
					while (!done && (pos < available || (full && remaining <= 0)));
				}

				inflate.close();
			}

			output.close();
		}
		catch (e:Dynamic)
		{
			output.close();
			throw e;
		}
	}

	static function readUInt32(bytes:haxe.io.Bytes, pos:Int):Float
	{
		final value:Int = bytes.getInt32(pos);
		return value < 0 ? value + 4294967296.0 : value;
	}
	#end

	public static function loadTopMod()
	{
		Mods.currentModDirectory = '';

		#if FEATURE_MODS
		if (!FileSystem.exists(Paths.mods('')))
			FileSystem.createDirectory(Paths.mods(''));
		var list:Array<String> = Mods.parseList().enabled;
		if (list != null && list[0] != null)
			Mods.currentModDirectory = list[0];
		#end

		backend.scripting.ModsStateRedirect.loadRedirects();
	}
}
