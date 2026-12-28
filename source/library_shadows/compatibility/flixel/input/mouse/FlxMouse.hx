package flixel.input.mouse;

#if FLX_MOUSE
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.Sprite;
import openfl.display.Stage;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.Lib;
import openfl.ui.Mouse;
import flixel.FlxG;
import flixel.graphics.FlxGraphic;
import flixel.input.IFlxInputManager;
import flixel.input.FlxInput.FlxInputState;
import flixel.input.mouse.FlxMouseButton.FlxMouseButtonID;
import flixel.math.FlxMath;
import flixel.math.FlxPoint;
import flixel.system.FlxAssets;
import flixel.system.replay.MouseRecord;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxSignal;
#if FLX_NATIVE_CURSOR
import openfl.Vector;
import openfl.geom.Matrix;
import openfl.geom.Point;
import openfl.ui.MouseCursor;
import flash.ui.MouseCursorData;
#end

/**
 * This class helps contain and track the mouse pointer in your game.
 * Automatically accounts for parallax scrolling, etc.
 * Normally accessed via `FlxG.mouse`.
 */
class FlxMouse extends FlxPointer implements IFlxInputManager
{
	/**
	 * Whether or not mouse input is currently enabled.
	 * @since 4.1.0
	 */
	public var enabled:Bool = true;

	/**
	 * Current "delta" value of mouse wheel. If the wheel was just scrolled up,
	 * it will have a positive value and vice versa. Otherwise the value will be 0.
	 *
	 * **You should use `deltaWheel` instead as it exposes the x-axis scrolling direction**
	 * **To keep compatability `wheel` returns to the old behavior of OpenFL which is the rounded wheel delta, for decimal wheel use `deltaWheel.y`**
	 */
	public var wheel(default, null):Int = 0;

	/**
	 * Accurate current "delta" value of mouse wheel. If the wheel was scrolled in any direction,
	 * it will have a value on the the respective axis (can be both x and y on some hardware like trackpacds and such).
	 * Otherwise it is assigned to 0 on the X and Y axis.
	 */
	public var deltaWheel(default, null):FlxPoint = FlxPoint.get();

	/**
	 * A display container for the mouse cursor. It is a child of FlxGame and
	 * sits at the right "height". Not used on flash with the native cursor API.
	 */
	public var cursorContainer(default, null):Sprite;

	/**
	 * The current cursor bitmap, if there is one. To set, use the `load` function.
	 */
	public var cursor(default, null):Null<Bitmap>;

	/**
	 * Used to toggle the visiblity of the mouse cursor - works on both
	 * the flixel and the system cursor, depending on which one is active.
	 */
	public var visible(default, set):Bool = #if (mobile || switch) false #else true #end;

	/**
	 * Tells flixel to use the default system mouse cursor instead of custom Flixel mouse cursors.
	 */
	public var useSystemCursor(default, set):Bool = false;

	/**
	 * Whether the game holds the mouse: the cursor is hidden and stays in place, and only
	 * `movementX` and `movementY` tell how the mouse moves. For cameras that look around.
	 *
	 * After setting it to `true` it is `true` once the mouse is really held. A browser only gives
	 * it after a click or a key press; set it to `true` again to ask again.
	 */
	public var locked(get, set):Bool;

	/**
	 * Dispatched when the mouse gets away from the game while `locked`: the window lost its focus,
	 * or on the web Escape was pressed, a key the game does not get then. A good time to pause.
	 */
	public var onLockLost(default, null):FlxSignal = new FlxSignal();

	/**
	 * How far the mouse moved since the last frame in the X direction, in pixels of the window.
	 * Unlike `deltaX`, it goes on past the edges of the window while `locked`.
	 */
	public var movementX(default, null):Float = 0;

	/**
	 * How far the mouse moved since the last frame in the Y direction, in pixels of the window.
	 * Unlike `deltaY`, it goes on past the edges of the window while `locked`.
	 */
	public var movementY(default, null):Float = 0;

