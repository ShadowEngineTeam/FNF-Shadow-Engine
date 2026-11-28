package debug.codename;

import backend.codename.MemoryUtil;
import backend.codename.RegisteryUtil;
import lime.utils.Log;
#if android
import android.os.Build;
import android.os.Build.VERSION;
#end
#if sys
import sys.io.Process;
#end
#if cpp
import cpp.Float64;
import cpp.UInt64;
#end

using StringTools;

#if cpp
#if windows
@:cppFileCode('#include <windows.h>')
#elseif (mac || ios)
@:cppFileCode('#include <mach-o/arch.h>')
#elseif webassembly
@:cppFileCode('#include <sys/utsname.h>\n#include <emscripten.h>')
#else
@:headerInclude('sys/utsname.h')
#end
#end
class SystemInfo extends FramerateCategory
{
	public static var osInfo:String = "Unknown";
	public static var gpuName:String = "Unknown";
	public static var cpuName:String = "Unknown";
	public static var totalMem:String = "Unknown";
	public static var totalSwapMem:String = "Unknown";
	public static var memType:String = "Unknown";

	static var __formattedSysText:String = "";

	#if webassembly
	static var cpuArchPending:Bool = false;
	#end

	public static function init()
	{
		Log.throwErrors = false;

		#if linux
		try
		{
			var fields:Map<String, String> = [];
			for (line in sys.io.File.getContent("/etc/os-release").split("\n"))
			{
				var index:Int = line.indexOf("=");
				if (index == -1)
					continue;

				var value:String = line.substr(index + 1).trim();
				if (value.length > 1 && (value.startsWith('"') || value.startsWith("'")))
					value = value.substring(1, value.length - 1);
				fields.set(line.substr(0, index).trim(), value);
			}

			if (fields.exists("PRETTY_NAME"))
				osInfo = fields.get("PRETTY_NAME");
			else if (fields.exists("NAME"))
				osInfo = '${fields.get("NAME")} ${fields.exists("VERSION") ? fields.get("VERSION") : ""}'.trim();
		}
		catch (e)
		{
			Log.error('Unable to grab OS Label: $e');
		}
		#elseif windows
		var windowsCurrentVersionPath = "SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion";
		var buildNumber = Std.parseInt(RegistryUtil.get(HKEY_LOCAL_MACHINE, windowsCurrentVersionPath, "CurrentBuildNumber"));
		var edition = RegistryUtil.get(HKEY_LOCAL_MACHINE, windowsCurrentVersionPath, "ProductName");

		var lcuKey = "WinREVersion"; // Last Cumulative Update Key On Older Windows Versions
		if (buildNumber >= 22000) // Windows 11 Initial Release Build Number
		{
			edition = edition.replace("Windows 10", "Windows 11");
			lcuKey = "LCUVer"; // Last Cumulative Update Key On Windows 11
		}

		var lcuVersion = RegistryUtil.get(HKEY_LOCAL_MACHINE, windowsCurrentVersionPath, lcuKey);

		osInfo = edition;

		if (lcuVersion != null && lcuVersion != "")
			osInfo += ' ${lcuVersion}';
		else if (lime.system.System.platformVersion != null && lime.system.System.platformVersion != "")
			osInfo += ' ${lime.system.System.platformVersion}';
		#elseif webassembly
		osInfo = runScript("(function(){var u=navigator.userAgent,m,o='Web',b='';"
			+ "if(m=u.match(/Android ([\\d.]+)/))o='Android '+m[1];"
			+ "else if(m=u.match(/OS ([\\d_]+) like Mac/))o='iOS '+m[1].replace(/_/g,'.');"
			+ "else if(/Windows/.test(u))o='Windows';"
			+ "else if(/CrOS/.test(u))o='ChromeOS';"
			+ "else if(/Mac OS X/.test(u))o='macOS';"
			+ "else if(/Linux/.test(u))o='Linux';"
			+ "if(m=u.match(/(Edg|OPR|Firefox|Chrome)\\/(\\d+)/))b=({Edg:'Edge',OPR:'Opera'}[m[1]]||m[1])+' '+m[2];"
			+ "else if(m=u.match(/Version\\/([\\d.]+).*Safari/))b='Safari '+m[1];"
			+ "return b?o+' ('+b+')':o;})()");
		if (osInfo == "")
			osInfo = "Unknown";
		#else
		if (lime.system.System.platformLabel != null
			&& lime.system.System.platformLabel != ""
			&& lime.system.System.platformVersion != null
			&& lime.system.System.platformVersion != "")
			osInfo = '${lime.system.System.platformLabel.replace(lime.system.System.platformVersion, "").trim()} ${lime.system.System.platformVersion}';
		else
			Log.error('Unable to grab OS Label');
		#end

		try
		{
			#if windows
			cpuName = RegistryUtil.get(HKEY_LOCAL_MACHINE, "HARDWARE\\DESCRIPTION\\System\\CentralProcessor\\0", "ProcessorNameString");
			#elseif mac
			var process = new Process("sysctl -a | grep brand_string"); // Somehow this isn't able to use the args but it still works
			if (process.exitCode() != 0)
				throw 'Could not fetch CPU information';

			cpuName = process.stdout.readAll().toString().trim().split(":")[1].trim();
			#elseif linux
			for (line in sys.io.File.getContent("/proc/cpuinfo").split("\n"))
			{
				if (line.startsWith("model name"))
				{
					cpuName = line.substr(line.indexOf(":") + 1).trim();
					break;
				}
			}

			if (cpuName == "Unknown")
			{
				var process = new Process("lscpu", []);
				if (process.exitCode() != 0)
					throw 'Could not fetch CPU information';

				for (line in process.stdout.readAll().toString().split("\n"))
				{
					var trimmedLine:String = line.trim();
					if (trimmedLine.startsWith("Model name:"))
					{
						cpuName = trimmedLine.substr(trimmedLine.indexOf(":") + 1).trim();
						break;
					}
				}
			}
			#elseif android
			cpuName = (VERSION.SDK_INT >= VERSION_CODES.S) ? Build.SOC_MODEL : Build.HARDWARE;
			#elseif ios
			cpuName = "Apple SoC";
			#elseif webassembly
			var threads:Null<Int> = Std.parseInt(runScript("String(navigator.hardwareConcurrency||'')"));
			if (threads != null && threads > 0)
				cpuName = '$threads Threads';
			runScript("(function(){var d=navigator.userAgentData;window.__seCpu=undefined;"
				+ "if(!d||!d.getHighEntropyValues){window.__seCpu='';return '';}"
				+ "d.getHighEntropyValues(['architecture','bitness']).then(function(v){"
				+ "window.__seCpu=(v.architecture||'')+(v.bitness?' '+v.bitness+'-bit':'');},function(){window.__seCpu='';});return '';})()");
			cpuArchPending = true;
			#end
		}
		catch (e)
		{
			Log.error('Unable to grab CPU Name: $e');
		}
		@:privateAccess
		if (FlxG.renderTile) // Blit doesn't enable the gpu. Idk if we should fix this
		{
			var context3D:Null<openfl.display3D.Context3D> = flixel.FlxG.stage.context3D;

			if (context3D != null && context3D.isBGFX)
			{
				var caps:lime.graphics.bgfx.BGFXCaps = context3D.bgfx.getCaps();
				var deviceName:String = #if webassembly webGPUName() #else context3D.bgfx.getDeviceName().split("/")[0].trim() #end;
				var rendererName:String = context3D.bgfx.getRendererName(caps.rendererType);
				gpuName = deviceName != "" ? '$deviceName ($rendererName)' : rendererName;
			}
			else if (context3D != null && context3D.gl != null)
			{
				gpuName = Std.string(context3D.gl.getParameter(context3D.gl.RENDERER)).split("/")[0].trim();
			}
			else
				Log.error('Unable to grab GPU Info');
		}

		#if webassembly
		var deviceMemory:Float = Std.parseFloat(runScript("String(navigator.deviceMemory||'')"));
		if (!Math.isNaN(deviceMemory) && deviceMemory > 0)
			totalMem = getSizeString(deviceMemory * 1024);
		#elseif cpp
		var mem:Float = MemoryUtil.getTotalMem();
		if (mem > 0)
			totalMem = getSizeString(mem);
		#end

		try
		{
			memType = MemoryUtil.getMemType();
		}
		catch (e)
		{
			Log.error('Unable to grab RAM Type: $e');
		}

		Log.throwErrors = true;

		var swap:Float = MemoryUtil.getTotalSwapMem();
		if (swap > 0)
			totalSwapMem = getSizeString(swap);
		formatSysInfo();
	}

