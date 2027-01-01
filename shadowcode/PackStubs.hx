import haxe.crypto.Crc32;
import haxe.io.Bytes;
import haxe.io.Path;
import haxe.zip.Compress;
import haxe.zip.Entry;
import haxe.zip.Writer;
import sys.FileSystem;
import sys.io.File;

/**
 * Packs what Shadow Code needs to know about the engine into one zip.
 * In a build of the engine it runs at its end, because that's when Haxe writes export_classes.info. Without that file mods can't be compiled for it.
 */
class PackStubs
{
	static final entries:List<Entry> = new List<Entry>();

	static function main():Void
	{
		pack(Sys.args()[0], Sys.args()[1]);
	}

	public static function pack(output:String, ?exportedClasses:String):Void
	{
		final versionFile:String = 'shadowcode/stubs/version.txt';

		// It's the first file a build writes, stubs older than it are from classes that were removed
		addFolder('shadowcode/stubs/src', 'src', FileSystem.stat(versionFile).mtime.getTime());
		addFile(versionFile, 'version.txt');
		addFile('shadowcode/stubs/defines.hxml', 'defines.hxml');
		if (exportedClasses != null)
		{
			// Only for the classes that the build has no stubs of
			addFolder('shadowcode/constant_stubs/src', 'src', 0);
			addFolder('shadowcode/template', 'template', 0);
			addFile(exportedClasses, 'export_classes.info');
			File.saveContent('shadowcode/stubs/mod.hxml', getBuildFile(File.getContent(versionFile)));
			addFile('shadowcode/stubs/mod.hxml', 'mod.hxml');
		}

		File.saveContent('shadowcode/stubs/scripts.json', ScriptFunctions.toJson());
		addFile('shadowcode/stubs/scripts.json', 'scripts.json');

		FileSystem.createDirectory(Path.directory(output));
		final file:sys.io.FileOutput = File.write(output);
		new Writer(file).write(entries);
		file.close();

		Sys.println('Packed ${entries.length} files for Shadow Code in $output');
	}

	/**
	 * Builds a mod without Shadow Code.
	 */
	static function getBuildFile(version:String):String
	{
		return [
			'# Unpack classes.zip as "stubs", next to the "source" folder of the mod, then run:',
			'# haxe stubs/mod.hxml --cppia mymod.cppia',
			'--class-path stubs/src',
			'--class-path source',
			'-D dll_import=stubs/export_classes.info',
			'stubs/defines.hxml',
			"--macro haxe.macro.Compiler.addGlobalMetadata('', '@:runtime', true, false, true)",
			'--resource stubs/version.txt@shadow_engine_version:$version',
			'# Only for the mod: errors have its files and lines with this',
			'-debug',
			'Main'
		].join('\n');
	}

	static function addFolder(path:String, name:String, oldest:Float):Void
	{
		for (file in FileSystem.readDirectory(path))
		{
			if (FileSystem.isDirectory('$path/$file'))
				addFolder('$path/$file', '$name/$file', oldest);
			else if (FileSystem.stat('$path/$file').mtime.getTime() >= oldest)
				addFile('$path/$file', '$name/$file');
		}
	}

	static function addFile(path:String, name:String):Void
	{
		// Shadow Code would write a file that's there twice again for every build of a mod, and Haxe then puts classes of the engine into the mod
		if (Lambda.exists(entries, entry -> entry.fileName == name))
			return;

		final bytes:Bytes = File.getBytes(path);
		// Zips want the data without the 2 bytes before it and the 4 after it that zlib adds
		final compressed:Bytes = Compress.run(bytes, 9);

		entries.add({
			fileName: name,
			fileSize: bytes.length,
			fileTime: FileSystem.stat(path).mtime,
			compressed: true,
			dataSize: compressed.length - 6,
			data: compressed.sub(2, compressed.length - 6),
			crc32: Crc32.make(bytes)
		});
	}
}
