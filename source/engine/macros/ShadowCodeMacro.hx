package macros;

#if macro
import haxe.io.Path;
import haxe.macro.Compiler;
import haxe.macro.Context;
import sys.FileSystem;
import sys.io.File;

using StringTools;

/**
 * Builds Shadow Code from its submodule and puts it in the engine's export folder.
 */
class ShadowCodeMacro
{
	static final FOLDER:String = 'shadowcode';

	/**
	 * What has to be installed already, nothing is installed from here.
	 */
	static final DEPENDENCIES:String = [
		'Make sure that all dependencies are installed:',
		'- On Linux, the development packages of GTK 3 and WebKitGTK 4.1'
	].join('\n');

	/**
	 * @param exportFolder Where the game is exported to
	 * @param defines The platform and architecture to build it for
	 */
	public static function build(exportFolder:String, defines:Array<String>):Void
	{
		if (Context.defined('display'))
			return;

		if (!FileSystem.exists('$FOLDER/common.hxml') || !FileSystem.exists('$FOLDER/native/efsw/src'))
			fail('ShadowCode submodule are missing, run "git submodule update --init --recursive" to install them.'); 

		final buildFolder:String = 'export/engine-${defines.join('-')}';
		final args:Array<String> = ['--cwd', FOLDER, 'common.hxml', '--cpp', buildFolder];
		for (define in defines)
		{
			args.push('-D');
			args.push(define);
		}
		run('haxe', args);
		// Then nobody has to install Haxe to use it
		if (File.getContent('$FOLDER/$buildFolder/Options.txt').contains('LIBHAXE='))
			Compiler.define('SHADOWCODE_LIBHAXE');

		final program:String = 'ShadowCode' + (defines.contains('windows') ? '.exe' : '');
		final output:String = Path.join([exportFolder, FOLDER]);
		FileSystem.createDirectory(output);
		File.copy('$FOLDER/$buildFolder/$program', '$output/$program');
		if (Sys.systemName() != 'Windows')
			run('chmod', ['+x', '$output/$program']);

		Sys.println('Built Shadow Code in $output');
	}

	static function run(program:String, args:Array<String>):Void
	{
		if (Sys.command(program, args) != 0)
			fail('"$program ${args.join(' ')}" failed.\n$DEPENDENCIES');
	}

	static function fail(message:String):Void
	{
		Context.fatalError('Shadow Code failed to compile: $message\nYou may skip it with -D NO_FEATURE_SHADOWCODE', Context.currentPos());
	}
}
#end