	/**
	 * Check to see if mouse has just been moved upwards.
	 */
	public var justMovedUp(get, never):Bool;

	/**
	 * Check to see if mouse has just been moved downwards.
	 */
	public var justMovedDown(get, never):Bool;

	/**
	 * Check to see if mouse has just been moved leftwards.
	 */
	public var justMovedLeft(get, never):Bool;

	/**
	 * Check to see if mouse has just been moved rightwards.
	 */
	public var justMovedRight(get, never):Bool;


	/**
	 * Check to see if the mouse has just been moved.
	 * @since 4.4.0
	 */
	public var justMoved(get, never):Bool;

	/**
	 * Distance in pixels the mouse has moved since the last frame in the X direction.
	 */
	public var deltaX(get, never):Int;

	/**
	 * Distance in pixels the mouse has moved since the last frame in the Y direction.
	 */
	public var deltaY(get, never):Int;

	/**
	 * Distance in pixels the mouse has moved in screen space since the last frame in the X direction.
	 */
	@:deprecated("deltaScreenX is deprecated, use deltaViewX, instead") // 5.9.0
	public var deltaScreenX(get, never):Int;

	/**
	 * Distance in pixels the mouse has moved in screen space since the last frame in the Y direction.
	 */
	@:deprecated("deltaScreenY is deprecated, use deltaViewY, instead") // 5.9.0
	public var deltaScreenY(get, never):Int;

	/**
	 * Distance in pixels the mouse has moved in view space since the last frame in the X direction.
	 * @since 5.9.0
	 */
	public var deltaViewX(get, never):Int;

	/**
	 * Distance in pixels the mouse has moved in view space since the last frame in the Y direction.
	 * @since 5.9.0
	 */
	public var deltaViewY(get, never):Int;

	/**
	 * Check to see if the left mouse button is currently pressed.
	 */
	public var pressed(get, never):Bool;

	/**
	 * Check to see if the left mouse button has just been pressed.
	 */
	public var justPressed(get, never):Bool;

	/**
	 * Check to see if the left mouse button is currently not pressed.
	 * @since 5.0.0
	 */
	public var released(get, never):Bool;

	/**
	 * Check to see if the left mouse button has just been released.
	 */
	public var justReleased(get, never):Bool;

	/**
	 * Time in ticks of last left mouse button press.
	 * @since 4.3.0
	 */
	public var justPressedTimeInTicks(get, never):Float;

	/**
	 * Time in ticks that had passed since of last press
	 */
	public var ticksDeltaSincePress(get, never):Float;

	/**
	 * The speed of this mouse, always updates.
	 */
	public var velocity(default, null):FlxPoint = FlxPoint.get();

	/**
	 * The threshold to surpass for a movement check to be returned as true.
	 */
	public var swipeThreshold(default, null):FlxPoint = FlxPoint.get(100, 100);

	/**
	 * The FlxFlick class responsible for managing flicks.
	 */
	#if FLX_POINTER_INPUT
	public var flickManager(default, null):FlxFlick = new FlxFlick();
	public var wheelFlickManager(default, null):FlxFlick = new FlxFlick();
	#end

	#if FLX_MOUSE_ADVANCED
	/**
	 * Check to see if the right mouse button is currently pressed.
	 */
	public var pressedRight(get, never):Bool;

	/**
	 * Check to see if the right mouse button has just been pressed.
	 */
	public var justPressedRight(get, never):Bool;

	/**
	 * Check to see if the right mouse button is currently not pressed.
	 * @since 5.0.0
	 */
	public var releasedRight(get, never):Bool;

	/**
	 * Check to see if the right mouse button has just been released.
	 */
	public var justReleasedRight(get, never):Bool;

	/**
	 * Time in ticks of last right mouse button press.
	 * @since 4.3.0
	 */
	public var justPressedTimeInTicksRight(get, never):Float;

