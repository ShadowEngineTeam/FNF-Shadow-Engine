package shaders;

#if sys
import flixel.addons.display.FlxRuntimeShader;
import lime.graphics.BGFXRenderContext;
import lime.system.ThreadPool;
import lime.system.WorkOutput;
import openfl.Lib;
import openfl.display.Shader;
import openfl.display3D._internal.ShaderCache;

/**
 * Compiles the engine's shaders and the `.frag`/`.vert` files in assets and mods ahead of time, on
 * worker threads, into openfl's shader cache. A shader is then loaded from the cache when it is
 * first used, instead of being compiled on the spot.
 */
class ShaderPrecompiler
{
	/**
	 * The threads shaders compile on. A WebAssembly build has a worker set aside for each of them, see project.hxp.
	 */
	public static inline final threadCount:Int = #if mobile 2 #else 4 #end;

	static var pool:Null<ThreadPool> = null;

	public static var busy(get, never):Bool;

	static function get_busy():Bool
		return pool != null;

	public static function compileAll(?onProgress:(done:Int, total:Int) -> Void, ?onComplete:Void->Void):Void
	{
		// Without threads the shaders compile when they are first used, as before
		if (#if !target.threaded true || #end !ShaderCache.enabled || busy || Lib.current.stage.context3D == null)
		{
			if (onComplete != null)
				onComplete();
			return;
		}

		final bgfx:BGFXRenderContext = Lib.current.stage.context3D.bgfx;
		final sources:Map<String, ShaderSources> = [];
		final errors:Map<String, String> = [];

		for (name => files in listShaderFiles())
		{
			try
			{
				final shader:FlxRuntimeShader = files.fragment != null && files.fragment.contains('RUNTIME_POST_EFFECT_SHADER') ? new RuntimePostEffectShader(files.fragment) : new FlxRuntimeShader(files.fragment,
					files.vertex);
				sources.set(name, process(shader));
			}
			catch (e:haxe.Exception)
			{
				errors.set(name, e.details());
			}
		}

		for (shaderClass in getShaderClasses())
		{
			final name:String = Type.getClassName(shaderClass);

			try
			{
				sources.set(name, process(Type.createInstance(shaderClass, [])));
			}
			catch (e:haxe.Exception)
			{
				errors.set(name, e.details());
			}
		}

		final jobs:Array<ShaderCompileJob> = [
			for (name => source in sources)
				if (!ShaderCache.exists(ShaderCache.getKey(bgfx, source.vertex, source.fragment, true))
					|| !ShaderCache.exists(ShaderCache.getKey(bgfx, source.vertex, source.fragment, false)))
					{name: name, vertex: source.vertex, fragment: source.fragment}
		];

		if (jobs.length == 0)
		{
			showErrors(errors);
			if (onComplete != null)
				onComplete();
			return;
		}

		#if target.threaded
		final queue:sys.thread.Deque<ShaderCompileJob> = new sys.thread.Deque();
		for (job in jobs)
			queue.add(job);

		final threads:Int = Std.int(Math.max(1, Math.min(threadCount, jobs.length)));
		var finishedThreads:Int = 0;
		var done:Int = 0;

		final finishThread:Void->Void = function()
		{
			if (++finishedThreads < threads)
				return;

			pool = null;
			showErrors(errors);
			if (onComplete != null)
				onComplete();
		};

		pool = new ThreadPool(0, threads);
		pool.onProgress.add(function(result:ShaderCompileResult)
		{
			if (result.error != null)
				errors.set(result.name, result.error);

			if (onProgress != null)
				onProgress(++done, jobs.length);
		});
		pool.onComplete.add(function(_) finishThread());
		pool.onUncaughtError.add(function(e:haxe.Exception)
		{
			errors.set('Shader compilation thread', e.details());
			finishThread();
		});

		for (_ in 0...threads)
			pool.run(compileJob, ({queue: queue, bgfx: bgfx} : ShaderCompileState));
		#end
	}

	/**
	 * The sources a shader is compiled from: its own, with what openfl adds to them
	 */
	@:access(openfl.display.Shader)
	static function process(shader:Shader):ShaderSources
	{
		shader.__context = Lib.current.stage.context3D;
		shader.__processOnly = true;
		shader.__initGL();

		return {vertex: shader.__processedVertexSource, fragment: shader.__processedFragmentSource};
	}

	static function getShaderClasses():Array<Class<Shader>>
	{
		final classes:Array<Class<Shader>> = [
			shaders.RGBPalette.RGBPaletteShader,
			shaders.ColorSwap.ColorSwapShader,
			shaders.OverlayShader,
			shaders.WiggleEffect.WiggleShader
		];

		#if FEATURE_MOBILE_CONTROLS
		classes.push(mobile.objects.TouchButton.ButtonBrightnessShader);
		#end

		return classes;
	}

	/**
	 * The shaders in `shaders/` folders, by name, as FunkinLua's `initLuaShader` finds them
	 */
	static function listShaderFiles():Map<String, ShaderFiles>
	{
		final folders:Array<String> = [Paths.getPreloadPath('shaders/')];

		#if FEATURE_MODS
		folders.push(Paths.mods('shaders/'));
		for (mod in Mods.getModDirectories())
			folders.push(Paths.mods(mod + '/shaders/'));
		#end

		final files:Map<String, ShaderFiles> = [];

		for (folder in folders)
		{
			if (!FileSystem.exists(folder) || !FileSystem.isDirectory(folder))
				continue;

			for (file in FileSystem.readDirectory(folder))
			{
				final ext:String = haxe.io.Path.extension(file).toLowerCase();
				if (ext != 'frag' && ext != 'vert')
					continue;

				final name:String = folder + haxe.io.Path.withoutExtension(file);
				if (!files.exists(name))
					files.set(name, {fragment: null, vertex: null});

				try
				{
					final content:Null<String> = File.getContent(folder + file);

					if (ext == 'frag')
						files.get(name).fragment = content;
					else
						files.get(name).vertex = content;
				}
				catch (e:haxe.Exception) {}
			}
		}

		return files;
	}

	static function showErrors(errors:Map<String, String>):Void
	{
		for (shader => error in errors)
			trace('Could not pre-compile shader $shader:\n$error');
	}

	#if target.threaded
	static function compileJob(state:ShaderCompileState, output:WorkOutput):Void
	{
		final job:Null<ShaderCompileJob> = state.queue.pop(false);

		if (job == null)
		{
			output.sendComplete();
			return;
		}

		var error:Null<String> = null;

		try
		{
			error = ShaderCache.precompile(state.bgfx, job.vertex, job.fragment);
		}
		catch (e:haxe.Exception)
		{
			error = e.details();
		}

		output.sendProgress(({name: job.name, error: error} : ShaderCompileResult));
	}
	#end
}

typedef ShaderFiles =
{
	var fragment:Null<String>;
	var vertex:Null<String>;
}

typedef ShaderSources =
{
	var vertex:String;
	var fragment:String;
}

typedef ShaderCompileJob =
{
	var name:String;
	var vertex:String;
	var fragment:String;
}

#if target.threaded
typedef ShaderCompileState =
{
	var queue:sys.thread.Deque<ShaderCompileJob>;
	var bgfx:BGFXRenderContext;
}
#end

typedef ShaderCompileResult =
{
	var name:String;
	var error:Null<String>;
}
#end
