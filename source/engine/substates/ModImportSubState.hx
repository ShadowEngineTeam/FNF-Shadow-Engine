package substates;

import backend.TaskHandler;

/**
 * Installs a mod archive on the thread pool, so the game keeps running while it is unpacked,
 * then closes and calls `onComplete` with the mod's folder, or the error.
 */
class ModImportSubState extends MusicBeatSubstate
{
	var path:String;
	var onComplete:(folder:Null<String>, error:Null<String>) -> Void;

	var text:FlxText;
	var elapsedTime:Float = 0;
	var directory:Bool;

	public function new(path:String, onComplete:(folder:Null<String>, error:Null<String>) -> Void, directory:Bool = false)
	{
		this.path = path;
		this.onComplete = onComplete;
		this.directory = directory;
		super();
	}

	override function create():Void
	{
		super.create();

		final overlay:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xAA000000);
		overlay.scrollFactor.set();
		add(overlay);

		text = new FlxText(0, 0, FlxG.width, 'Importing mod...');
		text.setFormat(Paths.font(ShadowStyle.FONT_DEFAULT), ShadowStyle.FONT_SIZE_LG + 8, ShadowStyle.TEXT_PRIMARY, CENTER);
		text.scrollFactor.set();
		text.screenCenter(Y);
		add(text);

		TaskHandler.run(() ->
		{
			var folder:Null<String> = null;
			var error:Null<String> = null;

			try
			{
				folder = #if webassembly directory ? Mods.installPickedFolder(path) : #end Mods.installArchive(path);
			}
			catch (e:Dynamic)
			{
				error = Std.string(e);
			}

			#if webassembly
			Mods.releasePickedMod(path);
			#end
			TaskHandler.toMainThread(() -> finish(folder, error));
		});
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);

		elapsedTime += elapsed;
		text.text = 'Importing mod' + [for (_ in 0...(Std.int(elapsedTime * 2) % 4)) '.'].join('');
	}

	function finish(folder:Null<String>, error:Null<String>):Void
	{
		close();
		onComplete(folder, error);
	}
}
