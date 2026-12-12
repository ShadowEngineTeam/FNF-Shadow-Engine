package backend;

#if FEATURE_MODS
import hxarchive.ArchiveEntry;
import hxarchive.ArchiveReader;
#end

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
	 * The name of an archive without its extensions, from its path or, on Android, the content:// address the file picker gives.
	 * The address has the file's path, encoded, as its last part, like `primary%3ADownload%2Fmod.zip`.
	 */
	static function archiveName(path:String):String
	{
		var name:String = path.replace('\\', '/');
		if (name.startsWith('content://'))
			name = StringTools.urlDecode(name.substr(name.lastIndexOf('/') + 1));

		name = haxe.io.Path.withoutDirectory(name);
		name = name.substr(name.lastIndexOf(':') + 1);
		name = haxe.io.Path.withoutExtension(name);
		// mod.tar.gz and the like
		if (name.toLowerCase().endsWith('.tar'))
			name = name.substr(0, name.length - 4);
		return name;
	}

	/**
	 * Installs a mod archive (zip, 7z, rar or tar) into the mods folder. The mod can sit at the root of the archive
	 * (installed under the archive's name) or inside a single folder (installed under that folder's name).
	 * The archive is read a part at a time and each file is written straight into the mod's folder,
	 * so mods bigger than the memory there is can be installed.
	 * @return The installed folder, or throws with the reason the archive was refused.
	 */
	public static function installArchive(path:String):String
	{
		// The archive is read twice: first its file names, to know where the mod is in it, then its files
		final names:Array<String> = [];
		readArchive(path, function(reader:ArchiveReader, entry:ArchiveEntry, name:String):Void names.push(name));

		if (names.length == 0)
			throw 'The archive is empty.';

		var isModRoot:String->Bool = function(prefix:String):Bool
		{
			for (name in names)
			{
				if (!name.startsWith(prefix))
					continue;
				var parts:Array<String> = name.substr(prefix.length).split('/');
				if ((parts.length == 1 && parts[0] == 'pack.json') || (parts.length > 1 && ignoreModFolders.contains(parts[0].toLowerCase())))
					return true;
			}
			return false;
		}

		var folder:String;
		var prefix:String = '';
		if (isModRoot(''))
			folder = archiveName(path);
		else
		{
			var top:String = names[0].split('/')[0];
			for (name in names)
				if (!name.startsWith(top + '/'))
					throw 'The archive has no mod in it.';
			prefix = top + '/';
			if (!isModRoot(prefix))
				throw 'The archive has no mod in it.';
			folder = top;
		}

		folder = folder.trim();
		if (folder.length == 0 || folder == '.' || ignoreModFolders.contains(folder.toLowerCase()))
			throw 'The mod folder name "$folder" can not be used.';

		final buffer:haxe.io.Bytes = haxe.io.Bytes.alloc(1 << 16);
		readArchive(path, function(reader:ArchiveReader, entry:ArchiveEntry, name:String):Void
		{
			var target:String = Paths.mods(folder + '/' + name.substr(prefix.length));
			FileSystem.createDirectory(haxe.io.Path.directory(target));

			final output:Null<sys.io.FileOutput> = File.write(target, true);
			if (output == null)
				throw 'Could not write $target';

			try
			{
				var count:Int;
				while ((count = reader.readData(buffer, 0, buffer.length)) > 0)
					output.writeBytes(buffer, 0, count);
				output.close();
			}
			catch (e:Dynamic)
			{
				output.close();
				throw e;
			}
		});

		return folder;
	}

	#if webassembly
	public static function installPickedFolder(path:String):String
	{
		final folder:String = haxe.io.Path.withoutDirectory(path).trim();
		if (folder.length == 0 || folder == '.' || folder == '..' || ignoreModFolders.contains(folder.toLowerCase()))
			throw 'The mod folder name "$folder" can not be used.';
		if (!FileSystem.exists(path + '/pack.json') && !Lambda.exists(FileSystem.readDirectory(path), name ->
			ignoreModFolders.contains(name.toLowerCase()) && FileSystem.isDirectory(path + '/' + name)))
			throw 'The folder has no mod in it.';

		final target:String = Paths.mods(folder);
		if (FileSystem.exists(target))
			throw 'A mod named "$folder" is already installed.';
		try
		{
			// OPFS cannot move directories. Remove the new folder if the copy fails.
			copyPickedFolder(path, target);
		}
		catch (error:Dynamic)
		{
			if (FileSystem.exists(target))
				deletePath(target);
			throw error;
		}
		return folder;
	}

	static function copyPickedFolder(source:String, dest:String):Void
	{
		FileSystem.createDirectory(dest);
		for (name in FileSystem.readDirectory(source))
		{
			final path:String = source + '/' + name;
			if (FileSystem.isDirectory(path))
				copyPickedFolder(path, dest + '/' + name);
			else if (name != '.DS_Store')
				sys.io.File.copy(path, dest + '/' + name);
		}
	}

	public static function releasePickedMod(path:String):Void
	{
		final staging:EReg = ~/^\/tmp\/(filedialog|filedrop)\/\d+\/[^\/\\]+$/;
		if (!staging.match(path) || path.endsWith('/.') || path.endsWith('/..'))
			return;
		try
		{
			deletePath(haxe.io.Path.directory(path));
		}
		catch (error:haxe.Exception)
		{
			trace('Could not release the imported file: ${error.message}');
		}
	}
	#end

	// Calls onFile for each file in the archive that gets installed, with its cleaned up name
	static function readArchive(path:String, onFile:(ArchiveReader, ArchiveEntry, String) -> Void):Void
	{
		// lime opens Android's content:// addresses too
		final input:Null<lime.utils.FileInput> = lime.utils.FileInput.open(path);
		if (input == null)
			throw 'Could not read the file.';

		var reader:ArchiveReader;
		try
		{
			reader = ArchiveReader.open({
				length: input.length,
				read: function(buffer:haxe.io.Bytes, position:Int, length:Int):Int
				{
					try
					{
						return input.readBytes(buffer, position, length);
					}
					catch (e:haxe.io.Eof)
					{
						return 0;
					}
				},
				seek: input.seek
			});
		}
		catch (e:Dynamic)
		{
			input.close();
			throw e == 'Unrecognized archive format' ? 'This is not an archive this can read (zip, 7z, rar or tar).' : e;
		}
		reader.onClose = input.close;

		try
		{
			var entry:Null<ArchiveEntry>;
			while ((entry = reader.next()) != null)
			{
				if (!entry.isFile)
					continue;

				var name:String = entry.name.replace('\\', '/');
				while (name.startsWith('./'))
					name = name.substr(2);
				if (name.length == 0 || name.startsWith('__MACOSX/') || haxe.io.Path.withoutDirectory(name) == '.DS_Store')
					continue;
				if (name.startsWith('/') || name.indexOf(':') != -1 || name.split('/').contains('..'))
					throw 'The archive has an unsafe path: $name';

				onFile(reader, entry, name);
			}
			reader.close();
		}
		catch (e:Dynamic)
		{
			reader.close();
			throw e;
		}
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
