package states;

import backend.Highscore;
import backend.ui.ShadowStyle;
import flixel.addons.transition.FlxTransitionableState;
import lime.system.System as LimeSystem;

import lime.ui.WindowVSyncMode;

class InitState extends FlxState
{
	override public function create():Void
	{
		super.create();
		
		FlxG.mouse.visible = false;
		FlxTransitionableState.skipNextTransIn = true;
		FlxTransitionableState.skipNextTransOut = true;

		Paths.clearStoredMemory();

		#if FEATURE_TRACY
		cpp.vm.tracy.TracyProfiler.setThreadName("main");
		#end

		#if FEATURE_VIDEOS
		hxvlc.util.Handle.initAsync();
		#end

		#if FEATURE_MODS
		Mods.pushGlobalMods();
		#end

		Mods.loadTopMod();

		#if FEATURE_HSCRIPT
		backend.scripting.ScriptSignalCalls.init();
		backend.scripting.GlobalScript.init();
		#end

		#if FEATURE_DISCORD_RPC
		DiscordClient.prepare();
		#end

		FlxG.fixedTimestep = false;
		FlxG.game.focusLostFramerate = 30;
		FlxG.keys.preventDefaultKeys = [TAB];
		FlxG.save.bind('funkin', CoolUtil.getSavePath());

		if (FlxG.save.data?.fullscreen)
			FlxG.fullscreen = FlxG.save.data.fullscreen;

		if (FlxG.save.data?.weekCompleted != null)
			StoryMenuState.weekCompleted = FlxG.save.data.weekCompleted;

		Controls.instance = new Controls();
		backend.input.PreciseInput.init();
		ClientPrefs.loadDefaultKeys();
		ClientPrefs.loadPrefs();
		#if emscripten
		backend.RenderSettings.loadRendererPreference();
		#end
		Highscore.load();
		ShadowStyle.applySavedTheme();

		#if FEATURE_MOBILE_CONTROLS
		MobileData.init();
		#end

		#if (mobile || emscripten)
		LimeSystem.allowScreenTimeout = ClientPrefs.data.screensaver;
		#end

		#if mobile
		mobile.backend.RenderScale.init();
		#end

		FlxSprite.defaultAntialiasing = ClientPrefs.data.antialiasing;
		FlxG.game.soundTray.active = true;
		FlxG.inputs.resetOnStateSwitch = false;

		#if android
		FlxG.android.preventDefaultKeys = [flixel.input.android.FlxAndroidKey.BACK];
		#end

		FlxG.stage.application.window.setVSyncMode(ClientPrefs.data.vsync ? WindowVSyncMode.ON : WindowVSyncMode.OFF);

		#if desktop
		backend.RenderSettings.applyLowLatency();
		#end

		TitleState.showIntro = true;
		var nextState:Class<FlxState> = FlxG.save.data.flashing == null && !FlashingState.leftState ? FlashingState : TitleState;
		Funkin.controls.isInSubstate = false;
		Funkin.switchState(nextState);
	}
}
