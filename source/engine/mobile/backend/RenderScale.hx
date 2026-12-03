package mobile.backend;

#if mobile
/**
 * Applies the Render Scale option. Each level renders at 1 / 1.2 of the resolution of the one before it.
 *
 * The scale is kept in `scaleSize.txt` too, which templates/haxe/ApplicationMain.hx reads before the
 * window is made, so the game starts at the right size. SDL applies a change right away.
 */
class RenderScale
{
	public static final LEVELS:Array<String> = ['Native', 'Quality', 'Balanced', 'Performance'];

	public static inline final STEP:Float = 1.2;

	public static inline final HINT:String = #if android 'ANDROID_RENDER_SCALE' #else 'IOS_RENDER_SCALE' #end;

	public static function getScale(level:String):Float
		return 1 / Math.pow(STEP, Math.max(0, LEVELS.indexOf(level)));

	public static function init():Void
	{
		// Downscale Game was a checkbox before, near Balanced's scale
		if (FlxG.save.data.renderScale == null && FlxG.save.data.downscaleGame == true)
		{
			ClientPrefs.data.renderScale = 'Balanced';
			ClientPrefs.saveSettings();
			save();
		}
	}

	public static function save():Void
	{
		final scale:String = Std.string(getScale(ClientPrefs.data.renderScale));

		try
		{
			sys.io.File.saveContent(lime.system.System.applicationStorageDirectory + 'scaleSize.txt', scale);
		}
		catch (e:haxe.Exception)
		{
			trace('Could not save the render scale: ${e.message}');
		}

		lime.system.System.setHint(HINT, scale);
	}
}
#end