	/**
	 * Check to see if the middle mouse button is currently pressed.
	 */
	public var pressedMiddle(get, never):Bool;

	/**
	 * Check to see if the middle mouse button has just been pressed.
	 */
	public var justPressedMiddle(get, never):Bool;

	/**
	 * Check to see if the middle mouse button is currently not pressed.
	 * @since 5.0.0
	 */
	public var releasedMiddle(get, never):Bool;

	/**
	 * Check to see if the middle mouse button has just been released.
	 */
	public var justReleasedMiddle(get, never):Bool;

	/**
	 * Time in ticks of last middle mouse button press.
	 * @since 4.3.0
	 */
	public var justPressedTimeInTicksMiddle(get, never):Float;
	#end

	/**
	 * The left mouse button.
	 */
	@:allow(flixel.input.mouse.FlxMouseButton)
	var _leftButton:FlxMouseButton;

	#if FLX_MOUSE_ADVANCED
	/**
	 * The middle mouse button.
	 */
	@:allow(flixel.input.mouse.FlxMouseButton)
	var _middleButton:FlxMouseButton;

	/**
	 * The right mouse button.
	 */
	@:allow(flixel.input.mouse.FlxMouseButton)
	var _rightButton:FlxMouseButton;
	#end

	@:deprecated("_cursor is deprecated, use the new, public cursor, instead")
	var _cursor(get, set):Bitmap;
	var _cursorBitmapData:BitmapData;
	var _wheelUsed:Bool = false;
	var _movedX:Float = 0;
	var _movedY:Float = 0;
	var _visibleWhenFocusLost:Null<Bool> = null;

	/**
	 * Helper variables for recording purposes.
	 */
	var _lastX:Int = 0;
	var _lastY:Int = 0;
	var _lastWheel:Float = 0;
	var _lastLeftButtonState:FlxInputState;

	/**
	 * Helper variables to see if the mouse has moved since the last update, and by how much.
	 */
	var _prevX:Int = 0;
	var _prevY:Int = 0;
	var _prevViewX:Int = 0;
	var _prevViewY:Int = 0;
	@:deprecated("_prevScreenX is deprecated, use _prevViewX, instead")
	var _prevScreenX(get, never):Int;
	@:deprecated("_prevScreenY is deprecated, use _prevViewY, instead")
	var _prevScreenY(get, never):Int;

	/**
	 * Helper variables for movement checks
	 */
	var _startX:Float = 0;

	var _startY:Float = 0;

	var _swipeDeltaX(get, never):Float;
	var _swipeDeltaY(get, never):Float;

	// Helper variable for cleaning up memory
	var _stage:Stage;

	/**
	 * Helper variables for flash native cursors
	 */
	#if FLX_NATIVE_CURSOR
	var _cursorDefaultName:String = "defaultCursor";
	var _currentNativeCursor:String;
	var _matrix = new Matrix();
	#end

