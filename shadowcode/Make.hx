import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import sys.io.Process;

using StringTools;

/**
 * Works in the source code of any FNF engine that is built with Lime, without changing it:
 *
 * 1. Put this folder next to its Project.xml or project.hxp, and install its libraries
 * 2. Run `haxe shadowcode/make.hxml` there
 * 3. Choose shadowcode/classes.zip in Shadow Code
 *
 * Works with the older versions of Haxe that many engines need, so nothing newer than 4.2 can be used in this folder.
 * Only reads the code of the engine, so it's a lot faster than building it.
 */
class Make
{
	static final PROJECTS:Array<String> = ['project.hxp', 'Project.hxp', 'Project.xml', 'project.xml'];

	static function main():Void
	{
		final project:Null<String> = Lambda.find(PROJECTS, (name) -> FileSystem.exists(name));
		if (project == null)
			fail('There is no Project.xml or project.hxp here. Put the shadowcode folder next to it, and run this from there.');

		final platform:String = Sys.args().length > 0 ? Sys.args()[0] : switch (Sys.systemName())
		{
			case 'Windows': 'windows';
			case 'Mac': 'mac';
			default: 'linux';
		};
		Sys.println('Asking Lime how the engine is compiled for $platform...');
		final lime:Process = new Process('haxelib', ['run', 'lime', 'display', platform, '-release']);
		final flags:String = lime.stdout.readAll().toString();
		final errors:String = lime.stderr.readAll().toString();
		if (lime.exitCode() != 0 || !~/^(-cp|--class-path) /m.match(flags))
			fail('Lime could not do it, are all of the libraries installed?\n$flags\n$errors');

		// Without the first line of XML files, that has a version of its own
		final code:String = ~/<\?.*?\?>/.replace(File.getContent(project), '');
		final name:String = ScriptTypes.or(find(code, [~/<app\s[^>]*\btitle="([^"]+)"/, ~/\bTITLE\w*(?::String)? *= *["']([^"]+?)["'];/, ~/\btitle *= *["']([^"]+?)["'];/]), Path.withoutDirectory(Path.removeTrailingSlashes(Sys.getCwd())));
		// Most of them start with the name of the game
		final short:String = ~/^Friday Night Funkin.?[:\- ]+/.replace(name, '');
		final version:String = ScriptTypes.or(find(code, [~/<app\s[^>]*\bversion="([^"]+)"/, ~/\bVERSION(?::String)? *= *["']([^"']+)["']/, ~/\bversion *= *["']([^"']+)["']/]), '');
		// Newer versions of Lime have it alone in a line
		final mainClass:String = ScriptTypes.or(find(flags, [~/^([\w.]+)\r?$/m]), ScriptTypes.or(find(code, [~/<app\s[^>]*\bmain="([\w.]+)"/, ~/\bMAIN_CLASS(?::String)? *= *["']([\w.]+)["']/, ~/\bmain *= *["']([\w.]+)["']/]), 'Main'));

		// Its own main class starts the game and needs files that only a build makes
		final arguments:Array<String> = [for (line in flags.split('\n')) line.trim()].filter((line) -> line.startsWith('-') && !~/^(-main|-cpp|--cpp|--no-output|--cmd|-cmd|-D dll_export\b)/.match(line));
		FileSystem.createDirectory('shadowcode/stubs');
		File.saveContent('shadowcode/stubs/make.hxml', arguments.concat([
			'-cp shadowcode',
			'--macro ClassesMacro.generate(\'shadowcode/stubs/src\', null, ${quote(short)}, ${quote(version)})',
			mainClass,
			'-cpp shadowcode/stubs/none',
			'--no-output'
		]).join('\n'));

		Sys.println('Reading the classes of $short $version...');
		if (Sys.command('haxe', ['shadowcode/stubs/make.hxml']) != 0)
			fail('Haxe could not read the engine, the errors are above.');

		PackStubs.pack('shadowcode/classes.zip');
		Sys.println('Done. Choose it in Shadow Code: ${Path.normalize(FileSystem.absolutePath('shadowcode/classes.zip'))}');
	}

	static function find(code:String, patterns:Array<EReg>):Null<String>
	{
		for (pattern in patterns)
			if (pattern.match(code))
				return pattern.matched(1).htmlUnescape();

		return null;
	}

	static function quote(text:String):String
	{
		return "'" + text.replace('\\', '\\\\').replace("'", "\\'").replace('$', '$$') + "'";
	}

	static function fail(message:String):Void
	{
		Sys.println(message);
		Sys.exit(1);
	}
}
