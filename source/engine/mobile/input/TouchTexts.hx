package mobile.input;

/**
 * For texts that name a key or a touch button. They change with what was used last, like the touch pad itself.
 */
class TouchTexts
{
	final setters:Array<Bool->Void> = [];
	var touch:Bool = false;
	var controller:Bool = false;

	public function new()
	{
	}

	/**
	 * @param setter Sets the text, now and whenever the touch pad appears or disappears, or a controller is used.
	 * It gets whether the touch pad is on the screen.
	 */
	public function add(setter:Bool->Void):Void
	{
		update();
		setters.push(setter);
		setter(touch);
	}

	public function update():Void
	{
		final touch:Bool = Funkin.controls.touchShown;
		final controller:Bool = Funkin.controls.controllerMode;
		if (touch == this.touch && controller == this.controller)
			return;

		this.touch = touch;
		this.controller = controller;
		for (setter in setters)
			setter(touch);
	}
}
