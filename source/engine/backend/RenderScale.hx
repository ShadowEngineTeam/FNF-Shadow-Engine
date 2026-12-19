package backend;

/**
 * Applies the Render Scale option. Each level renders at 1 / 1.2 of the resolution of the one before it.
 *
 * On mobile the scale is kept in `scaleSize.txt` too, which the Lime bootstrap reads before the
 * window is made, so the game starts at the right size. SDL applies a change right away.
 * Elsewhere OpenFL renders the stage at the scale and stretches it to the window.
 */
class RenderScale
{
	public static final LEVELS:Array<String> = ['Native', 'Quality', 'Balanced', 'Performance'];

	public static inline final STEP:Float = 1.2;

	#if mobile
	public static inline final HINT:String = #if android 'ANDROID_RENDER_SCALE' #else 'IOS_RENDER_SCALE' #end;
	#end

	public static function getScale(level:String):Float
		return 1 / Math.pow(STEP, Math.max(0, LEVELS.indexOf(level)));

	public static function init():Void
	{
		#if mobile
		// Downscale Game was a checkbox before, near Balanced's scale
		if (FlxG.save.data.renderScale == null && FlxG.save.data.downscaleGame == true)
		{
			ClientPrefs.data.renderScale = 'Balanced';
			ClientPrefs.saveSettings();
			save();
		}
		#else
		save();
		#end
	}

	public static function save():Void
	{
		final scale:Float = getScale(ClientPrefs.data.renderScale);

		#if mobile
		try
		{
			sys.io.File.saveContent(lime.system.System.applicationStorageDirectory + 'scaleSize.txt', Std.string(scale));
		}
		catch (e:haxe.Exception)
		{
			trace('Could not save the render scale: ${e.message}');
		}

		lime.system.System.setHint(HINT, Std.string(scale));
		#else
		FlxG.stage.renderScale = scale;
		#end
	}
}
