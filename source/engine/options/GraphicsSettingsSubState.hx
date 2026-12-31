package options;

import objects.Character;

class GraphicsSettingsSubState extends BaseOptionsMenu
{
	var antialiasingOption:Int;
	var boyfriend:Character = null;

	#if mobile
	final platform:String = "Phones";
	#else
	final platform:String = "PCs";
	#end

	public function new()
	{
		title = 'Graphics';
		rpcTitle = 'Graphics Settings Menu'; // for Discord Rich Presence

		boyfriend = new Character(840, 170, 'bf', true);
		boyfriend.scale.set(0.75, 0.75);
		boyfriend.updateHitbox();
		boyfriend.dance();
		boyfriend.animation.onFinish.add(function(name:String) boyfriend.dance());
		boyfriend.visible = false;

		// I'd suggest using "Low Quality" as an example for making your own option since it is the simplest here
		var option:Option = new Option('Low Quality', // Name
			'If checked, disables some background details,\ndecreases loading times and improves performance.', // Description
			'lowQuality', // Save data variable name
			'bool'); // Variable type
		addOption(option);

		var option:Option = new Option('Anti-Aliasing', 'If unchecked, disables anti-aliasing, increases performance\nat the cost of sharper visuals.',
			'antialiasing', 'bool');
		option.onChange = onChangeAntiAliasing; // Changing onChange is only needed if you want to make a special interaction after it changes the value
		addOption(option);
		antialiasingOption = optionsArray.length - 1;

		var option:Option = new Option('Shaders', // Name
			"If unchecked, disables shaders.\nIt's used for some visual effects, and also CPU intensive for weaker " + platform + ".", // Description
			'shaders', 'bool');
		addOption(option);

		#if !web
		var option:Option = new Option('Loading Screens', // Name
			"EXPERIMENTAL: Allows Loading Screen, speeds up loading times,\nbut might be incompatible with older PCs.", // Description
			'loadingScreen', 'bool');
		addOption(option);

		#end

		var option:Option = new Option('Framerate', "Pretty self explanatory, isn't it?", 'framerate', 'int');
		addOption(option);

		final refreshRate:Int = Math.round(FlxG.stage.application.window.displayMode.refreshRate);
		option.minValue = 60;
		option.maxValue = 240;
		option.defaultValue = Std.int(FlxMath.bound(refreshRate, option.minValue, option.maxValue));
		option.displayFormat = '%v FPS';
		option.onChange = onChangeFramerate;

		#if !ios
		var option:Option = new Option('Unlocked Framerate', 'If checked, the game runs as fast as it can\nand the Framerate option is ignored.',
			'unlockedFramerate', 'bool');
		addOption(option);
		option.onChange = onChangeFramerate;
		#end

		#if (ios || webassembly)
		var option:Option = new Option('Debug Display', 'What the corner of the screen shows: the framerate and memory,\nwith system info, or the renderer\'s stats.',
			'debugDisplay', 'string', debug.codename.Framerate.MODES);
		addOption(option);
		option.onChange = ClientPrefs.applyDebugDisplay;
		#end

		super();
		insert(1, boyfriend);
	}

	function onChangeAntiAliasing()
	{
		for (sprite in members)
		{
			var sprite:FlxSprite = cast sprite;
			if (sprite != null && (sprite is FlxSprite) && !(sprite is FlxText))
			{
				sprite.antialiasing = FlxSprite.defaultAntialiasing = ClientPrefs.data.antialiasing;
			}
		}
	}

	function onChangeFramerate()
	{
		ClientPrefs.applyFramerate();
	}

	override function changeSelection(change:Int = 0)
	{
		super.changeSelection(change);
		boyfriend.visible = (antialiasingOption == curSelected);
	}
}
