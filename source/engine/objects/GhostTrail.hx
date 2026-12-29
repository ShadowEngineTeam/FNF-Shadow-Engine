package objects;

import flixel.graphics.frames.FlxFrame;

private typedef Ghost =
{
	x:Float,
	y:Float,
	offsetX:Float,
	offsetY:Float,
	scaleX:Float,
	scaleY:Float,
	angle:Float,
	flipX:Bool,
	flipY:Bool,
	frame:FlxFrame,
	frameIndex:Int,
	timeline:animate.internal.Timeline
}

/** Draws a sprite again where it was before. Unlike `FlxTrail` this works with texture atlases, as it is the sprite itself that draws. */
class GhostTrail extends FlxSprite
{
	public var target:FlxSprite;

	/** How many ghosts there are. */
	public var length:Int;

	/** Seconds between two ghosts. */
	public var delay:Float;

	/** Opacity of the first ghost, times the one of the target. */
	public var startAlpha:Float;

	/** How much less every ghost has than the one before. */
	public var difference:Float;

	var ghosts:Array<Ghost> = [];
	var timer:Float = 0;

	public function new(target:FlxSprite, length:Int = 4, delay:Float = 0.1, startAlpha:Float = 0.4, difference:Float = 0.05)
	{
		super();
		this.target = target;
		this.length = length;
		this.delay = delay;
		this.startAlpha = startAlpha;
		this.difference = difference;
	}

	override function update(elapsed:Float):Void
	{
		timer += elapsed;
		if (timer < delay || target?.animation == null)
			return;
		timer = 0;

		ghosts.unshift(capture());
		if (ghosts.length > length)
			ghosts.resize(length);
	}

	override function draw():Void
	{
		if (ghosts.length == 0 || target?.animation == null || !target.exists || !target.visible)
			return;

		final now:Ghost = capture();
		final targetAlpha:Float = target.alpha;
		final animate:FlxAnimate = target is FlxAnimate ? cast target : null;
		// The ghosts would all share the one texture
		final useRenderTexture:Bool = animate?.useRenderTexture == true;
		if (useRenderTexture)
			animate.useRenderTexture = false;

		for (i in 0...ghosts.length)
		{
			final index:Int = ghosts.length - 1 - i;
			final opacity:Float = targetAlpha * alpha * (startAlpha - difference * index);
			if (opacity <= 0)
				continue;
			apply(ghosts[index]);
			target.alpha = opacity;
			target.draw();
		}

		apply(now);
		target.alpha = targetAlpha;
		if (useRenderTexture)
			animate.useRenderTexture = true;
	}

	function capture():Ghost
	{
		return {
			x: target.x,
			y: target.y,
			offsetX: target.offset.x,
			offsetY: target.offset.y,
			scaleX: target.scale.x,
			scaleY: target.scale.y,
			angle: target.angle,
			flipX: target.flipX,
			flipY: target.flipY,
			frame: target.frame,
			frameIndex: target.animation.frameIndex,
			timeline: target is FlxAnimate ? (cast target : FlxAnimate).timeline : null
		};
	}

	@:access(animate.FlxAnimate)
	@:access(animate.FlxAnimateController)
	function apply(ghost:Ghost):Void
	{
		target.x = ghost.x;
		target.y = ghost.y;
		target.offset.set(ghost.offsetX, ghost.offsetY);
		target.scale.set(ghost.scaleX, ghost.scaleY);
		target.angle = ghost.angle;
		target.flipX = ghost.flipX;
		target.flipY = ghost.flipY;

		final animate:FlxAnimate = target is FlxAnimate ? cast target : null;
		if (animate != null && animate.isAnimate)
		{
			if (ghost.timeline == null)
				return;
			animate.timeline = ghost.timeline;
			// Without the setter, which would also call what waits for the frame
			@:bypassAccessor animate.animation.frameIndex = ghost.frameIndex;
			animate.anim.updateTimelineBounds();
		}
		else if (ghost.frame != null && ghost.frame != target.frame)
			target.frame = ghost.frame;
	}

	override function destroy():Void
	{
		target = null;
		ghosts = null;
		super.destroy();
	}
}