	/**
	 * Load a new mouse cursor graphic - if you're using native cursors on flash,
	 * check registerNativeCursor() for more control.
	 *
	 * @param   Graphic   The image you want to use for the cursor.
	 * @param   Scale     Change the size of the cursor.
	 * @param   XOffset   The number of pixels between the mouse's screen position and the graphic's top left corner.
	 *                    Has to be positive when using native cursors.
	 * @param   YOffset   The number of pixels between the mouse's screen position and the graphic's top left corner.
	 *                    Has to be positive when using native cursors.
	 */
	public function load(?Graphic:Dynamic, Scale:Float = 1, XOffset:Int = 0, YOffset:Int = 0):Void
	{
		#if !FLX_NATIVE_CURSOR
		if (cursor != null)
		{
			FlxDestroyUtil.removeChild(cursorContainer, cursor);
		}
		#end

		if (Graphic == null)
		{
			Graphic = backend.Paths.image('ui/cursor');
		}

		if ((Graphic is Class))
		{
			cursor = Type.createInstance(Graphic, []);
		}
		else if ((Graphic is BitmapData))
		{
			cursor = new Bitmap(cast Graphic);
		}
		else if ((Graphic is String))
		{
			cursor = new Bitmap(FlxG.assets.getBitmapData(Graphic, false));
		}
		else if (Graphic is FlxGraphic)
		{
			var graph:FlxGraphic = cast Graphic;
			backend.Paths.excludeAsset(graph.key);
			cursor = new Bitmap(graph.bitmap);
		}

		cursor.x = XOffset;
		cursor.y = YOffset;
		cursor.scaleX = Scale;
		cursor.scaleY = Scale;

		#if FLX_NATIVE_CURSOR
		if (XOffset < 0 || YOffset < 0)
		{
			throw "Negative offsets aren't supported for native cursors.";
		}

		if (Scale < 0)
		{
			throw "Negative scale isn't supported for native cursors.";
		}

		var scaledWidth:Int = Std.int(Scale * cursor.bitmapData.width);
		var scaledHeight:Int = Std.int(Scale * cursor.bitmapData.height);

		var bitmapWidth:Int = scaledWidth + XOffset;
		var bitmapHeight:Int = scaledHeight + YOffset;

		var cursorBitmap:BitmapData = new BitmapData(bitmapWidth, bitmapHeight, true, 0x0);
		if (_matrix != null)
		{
			_matrix.identity();
			_matrix.scale(Scale, Scale);
			_matrix.translate(XOffset, YOffset);
		}
		cursorBitmap.draw(cursor.bitmapData, _matrix);
		setSimpleNativeCursorData(_cursorDefaultName, cursorBitmap);
		#else
		cursorContainer.addChild(cursor);
		#end
	}

	/**
	 * Unload the current cursor graphic. If the current cursor is visible,
	 * then the default system cursor is loaded up to replace the old one.
	 */
	public function unload():Void
	{
		if (cursor != null)
		{
			if (cursorContainer.visible)
			{
				load();
			}
			else
			{
				cursor = FlxDestroyUtil.removeChild(cursorContainer, cursor);
			}
		}
	}

	#if FLX_NATIVE_CURSOR
	/**
	 * Set a Native cursor that has been registered by name
	 * Warning, you need to use registerNativeCursor() before you use it here
	 *
	 * @param   name   The name ID used when registered
	 */
	public function setNativeCursor(name:String):Void
	{
		_currentNativeCursor = name;

		Mouse.show();

		// Flash requires the use of AUTO before a custom cursor to work
		Mouse.cursor = MouseCursor.AUTO;
		Mouse.cursor = _currentNativeCursor;
	}

	/**
	 * Shortcut to register a native cursor in flash
	 *
	 * @param   name         The ID name used for the cursor
	 * @param   cursorData   MouseCursorData contains the bitmap, hotspot etc
	 */
	public inline function registerNativeCursor(name:String, cursorData:MouseCursorData):Void
	{
		untyped Mouse.registerCursor(name, cursorData);
	}

	/**
	 * Shortcut to register a simple MouseCursorData
	 *
	 * @param   name         The ID name used for the cursor
	 * @param   cursorData   MouseCursorData contains the bitmap, hotspot etc
	 * @since   4.2.0
	 */
	public function registerSimpleNativeCursorData(name:String, cursorBitmap:BitmapData, ?hotSpot:Point):MouseCursorData
	{
		var cursorVector = new Vector<BitmapData>();
		cursorVector[0] = cursorBitmap;

		if (cursorBitmap.width > 32 || cursorBitmap.height > 32)
			throw "BitmapData files used for native cursors cannot exceed 32x32 pixels due to an OS limitation.";
		
		if(hotSpot == null)
			hotSpot = new Point();
		else if (hotSpot.x < 0 || hotSpot.y < 0 || hotSpot.x > cursorBitmap.width || hotSpot.y > cursorBitmap.height)
			throw 'Invalid hotSpot: $hotSpot';
		
		var cursorData = new MouseCursorData();
		cursorData.hotSpot = hotSpot;
		cursorData.data = cursorVector;

		registerNativeCursor(name, cursorData);

		return cursorData;
	}

