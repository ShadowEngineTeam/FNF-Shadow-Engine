package backend;

import openfl.events.UncaughtErrorEvent;
import openfl.events.ErrorEvent;
import openfl.errors.Error;

using StringTools;
using flixel.util.FlxArrayUtil;

/**
 * Crash Handler.
 * @author MAJigsaw77 and Homura Akemi (HomuHomu833)
 */
class CrashHandler
{
	public static function init():Void
	{
		#if FEATURE_NATIVE_CRASH_HANDLER
		backend.crash.NativeCrash.install('logs', lime.app.Application.current?.meta.get('name') ?? 'Shadow Engine');
		#end

		// loaderInfo is null until there is a window
		@:privateAccess openfl.Lib.current.__loaderInfo.uncaughtErrorEvents.addEventListener(UncaughtErrorEvent.UNCAUGHT_ERROR, onUncaughtError);
		untyped __global__.__hxcpp_set_critical_error_handler(onError);
	}

	private static function onUncaughtError(e:UncaughtErrorEvent):Void
	{
		e.preventDefault();
		e.stopPropagation();
		e.stopImmediatePropagation();

		var m:String = e.error;
		if (Std.isOfType(e.error, Error))
		{
			var err = cast(e.error, Error);
			m = '${err.message}';
		}
		else if (Std.isOfType(e.error, ErrorEvent))
		{
			var err = cast(e.error, ErrorEvent);
			m = '${err.text}';
		}
		var stack = haxe.CallStack.exceptionStack();
		var stackLabelArr:Array<String> = [];
		var stackLabel:String = "";
		for (e in stack)
		{
			switch (e)
			{
				case CFunction:
					stackLabelArr.push("Non-Haxe (C) Function");
				case Module(c):
					stackLabelArr.push('Module ${c}');
				case FilePos(parent, file, line, col):
					switch (parent)
					{
						case Method(cla, func):
							stackLabelArr.push('${file.replace('.hx', '')}.$func() [line $line]');
						case _:
							stackLabelArr.push('${file.replace('.hx', '')} [line $line]');
					}
				case LocalFunction(v):
					stackLabelArr.push('Local Function ${v}');
				case Method(cl, m):
					stackLabelArr.push('${cl} - ${m}');
			}
		}
		stackLabel = stackLabelArr.join('\r\n');

		#if lime_agent_active
		limeagent.Agent.fatal(e.error, stack);
		#end

		saveErrorMessage('$m\n$stackLabel');

		CoolUtil.showPopUp('$m\n$stackLabel', "Error!");
		#if FEATURE_DISCORD_RPC DiscordClient.shutdown(); #end
		lime.system.System.exit(1);
	}

	private static function onError(message:Dynamic):Void
	{
		var log:Array<String> = [];

		if (message != null && message.length > 0)
			log.push(message);

		log.push(haxe.CallStack.toString(haxe.CallStack.exceptionStack(true)));

		#if lime_agent_active
		limeagent.Agent.fatal(message);
		#end

		saveErrorMessage(log.join('\n'));

		CoolUtil.showPopUp(log.join('\n'), "Critical Error!");
		#if FEATURE_DISCORD_RPC DiscordClient.shutdown(); #end
		lime.system.System.exit(1);
	}

	private static function getGameInfo():String
	{
		final lines:Array<String> = [];

		try
		{
			lines.push('Version: ${lime.app.Application.current.meta.get('version')}');
			lines.push('System: ${lime.system.System.platformLabel}');
			lines.push('GPU: ${debug.codename.SystemInfo.gpuName}');
			if (FlxG.game != null && FlxG.state != null)
				lines.push('State: ${Type.getClassName(Type.getClass(FlxG.state))}');
			#if FEATURE_MODS
			lines.push('Mods: ${Mods.parseList().enabled.join(', ')}');
			#end
		}
		catch (e:haxe.Exception)
			lines.push('Could not get more: ${e.message}');

		return lines.join('\n');
	}

	private static function saveErrorMessage(message:String):Void
	{
		final folder:String = Sys.getCwd() + 'logs/';

		try
		{
			if (!FileSystem.exists(folder))
				FileSystem.createDirectory(folder);

			File.saveContent(folder + Date.now().toString().replace(' ', '-').replace(':', "'") + '.txt', '${getGameInfo()}\n\n$message');
		}
		catch (e:haxe.Exception)
			trace(message);
	}
}
