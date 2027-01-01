package backend;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.KeyboardEvent;
import debug.codename.Framerate;
import flixel.FlxGame;

#if (desktop || webassembly)
import flixel.addons.transition.FlxTransitionableState;
import flixel.input.keyboard.FlxKey;
#end

#if emscripten
@:cppFileCode('#include <emscripten.h>')
#end
class Main extends Sprite
{
	public static var fpsVar:Framerate;

	public static function main():Void
	{
		openfl.Lib.current.addChild(new Main());

		cpp.NativeGc.enable(true);
	}

	public function new():Void
	{
		backend.TaskHandler.initialize();

		#if android
		StorageUtil.requestPermissions();
		#end
		#if (mobile || webassembly)
		FileSystem.setCwd(StorageUtil.getStorageDirectory());
		#end

		super();

		stage != null ? init() : addEventListener(Event.ADDED_TO_STAGE, init);
	}

	function init(?e:Event):Void
	{
		if (hasEventListener(Event.ADDED_TO_STAGE))
			removeEventListener(Event.ADDED_TO_STAGE, init);

		setupGame();
	}

	function setupGame():Void
	{
		// Fonts of mods may not have the letters of every language
		openfl.text.Font.fallbackFonts.push(openfl.utils.Assets.getFont('assets/fonts/vcr.ttf'));

		final gaym:FlxGame = new FlxGame(1280, 720, states.InitState, 60, 60, true, false);
		untyped FlxG.cameras = new backend.rendering.ShadowCameraFrontEnd();

		@:privateAccess
		gaym._customSoundTray = objects.CustomSoundTray;

		addChild(gaym);

		@:privateAccess
		FlxG.game.addChildAt(fpsVar = new Framerate(), FlxG.game.getChildIndex(FlxG.game._inputContainer) + 1);
		debug.codename.SystemInfo.init();

		#if (FEATURE_MOBILE_CONTROLS && emscripten)
		TouchUtil.init();
		#end

		final mouseSprite:Sprite = new Sprite();
        FlxG.game.addChildAt(mouseSprite, FlxG.game.getChildIndex(fpsVar) + 1);
        untyped FlxG.mouse.cursorContainer = mouseSprite;

		FlxG.stage.align = "tl";
		FlxG.stage.scaleMode = NO_SCALE;

		#if FEATURE_HAPTICS
		extension.haptics.Haptic.initialize();
		#end

		if (fpsVar != null)
			fpsVar.visible = true;

		#if (desktop || emscripten)
		addChild(new ScreenshotCapture());
		#end
		final pauseForBackground:Void->Void = () ->
		{
			if (FlxG.state is states.PlayState)
				cast(FlxG.state, states.PlayState).pauseForBackground();
		};
		FlxG.stage.window.onHide.add(pauseForBackground);
		FlxG.stage.window.onMinimize.add(pauseForBackground);
		FlxG.stage.window.onDeactivate.add(pauseForBackground);

		#if ((desktop || emscripten) && FEATURE_MODS)
		FlxG.stage.window.onDropFile.add((file:lime.utils.DroppedFile, _:String, _x:Float, _y:Float) ->
		{
			if (FlxG.state is states.ModsMenuState)
				cast(FlxG.state, states.ModsMenuState).importPickedMod(file.path);
			#if emscripten
			else
				Mods.releasePickedMod(file.path);
			#end
		});
		#end

		#if (desktop || webassembly)
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, (e:KeyboardEvent) ->
		{
			if (Controls.instance?.justReleased('fullscreen'))
				FlxG.fullscreen = !FlxG.fullscreen;
		});
		#if emscripten
		// Until now it was the browser's
		untyped __cpp__('MAIN_THREAD_EM_ASM({ Module["limeOwnsF11"] = true; })');
		#end

		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, (e:KeyboardEvent) ->
		{
			if (e.shiftKey && e.keyCode == FlxKey.F4)
			{
				FlxTransitionableState.skipNextTransIn = FlxTransitionableState.skipNextTransOut = true;
				Paths.clearStoredMemory();
				Funkin.switchState(states.MainMenuState);
			}
		});

		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, (e:KeyboardEvent) ->
		{
			if (e.shiftKey && e.keyCode == FlxKey.F5)
				FlxG.resetState();
		});
		#end

		FlxG.signals.gameResized.add(backend.rendering.ShadowCameraFrontEnd.onGameResize);
	}
}