	/**
	 * Shortcut to create and set a simple MouseCursorData
	 *
	 * @param   name         The ID name used for the cursor
	 * @param   cursorData   MouseCursorData contains the bitmap, hotspot etc
	 */
	public function setSimpleNativeCursorData(name:String, cursorBitmap:BitmapData):MouseCursorData
	{
		var data = registerSimpleNativeCursorData(name, cursorBitmap);
		setNativeCursor(name);
		Mouse.show();
		return data;
	}
	#end

	/**
	 * Clean up memory. Internal use only.
	 */
	@:noCompletion
	public function destroy():Void
	{
		if (_stage != null)
		{
			_stage.removeEventListener(MouseEvent.MOUSE_DOWN, _leftButton.onDown);
			_stage.removeEventListener(MouseEvent.MOUSE_UP, _leftButton.onUp);

			#if FLX_MOUSE_ADVANCED
			_stage.removeEventListener(untyped MouseEvent.MIDDLE_MOUSE_DOWN, _middleButton.onDown);
			_stage.removeEventListener(untyped MouseEvent.MIDDLE_MOUSE_UP, _middleButton.onUp);
			_stage.removeEventListener(untyped MouseEvent.RIGHT_MOUSE_DOWN, _rightButton.onDown);
			_stage.removeEventListener(untyped MouseEvent.RIGHT_MOUSE_UP, _rightButton.onUp);

			_stage.removeEventListener(Event.MOUSE_LEAVE, onMouseLeave);
			#end

			_stage.removeEventListener(MouseEvent.MOUSE_WHEEL, onMouseWheel);
			_stage.window?.onMouseMoveRelative.remove(onMouseMoveRelative);
			_stage.window?.onMouseLockLost.remove(onLockLost.dispatch);
		}

		cursorContainer = null;
		cursor = null;

		#if FLX_NATIVE_CURSOR
		_matrix = null;
		#end

		_leftButton = FlxDestroyUtil.destroy(_leftButton);
		#if FLX_MOUSE_ADVANCED
		_middleButton = FlxDestroyUtil.destroy(_middleButton);
		_rightButton = FlxDestroyUtil.destroy(_rightButton);
		#end

		_cursorBitmapData = FlxDestroyUtil.dispose(_cursorBitmapData);
		FlxG.signals.postGameStart.remove(onGameStart);

		velocity = FlxDestroyUtil.put(velocity);
		swipeThreshold = FlxDestroyUtil.put(swipeThreshold);

		#if FLX_POINTER_INPUT
		flickManager.destroy();
		wheelFlickManager.destroy();
		#end
	}

	/**
	 * Resets the just pressed/just released flags and sets mouse to not pressed.
	 */
	public function reset():Void
	{
		_leftButton.reset();

		#if FLX_MOUSE_ADVANCED
		_middleButton.reset();
		_rightButton.reset();
		#end
	}

