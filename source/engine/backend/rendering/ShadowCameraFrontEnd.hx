package backend.rendering;

import flixel.FlxCamera;
import flixel.system.frontEnds.CameraFrontEnd;

/**
 * A `CameraFrontEnd` override that uses `ShadowCamera`!
 */
class ShadowCameraFrontEnd extends CameraFrontEnd
{
	public override function reset(?newCamera:FlxCamera):Void
	{
		super.reset(newCamera ?? new ShadowCamera());
	}

	// Filter caches retain the old viewport dimensions after a resize.
	public static function onGameResize(width:Int, height:Int):Void
	{
		if (FlxG.cameras != null)
			for (camera in FlxG.cameras.list)
				if (camera != null && camera.filters != null)
					resetSpriteCache(camera.flashSprite);

		if (FlxG.game != null)
			resetSpriteCache(FlxG.game);
	}

	static inline function resetSpriteCache(sprite:openfl.display.Sprite):Void
	{
		@:privateAccess
		{
			sprite.__cacheBitmap = null;
			sprite.__cacheBitmapData = null;
		}
	}
}
