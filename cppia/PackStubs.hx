import haxe.crypto.Crc32;
import haxe.io.Bytes;
import haxe.io.Path;
import haxe.zip.Compress;
import haxe.zip.Entry;
import haxe.zip.Writer;
import sys.FileSystem;
import sys.io.File;

/**
 * Packs what CPPIA mods need to be compiled into one zip, for the engine to ship.
 * It runs after the engine is built, because Haxe writes export_classes.info at the end.
 */
class PackStubs
{
	static final entries:List<Entry> = new List<Entry>();

	static function main():Void
	{
		final output:String = Sys.args()[0];
		final versionFile:String = 'cppia/stubs/version.txt';

		// It's the first file a build writes, stubs older than it are from classes that were removed
		addFolder('cppia/stubs/src', 'src', FileSystem.stat(versionFile).mtime.getTime());
		addFolder('cppia/constant_stubs/src', 'src', 0);
		addFolder('cppia/template', 'template', 0);
		addFile(Sys.args()[1], 'export_classes.info');
		addFile(versionFile, 'version.txt');
		addFile('cppia/stubs/defines.hxml', 'defines.hxml');
		File.saveContent('cppia/stubs/mod.hxml', getBuildFile(File.getContent(versionFile)));
		addFile('cppia/stubs/mod.hxml', 'mod.hxml');

		File.saveContent('cppia/stubs/scripts.json', ScriptFunctions.toJson());
		addFile('cppia/stubs/scripts.json', 'scripts.json');

		FileSystem.createDirectory(Path.directory(output));
		final file:sys.io.FileOutput = File.write(output);
		new Writer(file).write(entries);
		file.close();

		Sys.println('Packed ${entries.length} files for CPPIA mods in $output');
	}

	/**
	 * Builds a mod without Shadow Code.
	 */
	static function getBuildFile(version:String):String
	{
		return [
			'# Unpack cppia.zip as "stubs", next to the "source" folder of the mod, then run:',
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