	/**
	 * @param   cursorContainer   The cursor container sprite passed by FlxGame
	 */
	@:allow(flixel.FlxG)
	function new(cursorContainer:Sprite)
	{
		super();
		this.cursorContainer = cursorContainer;
		this.cursorContainer.mouseChildren = false;
		this.cursorContainer.mouseEnabled = false;

		_leftButton = new FlxMouseButton(FlxMouseButtonID.LEFT);

		_stage = Lib.current.stage;
		_stage.addEventListener(MouseEvent.MOUSE_DOWN, _leftButton.onDown);
		_stage.addEventListener(MouseEvent.MOUSE_UP, _leftButton.onUp);

		#if FLX_MOUSE_ADVANCED
		_middleButton = new FlxMouseButton(FlxMouseButtonID.MIDDLE);
		_rightButton = new FlxMouseButton(FlxMouseButtonID.RIGHT);

		_stage.addEventListener(untyped MouseEvent.MIDDLE_MOUSE_DOWN, _middleButton.onDown);
		_stage.addEventListener(untyped MouseEvent.MIDDLE_MOUSE_UP, _middleButton.onUp);
		_stage.addEventListener(untyped MouseEvent.RIGHT_MOUSE_DOWN, _rightButton.onDown);
		_stage.addEventListener(untyped MouseEvent.RIGHT_MOUSE_UP, _rightButton.onUp);

		_stage.addEventListener(Event.MOUSE_LEAVE, onMouseLeave);
		#end

		_stage.addEventListener(MouseEvent.MOUSE_WHEEL, onMouseWheel);
		_stage.window.onMouseMoveRelative.add(onMouseMoveRelative);
		_stage.window.onMouseLockLost.add(onLockLost.dispatch);

		FlxG.signals.postGameStart.add(onGameStart);
		Mouse.hide();
	}


	/**
	 * Called by the internal game loop to update the mouse pointer's position in the game world.
	 * Also updates the just pressed/just released flags.
	 */
	function update():Void
	{
		calculateVelocity();
		_prevX = x;
		_prevY = y;
		_prevViewX = viewX;
		_prevViewY = viewY;

		movementX = _movedX;
		movementY = _movedY;
		_movedX = _movedY = 0;

		#if FLX_UNIT_TEST // Travis segfaults when game.mouseX / Y is accessed
		setRawPositionUnsafe(0, 0);
		#else
		setRawPositionUnsafe(FlxG.game.mouseX, FlxG.game.mouseY);

		// actually position the flixel mouse cursor graphic
		if (visible)
		{
			cursorContainer.x = FlxG.game.mouseX;
			cursorContainer.y = FlxG.game.mouseY;
			if (!useSystemCursor)
				cursorContainer.visible = !locked;
		}
		#end

		// Update the buttons
		_leftButton.update();
		#if FLX_MOUSE_ADVANCED
		_middleButton.update();
		_rightButton.update();
		#end

		#if FLX_POINTER_INPUT
		if (!_wheelUsed)
		{
			wheelFlickManager.initFlick(deltaWheel);
		}
		else
		{
			wheelFlickManager.destroy();
		}
		#end

		// Update the wheel
		if (!_wheelUsed)
		{
			deltaWheel.set(0, 0);
			wheel = 0;
		}
		_wheelUsed = false;
		if (justPressed)
		{
			_startX = viewX;
			_startY = viewY;
		}

		#if FLX_POINTER_INPUT
		if (justReleased)
		{
			flickManager.initFlick(velocity);
		}

		if (pressed)
		{
			flickManager.destroy();
		}

		flickManager.update(FlxG.elapsed);
		wheelFlickManager.update(FlxG.elapsed);
		#end
	}

	function calculateVelocity():Void
	{
		if (!pressed)
			return;

		velocity.x = deltaViewX;
		velocity.y = deltaViewY;
	}

	/**
	 * Called from the main Event.ACTIVATE that is dispatched in FlxGame
	 */
	function onFocus():Void
	{
		reset();

		#if !FLX_NATIVE_CURSOR
		set_useSystemCursor(useSystemCursor);

		if (_visibleWhenFocusLost != null)
			visible = _visibleWhenFocusLost;
		_visibleWhenFocusLost = null;
		#end
	}

	/**
	 * Called from the main Event.DEACTIVATE that is dispatched in FlxGame
	 */
	function onFocusLost():Void
	{
		#if !FLX_NATIVE_CURSOR
		if (_visibleWhenFocusLost == null)
			_visibleWhenFocusLost = visible;

		if (visible)
		{
			visible = false;
		}

		Mouse.show();
		#end
	}

