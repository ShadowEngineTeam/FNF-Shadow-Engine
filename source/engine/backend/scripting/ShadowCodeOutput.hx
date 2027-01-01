package backend.scripting;

#if FEATURE_SHADOWCODE
import haxe.Http;
import haxe.Json;
import haxe.PosInfos;
import sys.thread.Deque;
import sys.thread.Thread;

/**
 * Sends the traces of CPPIA mods to the Output tab of Shadow Code, along with what the engine says about loading them.
 */
#if emscripten
@:cppInclude('emscripten.h')
@:cppInclude('string')
#end
class ShadowCodeOutput
{
	/**
	 * The engine's classes whose traces are about the mods.
	 */
	static final ENGINE_CLASSES:Array<String> = [Type.getClassName(CppiaMods), Type.getClassName(CppiaMod), Type.getClassName(CppiaHotReload)];

	#if !emscripten
	/**
	 * How long to collect traces before sending them, in seconds.
	 */
	static final INTERVAL:Float = 0.1;

	static final TIMEOUT:Float = 1;

	static final traces:Deque<{mods:Array<String>, text:String}> = new Deque<{mods:Array<String>, text:String}>();
	#end

	public static function start():Void
	{
		#if !emscripten
		Thread.create(sendTraces);
		#end

		final print:(Dynamic, ?PosInfos) -> Void = haxe.Log.trace;
		haxe.Log.trace = (value:Dynamic, ?infos:PosInfos) ->
		{
			print(value, infos);

			if (infos == null)
				return;

			final mods:Array<String> = ENGINE_CLASSES.contains(infos.className) ? CppiaMods.watchedMods : CppiaMods.getModsWithClass(infos.className);
			if (mods.length > 0)
			{
				final text:String = haxe.Log.formatOutput(value, infos);
				#if emscripten
				for (mod in mods)
					sendToPage(mod, '$text\n');
				#else
				traces.add({mods: mods, text: text});
				#end
			}
		};
	}

	#if emscripten
	/**
	 * The editor is another page of the same website.
	 */
	static function sendToPage(mod:String, text:String):Void
	{
		// The page waits for every thread when it collects garbage, so none can wait for the page then
		untyped __cpp__('
			std::string target({0}.utf8_str()), copy({1}.utf8_str());
			::hx::AutoGCFreeZone freeZone;
			MAIN_THREAD_EM_ASM({
				Module["shadowCode"] = Module["shadowCode"] || new BroadcastChannel("shadow-code-game");
				Module["shadowCode"].postMessage({mod: UTF8ToString($0), text: UTF8ToString($1)});
			}, target.c_str(), copy.c_str())', mod, text);
	}
	#else
	static function sendTraces():Void
	{
		while (true)
		{
			final texts:Map<String, StringBuf> = new Map<String, StringBuf>();
			var next:Null<{mods:Array<String>, text:String}> = traces.pop(true);
			while (next != null)
			{
				for (mod in next.mods)
				{
					if (!texts.exists(mod))
						texts.set(mod, new StringBuf());
					texts.get(mod).add('${next.text}\n');
				}
				next = traces.pop(false);
			}

			for (mod => text in texts)
				send(mod, text.toString());

			Sys.sleep(INTERVAL);
		}
	}

	static function send(mod:String, text:String):Void
	{
		// Shadow Code leaves its address there while it has the project open
		final file:String = 'projects/$mod/.shadowcode/address';
		try
		{
			if (!FileSystem.exists(file))
				return;

			final http:Http = new Http(File.getContent(file));
			http.cnxTimeout = TIMEOUT;
			http.setPostData(Json.stringify({id: 1, method: 'game.trace', params: {text: text}}));
			http.request(true);
		}
		catch (e:Dynamic)
		{
			// It was just closed, or crashed and left the file behind
		}
	}
	#end
}
#end
