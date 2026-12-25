package mobile.objects;

#if FEATURE_MOBILE_CONTROLS
import mobile.backend.MobileData.ExtraActions;

/** Preview group and shared layout selection for gameplay and the controls editor. */
class MobileControls extends FlxTypedSpriteGroup<MobileInputManager>
{
	public var touchPad:TouchPad;
	public var hitbox:Hitbox;

	public static function createLayout(extra:Bool = true, needsExtra:Bool = false):IMobileControls
	{
		var actions:ExtraActions = extra ? (MobileData.extraActions.get(ClientPrefs.data.extraButtons) ?? NONE) : NONE;
		if (needsExtra && actions == NONE)
			actions = SINGLE;
		final layout:IMobileControls = switch (MobileData.mode)
		{
			case 0: new TouchPad('RIGHT_FULL', 'NONE', actions);
			case 1: new TouchPad('LEFT_FULL', 'NONE', actions);
			case 2: MobileData.getTouchPadCustom(new TouchPad('RIGHT_FULL', 'NONE', actions));
			default: new Hitbox(actions);
		};
		MobileData.setButtonsColors(layout.instance);
		return layout;
	}

	public function new(?forceType:Int, ?extra:Bool = true)
	{
		super();
		MobileData.forcedMode = forceType;
		final layout:IMobileControls = createLayout(extra);
		touchPad = Std.downcast(layout.instance, TouchPad);
		hitbox = Std.downcast(layout.instance, Hitbox);
		add(layout.instance);
		alpha = ClientPrefs.data.controlsAlpha;
	}

	override public function destroy():Void
	{
		super.destroy();
		touchPad = null;
		hitbox = null;
		MobileData.forcedMode = null;
	}
}
#end