	function onGameStart():Void
	{
		// Call set_visible with the value visible has been initialized with
		// (unless set in create() of the initial state)
		set_visible(visible);
	}

	/**
	 * Internal event handler for input and focus.
	 */
	function onMouseWheel(flashEvent:MouseEvent):Void
	{
		if (enabled)
		{
			_wheelUsed = true;
			deltaWheel.set(flashEvent.deltaX, flashEvent.deltaY);
			wheel = flashEvent.delta;
		}
	}

	function onMouseMoveRelative(x:Float, y:Float):Void
	{
		if (enabled)
		{
			_movedX += x;
			_movedY += y;
		}
	}

	#if FLX_MOUSE_ADVANCED
	/**
	 * We're detecting the mouse leave event to prevent a bug where `pressed` remains true
	 * for the middle and right mouse button when pressed and dragged outside the window.
	 */
	inline function onMouseLeave(_):Void
	{
		_rightButton.onUp();
		_middleButton.onUp();
	}
	#end

	@:noCompletion
	inline function get_locked():Bool
		return _stage.window.mouseLock;

	@:noCompletion
	inline function set_locked(value:Bool):Bool
		return _stage.window.mouseLock = value;

	@:noCompletion
	function get_justMoved():Bool
		return _prevX != x || _prevY != y;

	@:noCompletion
	function get_justMovedUp():Bool
	{
		var swiped:Bool = _swipeDeltaY < -swipeThreshold.y;
		if (swiped)
			_startY = viewY;
		return swiped;
	}

	@:noCompletion
	function get_justMovedDown():Bool
	{
		var swiped:Bool = _swipeDeltaY > swipeThreshold.y;
		if (swiped)
			_startY = viewY;
		return swiped;
	}

	@:noCompletion
	function get_justMovedLeft():Bool
	{
		var swiped:Bool = _swipeDeltaX < -swipeThreshold.x;
		if (swiped)
			_startX = viewX;
		return swiped;
	}

	@:noCompletion
	function get_justMovedRight():Bool
	{
		var swiped:Bool = _swipeDeltaX > swipeThreshold.x;
		if (swiped)
			_startX = viewX;
		return swiped;
	}

	@:noCompletion
	inline function get__swipeDeltaX():Float
		return viewX - _startX;

	@:noCompletion
	inline function get__swipeDeltaY():Float
		return viewY - _startY;

	@:noCompletion
	inline function get_deltaX():Int
		return x - _prevX;

	@:noCompletion
	inline function get_deltaY():Int
		return y - _prevY;

	@:noCompletion
	inline function get_deltaViewX():Int
		return viewX - _prevViewX;

	@:noCompletion
	inline function get_deltaViewY():Int
		return viewY - _prevViewY;

	@:noCompletion
	inline function get__prevScreenX():Int
		return _prevViewX;

	@:noCompletion
	inline function get__prevScreenY():Int
		return _prevViewY;

	@:noCompletion
	inline function get_deltaScreenX():Int
		return deltaViewX;

	@:noCompletion
	inline function get_deltaScreenY():Int
		return deltaViewY;

	@:noCompletion
	function get_pressed():Bool
		return _leftButton.pressed;

	@:noCompletion
	function get_justPressed():Bool
		return _leftButton.justPressed;

	@:noCompletion
	function get_released():Bool
		return _leftButton.released;

	@:noCompletion
	function get_justReleased():Bool
		return _leftButton.justReleased;

	@:noCompletion
	function get_justPressedTimeInTicks():Float
		return _leftButton.justPressedTimeInTicks;

	@:noCompletion
	function get_ticksDeltaSincePress():Float
		return FlxG.game.ticks - justPressedTimeInTicks;

	#if FLX_MOUSE_ADVANCED
	@:noCompletion
	inline function get_pressedRight():Bool
		return _rightButton.pressed;

	@:noCompletion
	inline function get_justPressedRight():Bool
		return _rightButton.justPressed;

