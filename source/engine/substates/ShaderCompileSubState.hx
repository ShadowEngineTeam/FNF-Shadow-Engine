package substates;

#if sys
import backend.TaskHandler;
import shaders.ShaderPrecompiler;

/**
 * Compiles the shaders that are not in the cache yet, showing how far along it is, then closes and calls `onComplete`.
 * Closes right away when there is nothing to compile.
 */
class ShaderCompileSubState extends MusicBeatSubstate
{
	var onComplete:Null<Void->Void>;

	var jobs:Array<ShaderCompileJob> = [];
	var done:Int = 0;

	var text:FlxText;

	public function new(?onComplete:Void->Void)
	{
		this.onComplete = onComplete;
		super();
	}

	override function create():Void
	{
		super.create();

		jobs = ShaderPrecompiler.busy ? [] : ShaderPrecompiler.getJobs();

		if (jobs.length == 0)
		{
			finish();
			return;
		}

		final overlay:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xAA000000);
		overlay.scrollFactor.set();
		add(overlay);

		text = new FlxText(0, 0, FlxG.width, '');
		text.setFormat(Paths.font(ShadowStyle.FONT_DEFAULT), ShadowStyle.FONT_SIZE_LG + 8, ShadowStyle.TEXT_PRIMARY, CENTER);
		text.scrollFactor.set();
		add(text);
		updateText();

		for (job in jobs)
		{
			TaskHandler.run(() ->
			{
				final error:Null<String> = ShaderPrecompiler.compile(job);

				TaskHandler.toMainThread(() ->
				{
					if (error != null)
						trace('Could not pre-compile shader ${job.name}:\n$error');

					done++;
					updateText();

					if (done == jobs.length)
						finish();
				});
			});
		}
	}

	function updateText():Void
	{
		text.text = 'Compiling shaders...\n$done/${jobs.length}';
		text.screenCenter(Y);
	}

	function finish():Void
	{
		close();

		if (onComplete != null)
			onComplete();
	}
}
#end
