package backend;

#if windows
@:buildXml('
<target id="haxe">
	<section if="mingw">
		<lib name="-ldwmapi" />
	</section>

	<section unless="mingw">
		<lib name="dwmapi.lib" />
	</section>
</target>
')
@:cppFileCode('
#include <windows.h>
#include <dwmapi.h>
')
#end
@:headerCode('#include <thread>')
class Native
{
	public static function disableErrorReporting():Void
	{
		#if windows
		untyped __cpp__('SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX)');
		#end
	}

	public static function disableWindowsGhosting():Void
	{
		#if windows
		untyped __cpp__('DisableProcessWindowsGhosting()');
		#end
	}

	public static function setConsoleOutputToUTF8():Void
	{
		#if windows
		untyped __cpp__('SetConsoleOutputCP(CP_UTF8);');
		#end
	}

	@:functionCode('
        return std::thread::hardware_concurrency();
    ')
	public static function getCPUThreadsCount():Int
	{
		return 1;
	}
}