	static inline function row(key:String, value:String):String
		return '<font color="#8A7E72">$key </font><font color="#E8E2D6">$value</font>';

	static function formatSysInfo()
	{
		var lines:Array<String> = [];

		#if android
		lines.push(row("Device:", '${Build.BRAND.charAt(0).toUpperCase() + Build.BRAND.substring(1)} ${Build.MODEL} (${Build.BOARD})'));
		#end
		if (osInfo != "Unknown")
			lines.push(row("System:", osInfo));
		if (cpuName != "Unknown")
			lines.push(row("CPU:", #if webassembly '$cpuName (${getCPUArch()})' #else '$cpuName ${getCPUArch()}' #end));

		if (gpuName != "Unknown" && gpuName != cpuName)
			lines.push(row("GPU:", gpuName));
		if (totalMem != "Unknown")
		{
			var mem:String = totalMem;
			if (memType != "Unknown")
				mem += ' $memType';
			if (totalSwapMem != "Unknown")
				mem += ' + $totalSwapMem SWAP';
			lines.push(row("Total MEM:", mem));
		}

		__formattedSysText = lines.join("\n");
	}

	static function getSizeString(size:Float):String
	{
		if (size < 1024)
			return Std.int(size) + " MB";
		else if (size < 1024 * 1024)
			return Std.int(size / 1024) + " GB";
		else
		{
			var tb = size / (1024 * 1024);
			return Std.int(tb) + "." + CoolUtil.addZeros(Std.string(Std.int((tb % 1) * 100)), 2) + " TB";
		}
	}

	public function new()
	{
		super("System Info");
	}

	public override function __enterFrame(t:Float)
	{
		if (alpha <= 0.05)
			return;

		#if webassembly
		if (cpuArchPending)
		{
			var arch:String = runScript("window.__seCpu===undefined?'?':window.__seCpu");
			if (arch != "?")
			{
				cpuArchPending = false;
				if (arch != "")
					cpuName = cpuName == "Unknown" ? arch : '$arch, $cpuName';
				formatSysInfo();
			}
		}
		#end

		_text = __formattedSysText;
		#if (cpp || hl)
		//_text += '${__formattedSysText == "" ? "" : "\n"}Garbage Collector: ${MemoryUtil.disableCount ? "OFF" : "ON"} (${MemoryUtil.disableCount})';
		#end

		this.text.htmlText = _text;
		super.__enterFrame(t);
	}

	#if webassembly
	static function webGPUName():String
	{
		return runScript("(function(){try{var c=document.createElement('canvas'),g=c.getContext('webgl')||c.getContext('experimental-webgl');"
			+ "var e=g&&g.getExtension('WEBGL_debug_renderer_info'),r=e?g.getParameter(e.UNMASKED_RENDERER_WEBGL):'';"
			+ "var m=/^ANGLE \\((.*)\\)$/.exec(r);if(m){var p=m[1].split(', ');r=p.length>1?p[1]:p[0];}"
			+ "r=r.replace(/^Vulkan [\\d.]+ \\((.*)\\)$/,'$1').replace(/^ANGLE \\w+ Renderer: /,'')"
			+ ".replace(/ \\(0x[0-9a-f]+\\).*$/i,'').replace(/ Direct3D.*$/,'').replace(/ \\(Subzero\\)/,'').split('/')[0].trim();"
			+ "var x=g&&g.getExtension('WEBGL_lose_context');if(x)x.loseContext();return r;}catch(_){return '';}})()");
	}

	static function runScript(script:String):String
	{
		return untyped __cpp__("::String(emscripten_run_script_string({0}.utf8_str()))", script);
	}
	#end

	#if windows
	@:functionCode('
		SYSTEM_INFO osInfo;

		GetSystemInfo(&osInfo);

		switch(osInfo.wProcessorArchitecture)
		{
			case 9:
				return ::String("x86_64");
			case 5:
				return ::String("ARM");
			case 12:
				return ::String("ARM64");
			case 6:
				return ::String("IA-64");
			case 0:
				return ::String("x86");
			default:
				return ::String("Unknown");
		}
	')
	#elseif (mac || ios)
	@:functionCode('
		const NXArchInfo *archInfo = NXGetLocalArchInfo();
    	return ::String(archInfo == NULL ? "Unknown" : archInfo->name);
	')
	#elseif cpp
	@:functionCode('
		struct utsname osInfo{};
		uname(&osInfo);
		return ::String(osInfo.machine);
	')
	#end
	@:noCompletion
	private static function getCPUArch():String
	{
		return "Unknown";
	}
}
