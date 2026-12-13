package shaders;

import flixel.addons.display.FlxRuntimeShader;
import lime.graphics.BGFXRenderContext;
import lime.system.ThreadPool;
import lime.system.WorkOutput;
import openfl.Lib;
import openfl.display.Shader;
import shaders.ShaderSourceFiles.ShaderFiles;
import openfl.display3D._internal.ShaderCache;

/**
 * Compiles the engine's shaders and the GLSL and HLSL shader files in assets and mods ahead of time, on
 * worker threads, into openfl's shader cache. A shader is then loaded from the cache when it is
 * first used, instead of being compiled on the spot.
 */
class ShaderPrecompiler
{
	/**
	 * Whether shaders compile on worker threads. The web compiles them on the main thread, one a frame,
	 * since running the shader compiler on several of its threads at once crashes the page.
	 */
	public static inline final threaded:Bool = #if (target.threaded && !emscripten) true #else false #end;

	/**
	 * The threads shaders compile on.
	 */
	public static inline final threadCount:Int = #if mobile 2 #else 4 #end;

	static var running:Bool = false;

	public static var busy(get, never):Bool;

	static function get_busy():Bool
		return running;

	/**
	 * Compiles every shader that is not in the cache yet.
	 */
	public static function compileAll(?onProgress:(done:Int, total:Int) -> Void, ?onComplete:Void->Void):Void
	{
		if (busy)
		{
			if (onComplete != null)
				onComplete();
			return;
		}

		run(getJobs(), onProgress, onComplete);
	}

	/**
	 * Compiles `jobs` from `getJobs()`, on worker threads where `threaded`, otherwise one a frame on the main thread.
	 * The callbacks run on the main thread.
	 */
	public static function run(jobs:Array<ShaderCompileJob>, ?onProgress:(done:Int, total:Int) -> Void, ?onComplete:Void->Void):Void
	{
		if (jobs.length == 0)
		{
			if (onComplete != null)
				onComplete();
			return;
		}

		running = true;

		final errors:Map<String, String> = [];
		var done:Int = 0;

		final finish:Void->Void = function()
		{
			running = false;
			showErrors(errors);
			if (onComplete != null)
				onComplete();
		};

		final progress:ShaderCompileResult->Void = function(result:ShaderCompileResult)
		{
			if (result.error != null)
				errors.set(result.name, result.error);

			if (onProgress != null)
				onProgress(++done, jobs.length);
		};

		#if target.threaded
		if (threaded)
		{
			final queue:sys.thread.Deque<ShaderCompileJob> = new sys.thread.Deque();
			for (job in jobs)
				queue.add(job);

			final threads:Int = Std.int(Math.max(1, Math.min(threadCount, jobs.length)));
			var finishedThreads:Int = 0;

			final finishThread:Void->Void = function()
			{
				if (++finishedThreads == threads)
					finish();
			};

			final pool:ThreadPool = new ThreadPool(0, threads);
			pool.onProgress.add(progress);
			pool.onComplete.add(function(_) finishThread());
			pool.onUncaughtError.add(function(e:haxe.Exception)
			{
				errors.set('Shader compilation thread', e.details());
				finishThread();
			});

			for (_ in 0...threads)
				pool.run(poolJob, queue);
			return;
		}
		#end

		final queue:Array<ShaderCompileJob> = jobs.copy();
		final onUpdate:lime.app.Event<Float->Void> = lime.app.Application.current.onUpdate;
		var compileNext:Float->Void = null;
		compileNext = function(_)
		{
			final job:ShaderCompileJob = queue.shift();
			progress({name: job.name, error: compile(job)});

			if (queue.length == 0)
			{
				onUpdate.remove(compileNext);
				finish();
			}
		};
		onUpdate.add(compileNext);
	}

	/**
	 * The shaders that are not in the cache yet, ready for `compile()`. Call it from the main thread.
	 * @param filter Picks the shaders to include by name, as `initLuaShader` takes it. The engine's own shaders are always included.
	 */
	public static function getJobs(?filter:String->Bool):Array<ShaderCompileJob>
	{
		if (!ShaderCache.enabled || Lib.current.stage.context3D == null)
			return [];

		final bgfx:BGFXRenderContext = Lib.current.stage.context3D.bgfx;
		final sources:Map<String, ShaderSources> = [];
		final errors:Map<String, String> = [];

		for (path => entry in listShaderFiles())
		{
			if (filter != null && !filter(entry.name))
				continue;

			try
			{
				final files:ShaderFiles = ShaderSourceFiles.read(entry.basePath, entry.name);
				final shader:FlxRuntimeShader = isPostEffect(files.fragment) ? new RuntimePostEffectShader(files.fragment) : new FlxRuntimeShader(files.fragment,
					files.vertex);
				sources.set(path, process(shader));
			}
			catch (e:haxe.Exception)
			{
				errors.set(path, e.details());
			}
		}

		for (shaderClass in getShaderClasses())
		{
			final name:String = Type.getClassName(shaderClass);

			try
			{
				final source:ShaderSources = process(Type.createInstance(shaderClass, []));

				if (source.vertex != null && source.fragment != null)
					sources.set(name, source);
			}
			catch (e:haxe.Exception)
			{
				errors.set(name, e.details());
			}
		}

		showErrors(errors);

		final jobs:Array<ShaderCompileJob> = [];
		final queued:Map<String, Bool> = [];
		for (name => source in sources)
		{
			final vertexKey:String = ShaderCache.getKey(bgfx, source.vertex, source.fragment, true);
			final fragmentKey:String = ShaderCache.getKey(bgfx, source.vertex, source.fragment, false);
			if (!queued.exists(vertexKey) && (!ShaderCache.exists(vertexKey) || !ShaderCache.exists(fragmentKey)))
			{
				queued.set(vertexKey, true);
				jobs.push({name: name, vertex: source.vertex, fragment: source.fragment, bgfx: bgfx});
			}
		}
		return jobs;
	}