	@:noCompletion
	inline function get_releasedRight():Bool
		return _rightButton.released;

	@:noCompletion
	inline function get_justReleasedRight():Bool
		return _rightButton.justReleased;

	@:noCompletion
	inline function get_justPressedTimeInTicksRight():Float
		return _rightButton.justPressedTimeInTicks;

	@:noCompletion
	inline function get_pressedMiddle():Bool
		return _middleButton.pressed;

	@:noCompletion
	inline function get_justPressedMiddle():Bool
		return _middleButton.justPressed;

	@:noCompletion
	inline function get_releasedMiddle():Bool
		return _middleButton.released;

	@:noCompletion
	inline function get_justReleasedMiddle():Bool
		return _middleButton.justReleased;

	@:noCompletion
	inline function get_justPressedTimeInTicksMiddle():Float
		return _middleButton.justPressedTimeInTicks;
	#end

	function showSystemCursor():Void
	{
		#if FLX_NATIVE_CURSOR
		Mouse.cursor = MouseCursor.AUTO;
		#else
		cursorContainer.visible = false;
		#end

		Mouse.show();
	}

	function hideSystemCursor():Void
	{
		#if FLX_NATIVE_CURSOR
		if (_currentNativeCursor != null)
		{
			setNativeCursor(_currentNativeCursor);
		}
		#else
		Mouse.hide();

		if (visible)
		{
			cursorContainer.visible = true;
		}
		#end
	}

	function set_useSystemCursor(value:Bool):Bool
	{
		if (value)
		{
			showSystemCursor();
		}
		else
		{
			hideSystemCursor();
		}
		return useSystemCursor = value;
	}

	function showCursor():Void
	{
		if (useSystemCursor)
		{
			Mouse.show();
		}
		else
		{
			if (cursor == null)
				load();

			#if FLX_NATIVE_CURSOR
			Mouse.show();
			#else
			cursorContainer.visible = true;
			Mouse.hide();
			#end
		}
	}

	function hideCursor():Void
	{
		cursorContainer.visible = false;
		Mouse.hide();
	}

	function set_visible(value:Bool):Bool
	{
		if (value)
			showCursor();
		else
			hideCursor();

		return visible = value;
	}

	@:allow(flixel.system.replay.FlxReplay)
	function record():MouseRecord
	{
		if ((_lastX == gameX)
			&& (_lastY == gameY)
			&& (_lastLeftButtonState == _leftButton.current)
			&& (_lastWheel == deltaWheel.y))
		{
			return null;
		}

		_lastX = gameX;
		_lastY = gameY;
		_lastLeftButtonState = _leftButton.current;
		_lastWheel = deltaWheel.y;
		return new MouseRecord(_lastX, _lastY, _leftButton.current, _lastWheel);
	}

	@:allow(flixel.system.replay.FlxReplay)
	function playback(record:MouseRecord):Void
	{
		// Manually dispatch a MOUSE_UP event so that, e.g., FlxButtons click correctly on playback.
		// Note: some clicks are fast enough to not pass through a frame where they are PRESSED
		// and JUST_RELEASED is swallowed by FlxButton and others, but not third-party code
		if ((_lastLeftButtonState == PRESSED || _lastLeftButtonState == JUST_PRESSED)
			&& (record.button == RELEASED || record.button == JUST_RELEASED))
		{
			_stage.dispatchEvent(new MouseEvent(MouseEvent.MOUSE_UP, true, false, record.x, record.y));
		}
		_lastLeftButtonState = _leftButton.current = record.button;
		deltaWheel.y = record.wheel;
		wheel = Std.int(record.wheel);
		_rawX = record.x;
		_rawY = record.y;
		updatePositions();
	}

	inline function get__cursor()
	{
		return cursor;
	}

	inline function set__cursor(value:Bitmap)
	{
		return cursor = value;
	}
}
#end