	/**
	 * Compiles a shader from `getJobs()` into the cache. Safe to call from any thread.
	 * @return The error, if it could not be compiled.
	 */
	public static function compile(job:ShaderCompileJob):Null<String>
	{
		try
		{
			return ShaderCache.precompile(job.bgfx, job.vertex, job.fragment);
		}
		catch (e:haxe.Exception)
		{
			return e.details();
		}
	}

	/**
	 * A filter for `getJobs()` that picks the shaders the given scripts name.
	 */
	public static function usedByScripts(scripts:Array<String>):String->Bool
	{
		final names:Map<String, Bool> = [];
		final quoted:EReg = ~/"([^"\r\n]+)"|'([^'\r\n]+)'/g;
		for (script in scripts)
		{
			try
			{
				quoted.map(File.getContent(script), match ->
				{
					names.set(ShaderSourceFiles.normalizePath(match.matched(1) ?? match.matched(2)), true);
					return match.matched(0);
				});
			}
			catch (e:haxe.Exception) {}
		}

		return name -> names.exists(name);
	}

	/**
	 * Whether a fragment shader is made for `RuntimePostEffectShader`: it uses what that class declares without declaring it itself
	 */
	static function isPostEffect(fragment:Null<String>):Bool
	{
		if (fragment == null)
			return false;

		final uses:EReg = ~/\b(screenCoord|uScreenResolution|uCameraBounds|uFrameBounds|screenToWorld|worldToScreen|screenToFrame|sampleBitmapScreen|sampleBitmapWorld)\b/;
		final declares:EReg = ~/\b(varying|in)\s+vec2\s+screenCoord\b|\buniform\s+vec[24]\s+(uScreenResolution|uCameraBounds|uFrameBounds)\b/;

		return uses.match(fragment) && !declares.match(fragment);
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

	/**
	 * Every shader class in the build, openfl's own included
	 */
	static function getShaderClasses():Array<Class<Shader>>
	{
		final classes:Array<Class<Shader>> = [];

		for (name in macros.ShaderClassMacro.list())
		{
			final shaderClass:Null<Class<Dynamic>> = Type.resolveClass(name);

			if (shaderClass != null)
				classes.push(cast shaderClass);
		}

		return classes;
	}

	/**
	 * The shaders in `shaders/` folders, by name, as FunkinLua's `initLuaShader` finds them
	 */
	static function listShaderFiles():Map<String, ShaderFileEntry>
	{
		final folders:Array<String> = [for (base in Paths.getBaseFolders()) base + 'shaders/'];

		#if FEATURE_MODS
		folders.push(Paths.mods('shaders/'));
		for (mod in Mods.getModDirectories())
			folders.push(Paths.mods(mod + '/shaders/'));
		#end

		final files:Map<String, ShaderFileEntry> = [];
		for (folder in folders)
			collectShaderFiles(folder, '', files, []);
		return files;
	}

	static function collectShaderFiles(root:String, relative:String, files:Map<String, ShaderFileEntry>, ancestors:Map<String, Bool>):Void
	{
		final folder:String = root + relative;
		if (!FileSystem.exists(folder) || !FileSystem.isDirectory(folder))
			return;

		final absolute:String = try FileSystem.fullPath(folder) catch (e:haxe.Exception) folder;
		if (ancestors.exists(absolute))
			return;
		ancestors.set(absolute, true);

		for (file in FileSystem.readDirectory(folder))
		{
			if (FileSystem.isDirectory(folder + file))
			{
				collectShaderFiles(root, relative + file + '/', files, ancestors);
				continue;
			}

			final shaderName:Null<String> = ShaderSourceFiles.getName(file);
			if (shaderName == null)
				continue;

			final name:String = folder + shaderName;
			files.set(name, {name: relative + shaderName, basePath: name});
			files.set(folder + file, {name: relative + file, basePath: name});
		}
		ancestors.remove(absolute);
	}

	/**
	 * Shows the shaders that could not be pre-compiled in one pop-up, with why.
	 */
	public static function showErrors(errors:Map<String, String>):Void
	{
		final messages:Array<String> = [];

		for (shader => error in errors)
		{
			trace('Could not pre-compile shader $shader:\n$error');
			messages.push('$shader:\n$error');
		}

		if (messages.length == 0)
			return;

		var message:String = messages.join('\n\n');
		if (message.length > MAX_ERROR_LENGTH)
			message = message.substr(0, MAX_ERROR_LENGTH) + '\n...';

		final window:Null<lime.ui.Window> = lime.app.Application.current?.window;
		if (window != null)
			window.alert(message, messages.length == 1 ? 'Could not pre-compile a shader' : 'Could not pre-compile ${messages.length} shaders');
	}

	static inline final MAX_ERROR_LENGTH:Int = 4000;

	#if target.threaded
	static function poolJob(queue:sys.thread.Deque<ShaderCompileJob>, output:WorkOutput):Void
	{
		final job:Null<ShaderCompileJob> = queue.pop(false);

		if (job == null)
		{
			output.sendComplete();
			return;
		}

		output.sendProgress(({name: job.name, error: compile(job)} : ShaderCompileResult));
	}
	#end
}

private typedef ShaderFileEntry =
{
	var name:String;
	var basePath:String;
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
	var bgfx:BGFXRenderContext;
}

typedef ShaderCompileResult =
{
	var name:String;
	var error:Null<String>;
}
