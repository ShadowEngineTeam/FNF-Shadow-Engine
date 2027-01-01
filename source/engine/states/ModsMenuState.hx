package states;

import backend.InputFormatter;
import backend.WeekData;
import backend.Mods;
import flixel.ui.FlxButton;
import flixel.FlxBasic;
import flixel.graphics.FlxGraphic;
import openfl.geom.Rectangle;
import openfl.utils.Assets;
import flixel.util.FlxSpriteUtil;
import objects.AttachedSprite;
import options.ModSettingsSubState;
import flixel.addons.transition.FlxTransitionableState;
import mobile.backend.TouchUtil;

class ModsMenuState extends MusicBeatState
{
	var bg:FlxSprite;
	var icon:FlxSprite;
	var modName:Alphabet;
	var modDesc:FlxText;
	var modRestartText:FlxText;
	var deleteButton:MenuButton;
	// The mod the delete button was pressed once for, a second press deletes it
	var deleteArmed:Null<String> = null;
	var modsList:ModsList = null;
	var importingMod:Bool = false;

	var bgList:FlxSprite;
	var buttonReload:MenuButton;
	var buttonImport:MenuButton;
	var buttonModFolder:MenuButton;
	var buttonEnableAll:MenuButton;
	var buttonDisableAll:MenuButton;
	var buttons:Array<MenuButton> = [];
	var settingsButton:MenuButton;

	var bgTitle:FlxSprite;
	var bgDescription:FlxSprite;
	var bgButtons:FlxSprite;

	public static var modsGroup:FlxTypedGroup<ModItem>;
	public static var curSelectedMod:Int = 0;

	var hoveringOnMods:Bool = true;
	var curSelectedButton:Int = 0; ///-1 = Enable/Disable All, -2 = Reload, -3 = Import, -4 = Mods Folder
	var modNameInitialY:Float = 0;

	var noModsSine:Float = 0;
	var noModsTxt:FlxText;

	var _lastControllerMode:Bool = false;
	var startMod:String = null;

	public function new(startMod:String = null)
	{
		this.startMod = startMod;
		super();
	}

	override function create()
	{
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();
		persistentUpdate = false;

		modsList = Mods.parseList();
		Mods.currentModDirectory = modsList.all[0] != null ? modsList.all[0] : '';

		#if FEATURE_DISCORD_RPC
		// Updating Discord Rich Presence
		DiscordClient.changePresence("In the Menus", null);
		#end

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF665AFF;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);
		bg.screenCenter();

		bgList = FlxSpriteUtil.drawRoundRect(new FlxSprite(40, 40).makeGraphic(340, 440, FlxColor.TRANSPARENT), 0, 0, 340, 440, 15, 15, FlxColor.BLACK);
		bgList.alpha = 0.6;

		modsGroup = new FlxTypedGroup<ModItem>();

		for (i => mod in modsList.all)
		{
			if (startMod == mod)
				curSelectedMod = i;

			var modItem:ModItem = new ModItem(mod);
			if (modsList.disabled.contains(mod))
			{
				modItem.icon.color = 0xFFFF6666;
				modItem.text.color = FlxColor.GRAY;
			}
			modsGroup.add(modItem);
		}

		// curSelectedMod is static, so deleting a mod (or changing the list elsewhere)
		// can leave the remembered index past the end of the new list
		if (curSelectedMod >= modsGroup.length)
			curSelectedMod = modsGroup.length > 0 ? modsGroup.length - 1 : 0;
		else if (curSelectedMod < 0)
			curSelectedMod = 0;

		var mod:ModItem = modsGroup.members[curSelectedMod];
		if (mod != null)
			bg.color = mod.bgColor;

		var buttonX = bgList.x;
		var buttonWidth = Std.int(bgList.width);
		var daY = 15;

		// The buttons under the list share the space down to the bottom bar, so they are as big as they can be on touch screens
		var rows:Int = 1 #if (!web || webassembly) + 1 #end + (Funkin.controls.mobileC ? 0 : 1);
		var buttonHeight:Int = Std.int(Math.min(90, (FlxG.height - 36 - (bgList.y + bgList.height + daY) - daY * (rows - 1)) / rows));

		var halfWidth:Int = Std.int((buttonWidth - 20) / 2);
		buttonReload = new MenuButton(buttonX, bgList.y + bgList.height + daY, halfWidth, buttonHeight, "RELOAD", reload);
		add(buttonReload);

		buttonImport = new MenuButton(buttonX + halfWidth + 20, buttonReload.y, halfWidth, buttonHeight, "IMPORT", importMod);
		add(buttonImport);

		var myY = buttonReload.y + buttonReload.bg.height + daY;
		#if webassembly
		buttonModFolder = new MenuButton(buttonX, myY, buttonWidth, buttonHeight, "IMPORT FOLDER", importModFolder);
		#elseif !web
		buttonModFolder = new MenuButton(buttonX, myY, buttonWidth, buttonHeight, "MODS FOLDER", openModsFolder);
		#end
		#if (!web || webassembly)
		add(buttonModFolder);
		myY += buttonModFolder.bg.height + daY;
		#end

		buttonEnableAll = new MenuButton(buttonX, myY, buttonWidth, buttonHeight, "ENABLE ALL", function()
		{
			buttonEnableAll.ignoreCheck = false;
			for (mod in modsGroup.members)
			{
				if (mod == null)
					continue;
				if (modsList.disabled.contains(mod.folder))
				{
					modsList.disabled.remove(mod.folder);
					modsList.enabled.push(mod.folder);
					mod.icon.color = FlxColor.WHITE;
					mod.text.color = FlxColor.WHITE;
				}
			}
			updateModDisplayData();
			checkToggleButtons();
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		});
		buttonEnableAll.bg.color = FlxColor.GREEN;
		buttonEnableAll.focusChangeCallback = function(focus:Bool) if (!focus)
			buttonEnableAll.bg.color = FlxColor.GREEN;
		if (!Funkin.controls.mobileC)
			add(buttonEnableAll);

		buttonDisableAll = new MenuButton(buttonX, myY, buttonWidth, buttonHeight, "DISABLE ALL", function()
		{
			buttonDisableAll.ignoreCheck = false;
			for (mod in modsGroup.members)
			{
				if (mod == null)
					continue;
				if (modsList.enabled.contains(mod.folder))
				{
					modsList.enabled.remove(mod.folder);
					modsList.disabled.push(mod.folder);
					mod.icon.color = 0xFFFF6666;
					mod.text.color = FlxColor.GRAY;
				}
			}
			updateModDisplayData();
			checkToggleButtons();
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		});
		buttonDisableAll.bg.color = 0xFFFF6666;
		buttonDisableAll.focusChangeCallback = function(focus:Bool) if (!focus)
			buttonDisableAll.bg.color = 0xFFFF6666;
		if (!Funkin.controls.mobileC)
			add(buttonDisableAll);
		checkToggleButtons();

		if (modsList.all.length < 1)
		{
			buttonDisableAll.visible = buttonDisableAll.enabled = false;
			buttonEnableAll.visible = true;

			var myX = bgList.x + bgList.width + 20;
			noModsTxt = new FlxText(myX, 0, FlxG.width - myX - 20, '', 48);
			final meanie:String = FlxG.random.bool(0.1) ? '\nBITCH.' : '';
			noModsTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			noModsTxt.borderSize = 2;
			add(noModsTxt);
			inputTexts.add(function(_)
			{
				noModsTxt.text = 'NO MODS INSTALLED\n${getBackText().toUpperCase()} TO EXIT OR INSTALL A MOD$meanie';
				noModsTxt.screenCenter(Y);
			});

			var txt = new FlxText(bgList.x + 15, bgList.y + 15, bgList.width - 30, "No Mods found.", 16);
			txt.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE);
			add(txt);

			changeSelectedMod();
			curSelectedButton = -3;
			buttonImport.onFocus = true;
			#if FEATURE_MOBILE_CONTROLS
			addTouchPad("NONE", "B");
			#end
			return super.create();
		}

		bgTitle = FlxSpriteUtil.drawRoundRectComplex(new FlxSprite(bgList.x + bgList.width + 20, 40).makeGraphic(840, 180, FlxColor.TRANSPARENT), 0, 0, 840,
			180, 15, 15, 0, 0, FlxColor.BLACK);
		bgTitle.alpha = 0.6;
		add(bgTitle);

		icon = new FlxSprite(bgTitle.x + 15, bgTitle.y + 15);
		add(icon);

		modNameInitialY = icon.y + 80;
		modName = new Alphabet(icon.x + 165, modNameInitialY, "", true);
		modName.scaleY = 0.8;
		add(modName);

		bgDescription = FlxSpriteUtil.drawRoundRectComplex(new FlxSprite(bgTitle.x, bgTitle.y + 200).makeGraphic(840, 450, FlxColor.TRANSPARENT), 0, 0, 840,
			450, 0, 0, 15, 15, FlxColor.BLACK);
		bgDescription.alpha = 0.6;
		add(bgDescription);

		modDesc = new FlxText(bgDescription.x + 15, bgDescription.y + 15, bgDescription.width - 30, "", 24);
		modDesc.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, LEFT);
		add(modDesc);

		var myHeight = 100;
		modRestartText = new FlxText(bgDescription.x + 15, bgDescription.y + bgDescription.height - myHeight - 25, bgDescription.width - 30,
			"* Moving or Toggling On/Off this Mod will restart the game.", 16);
		modRestartText.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, RIGHT);
		add(modRestartText);

		bgButtons = FlxSpriteUtil.drawRoundRectComplex(new FlxSprite(bgDescription.x,
			bgDescription.y + bgDescription.height - myHeight).makeGraphic(840, myHeight, FlxColor.TRANSPARENT), 0, 0, 840,
			myHeight, 0, 0, 15, 15, FlxColor.WHITE);
		bgButtons.color = FlxColor.BLACK;
		bgButtons.alpha = 0.2;
		add(bgButtons);

		var buttonsX = bgButtons.x + 15;
		var buttonsY = bgButtons.y + 10;

		var button = new MenuButton(buttonsX, buttonsY, 80, 80, Paths.image('modsMenuButtons'), function() moveModToPosition(0), 54, 54); // Move to the top
		button.icon.animation.add('icon', [0]);
		button.icon.animation.play('icon', true);
		add(button);
		buttons.push(button);

		var button = new MenuButton(buttonsX + 100, buttonsY, 80, 80, Paths.image('modsMenuButtons'), function() moveModToPosition(curSelectedMod - 1), 54,
			54); // Move up
		button.icon.animation.add('icon', [1]);
		button.icon.animation.play('icon', true);
		add(button);
		buttons.push(button);

		var button = new MenuButton(buttonsX + 200, buttonsY, 80, 80, Paths.image('modsMenuButtons'), function() moveModToPosition(curSelectedMod + 1), 54,
			54); // Move down
		button.icon.animation.add('icon', [2]);
		button.icon.animation.play('icon', true);
		add(button);
		buttons.push(button);

		if (modsList.all.length < 2)
		{
			for (button in buttons)
				button.enabled = false;
		}

		settingsButton = new MenuButton(buttonsX + 300, buttonsY, 80, 80, Paths.image('modsMenuButtons'), function() // Settings
		{
			var curMod:ModItem = modsGroup.members[curSelectedMod];
			if (curMod != null && curMod.settings != null && curMod.settings.length > 0)
			{
				switchSubState(ModSettingsSubState, [curMod.settings, curMod.folder, curMod.name]);
			}
		}, 54, 54);

		settingsButton.icon.animation.add('icon', [3]);
		settingsButton.icon.animation.play('icon', true);
		add(settingsButton);
		buttons.push(settingsButton);

		if (mod == null || mod.settings == null || mod.settings.length < 1)
			settingsButton.enabled = false;

		var button = new MenuButton(buttonsX + 400, buttonsY, 80, 80, Paths.image('modsMenuButtons'), function() // On/Off
		{
			var curMod:ModItem = modsGroup.members[curSelectedMod];
			if (curMod == null)
				return;
			var mod:String = curMod.folder;
			if (!modsList.disabled.contains(mod)) // Enable
			{
				modsList.enabled.remove(mod);
				modsList.disabled.push(mod);
			}
			else // Disable
			{
				modsList.disabled.remove(mod);
				modsList.enabled.push(mod);
			}
			curMod.icon.color = modsList.disabled.contains(mod) ? 0xFFFF6666 : FlxColor.WHITE;
			curMod.text.color = modsList.disabled.contains(mod) ? FlxColor.GRAY : FlxColor.WHITE;

			if (curMod.mustRestart)
				waitingToRestart = true;
			updateModDisplayData();
			checkToggleButtons();
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		}, 54, 54);
		button.icon.animation.add('icon', [4]);
		button.icon.animation.play('icon', true);
		add(button);
		buttons.push(button);
		button.focusChangeCallback = function(focus:Bool)
		{
			if (!focus)
			{
				var focusedMod:ModItem = modsGroup.members[curSelectedMod];
				button.bg.color = (focusedMod != null && modsList.enabled.contains(focusedMod.folder)) ? FlxColor.GREEN : 0xFFFF6666;
			}
		};

		deleteButton = new MenuButton(buttonsX + 500, buttonsY, Std.int(bgButtons.width - 530), 80, "DELETE", deleteMod);
		deleteButton.bg.color = 0xFFFF6666;
		deleteButton.focusChangeCallback = function(focus:Bool) if (!focus)
			deleteButton.bg.color = 0xFFFF6666;
		add(deleteButton);
		buttons.push(deleteButton);

		if (modsList.all.length < 1)
		{
			for (btn in buttons)
				btn.enabled = false;
			button.focusChangeCallback = null;
		}

		add(bgList);
		add(modsGroup);
		_lastControllerMode = Funkin.controls.controllerMode;

		changeSelectedMod();

		var bottomBG = new FlxSprite(0, FlxG.height - 26).makeGraphic(FlxG.width, 26, 0xFF000000);
		bottomBG.alpha = 0.6;
		add(bottomBG);

		var bottomText = new FlxText(bottomBG.x, bottomBG.y + 4, FlxG.width, '', 16);
		bottomText.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, CENTER);
		bottomText.scrollFactor.set();
		add(bottomText);
		inputTexts.add(_ -> bottomText.text = '${getBackText()} To Leave');

		#if FEATURE_MOBILE_CONTROLS
		addTouchPad("UP_DOWN", "B");
		touchPad.y -= 215; // so that you can press the buttons.
		if (Funkin.controls.mobileC)
			touchPad.alpha = 0.3;
		#end
		super.create();
	}

	function getBackText():String
		return '${InputFormatter.getPressName()} ${InputFormatter.getInputName(Funkin.controls.gamepadBinds['back'][0], 'B', 'BACKSPACE')}';

	var nextAttempt:Float = 1;
	var holdingMod:Bool = false;
	var mouseOffsets:FlxPoint = new FlxPoint();
	var holdingElapsed:Float = 0;
	var gottaClickAgain:Bool = false;

	var holdTime:Float = 0;
	var exiting:Bool = false;

	override function update(elapsed:Float)
	{
		if (Funkin.controls.BACK && hoveringOnMods && !exiting)
		{
			exiting = true;
			if (colorTween != null)
			{
				colorTween.cancel();
			}
			if (saveTxt())
				reloadGlobalScripts();

			FlxG.sound.play(Paths.sound('cancelMenu'));
			compileShaders(() ->
			{
				if (waitingToRestart)
				{
					TitleState.showIntro = true;
					FlxG.sound.music.fadeOut(0.3);
					if (FreeplayState.vocals != null)
					{
						FreeplayState.vocals.fadeOut(0.3);
						FreeplayState.vocals = null;
					}
					FlxG.camera.fade(FlxColor.BLACK, 0.5, false, FlxG.resetGame, false);
				}
				else
					Funkin.switchState(MainMenuState);
			});

			persistentUpdate = false;
			FlxG.autoPause = ClientPrefs.data.autoPause;
			FlxG.mouse.visible = false;
			return;
		}

		if (Math.abs(FlxG.mouse.deltaX) > 10 || Math.abs(FlxG.mouse.deltaY) > 10)
		{
			Funkin.controls.controllerMode = false;
			if (!FlxG.mouse.visible)
				FlxG.mouse.visible = true;
		}

		if (Funkin.controls.controllerMode != _lastControllerMode)
		{
			if (Funkin.controls.controllerMode)
				FlxG.mouse.visible = false;
			_lastControllerMode = Funkin.controls.controllerMode;
		}

		if (Funkin.controls.UI_DOWN_R || Funkin.controls.UI_UP_R)
			holdTime = 0;

		if (modsList.all.length > 0)
		{
			if (Funkin.controls.controllerMode && holdingMod)
			{
				holdingMod = false;
				holdingElapsed = 0;
				updateItemPositions();
			}
			var lastMode = hoveringOnMods;
			if (modsList.all.length > 1)
			{
				if (!Funkin.controls.mobileC && FlxG.mouse.justPressed)
				{
					for (i in centerMod - 2...centerMod + 3)
					{
						var mod = modsGroup.members[i];
						if (mod != null && mod.visible && FlxG.mouse.overlaps(mod))
						{
							hoveringOnMods = true;
							var button = getButton();
							button.ignoreCheck = button.onFocus = false;
							mouseOffsets.x = FlxG.mouse.x - mod.x;
							mouseOffsets.y = FlxG.mouse.y - mod.y;
							curSelectedMod = i;
							changeSelectedMod();
							break;
						}
					}
					hoveringOnMods = true;
					var button = getButton();
					button.ignoreCheck = button.onFocus = false;
					gottaClickAgain = false;
				}

				if (hoveringOnMods)
				{
					var shiftMult:Int = (FlxG.keys.pressed.SHIFT
						|| FlxG.gamepads.anyPressed(LEFT_SHOULDER)
						|| FlxG.gamepads.anyPressed(RIGHT_SHOULDER)) ? 4 : 1;
					if (Funkin.controls.UI_DOWN_P)
						changeSelectedMod(shiftMult);
					else if (Funkin.controls.UI_UP_P)
						changeSelectedMod(-shiftMult);
					else if (FlxG.mouse.deltaWheel.y != 0)
						changeSelectedMod(-Math.round(FlxG.mouse.deltaWheel.y) * shiftMult, true);
					else if (FlxG.keys.justPressed.HOME
						|| FlxG.keys.justPressed.END
						|| FlxG.gamepads.anyJustPressed(LEFT_TRIGGER)
						|| FlxG.gamepads.anyJustPressed(RIGHT_TRIGGER))
					{
						if (FlxG.keys.justPressed.END || FlxG.gamepads.anyJustPressed(RIGHT_TRIGGER))
							curSelectedMod = modsList.all.length - 1;
						else
							curSelectedMod = 0;
						changeSelectedMod();
					}
					else if (Funkin.controls.UI_UP || Funkin.controls.UI_DOWN)
					{
						var lastHoldTime:Float = holdTime;
						holdTime += elapsed;
						if (holdTime > 0.5 && Math.floor(lastHoldTime * 8) != Math.floor(holdTime * 8))
							changeSelectedMod(shiftMult * (Funkin.controls.UI_UP ? -1 : 1));
					}
					else if (FlxG.mouse.pressed && !Funkin.controls.mobileC && !gottaClickAgain)
					{
						var curMod:ModItem = modsGroup.members[curSelectedMod];
						if (curMod != null)
						{
							if (!holdingMod && FlxG.mouse.justMoved && FlxG.mouse.overlaps(curMod))
								holdingMod = true;

							if (holdingMod)
							{
								var moved:Bool = false;
								for (i in centerMod - 2...centerMod + 3)
								{
									var mod = modsGroup.members[i];
									if (mod != null && mod.visible && FlxG.mouse.overlaps(mod) && curSelectedMod != i)
									{
										moveModToPosition(i);
										moved = true;
										break;
									}
								}

								if (!moved)
								{
									var factor:Float = -1;
									if (FlxG.mouse.y < bgList.y)
										factor = Math.abs(Math.max(0.2, Math.min(0.5, 0.5 - (bgList.y - FlxG.mouse.y) / 100)));
									else if (FlxG.mouse.y > bgList.y + bgList.height)
										factor = Math.abs(Math.max(0.2, Math.min(0.5, 0.5 - (FlxG.mouse.y - bgList.y - bgList.height) / 100)));

									if (factor >= 0)
									{
										holdingElapsed += elapsed;
										if (holdingElapsed >= factor)
										{
											holdingElapsed = 0;
											var newPos = curSelectedMod;
											if (FlxG.mouse.y < bgList.y)
												newPos--;
											else
												newPos++;
											moveModToPosition(Std.int(Math.max(0, Math.min(modsGroup.length - 1, newPos))));
										}
									}
								}
								curMod.x = FlxG.mouse.x - mouseOffsets.x;
								curMod.y = FlxG.mouse.y - mouseOffsets.y;
							}
						}
					}
					else if (FlxG.mouse.justReleased && !Funkin.controls.mobileC && holdingMod)
					{
						holdingMod = false;
						holdingElapsed = 0;
						updateItemPositions();
					}
				}
			}

			if (lastMode == hoveringOnMods)
			{
				if (hoveringOnMods)
				{
					if (Funkin.controls.UI_RIGHT_P)
					{
						hoveringOnMods = false;
						var button = getButton();
						button.ignoreCheck = button.onFocus = false;
						curSelectedButton = 0;
						changeSelectedButton();
					}
				}
				else
				{
					if (Funkin.controls.BACK)
					{
						hoveringOnMods = true;
						var button = getButton();
						button.ignoreCheck = button.onFocus = false;
						changeSelectedMod();
					}
					else if (Funkin.controls.ACCEPT)
					{
						var button = getButton();
						if (button.onClick != null)
							button.onClick();
					}
					else if (curSelectedButton < 0)
					{
						if (Funkin.controls.UI_UP_P)
						{
							switch (curSelectedButton)
							{
								case -2 | -3:
									curSelectedMod = 0;
									hoveringOnMods = true;
									var button = getButton();
									button.ignoreCheck = button.onFocus = false;
									changeSelectedMod();
								case -4:
									selectButton(-2);
								case -1:
									selectButton(#if web -2 #else -4 #end);
							}
						}
						else if (Funkin.controls.UI_DOWN_P)
						{
							switch (curSelectedButton)
							{
								case -2 | -3:
									#if web
									selectButton(-1);
									#else
									selectButton(-4);
								case -4:
									if (Funkin.controls.mobileC)
									{
										curSelectedMod = 0;
										hoveringOnMods = true;
										var button = getButton();
										button.ignoreCheck = button.onFocus = false;
										changeSelectedMod();
									}
									else
										selectButton(-1);
									#end
								case -1:
									curSelectedMod = 0;
									hoveringOnMods = true;
									var button = getButton();
									button.ignoreCheck = button.onFocus = false;
									changeSelectedMod();
							}
						}
						else if (Funkin.controls.UI_LEFT_P && curSelectedButton == -3)
							selectButton(-2);
						else if (Funkin.controls.UI_RIGHT_P)
							selectButton(curSelectedButton == -2 ? -3 : 0);
					}
					else if (Funkin.controls.UI_LEFT_P)
						changeSelectedButton(-1);
					else if (Funkin.controls.UI_RIGHT_P)
						changeSelectedButton(1);
				}
			}
		}
		else
		{
			noModsSine += 180 * elapsed;
			noModsTxt.alpha = 1 - Math.sin((Math.PI * noModsSine) / 180);

			if (Funkin.controls.ACCEPT)
				importMod();

			// Keep refreshing mods list every 2 seconds until you add a mod on the folder
			nextAttempt -= elapsed;
			if (nextAttempt < 0)
			{
				nextAttempt = 1;
				@:privateAccess
				Mods.updateModList();
				modsList = Mods.parseList();
				if (modsList.all.length > 0)
				{
					trace('mod(s) found! reloading');
					reload();
				}
			}
		}
		super.update(elapsed);
	}

	function changeSelectedButton(add:Int = 0)
	{
		var max = buttons.length - 1;

		var button = getButton();
		button.ignoreCheck = button.onFocus = false;

		curSelectedButton += add;
		if (curSelectedButton < -4)
			curSelectedButton = -4;
		else if (curSelectedButton > max)
			curSelectedButton = max;

		callOnScripts('onChangeSelectedButton');

		var button = getButton();
		button.ignoreCheck = button.onFocus = true;

		var curMod:ModItem = modsGroup.members[curSelectedMod];
		if (curMod != null)
			curMod.selectBg.visible = false;
		if (curSelectedButton < 0)
		{
			bgButtons.color = FlxColor.BLACK;
			bgButtons.alpha = 0.2;
		}
		else
		{
			bgButtons.color = FlxColor.WHITE;
			bgButtons.alpha = 0.8;
		}

		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
	}

	function selectButton(id:Int)
	{
		var button = getButton();
		button.ignoreCheck = button.onFocus = false;
		curSelectedButton = id;
		changeSelectedButton();
	}

	function getButton()
	{
		switch (curSelectedButton)
		{
			case -3:
				return buttonImport;
			case -2:
				return buttonReload;
			#if !web
			case -4:
				return buttonModFolder;
			#end
			case -1:
				return buttonEnableAll.enabled ? buttonEnableAll : buttonDisableAll;
		}

		if (modsList.all.length < 1)
			return buttonReload; // prevent possible crash from my irresponsibility
		return buttons[Std.int(Math.max(0, Math.min(buttons.length - 1, curSelectedButton)))];
	}

	function changeSelectedMod(add:Int = 0, isMouseWheel:Bool = false)
	{
		var max = modsList.all.length - 1;
		if (max < 0)
			return;

		if (hoveringOnMods)
		{
			var button = getButton();
			button.ignoreCheck = button.onFocus = false;
		}

		var lastSelected = curSelectedMod;
		curSelectedMod += add;

		var limited:Bool = false;
		if (curSelectedMod < 0)
		{
			curSelectedMod = 0;
			limited = true;
		}
		else if (curSelectedMod > max)
		{
			curSelectedMod = max;
			limited = true;
		}
		callOnScripts('onChangeSelectedMod');
		if (!Funkin.controls.mobileC && !isMouseWheel && limited && Math.abs(add) == 1)
		{
			if (add < 0) // pressed up on first mod
			{
				curSelectedMod = lastSelected;
				hoveringOnMods = false;
				curSelectedButton = -1;
				changeSelectedButton();
				return;
			}
			else // pressed down on last mod
			{
				curSelectedMod = lastSelected;
				hoveringOnMods = false;
				curSelectedButton = -2;
				changeSelectedButton();
				return;
			}
		}

		holdingMod = false;
		holdingElapsed = 0;
		gottaClickAgain = true;
		updateModDisplayData();
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);

		if (hoveringOnMods)
		{
			var curMod:ModItem = modsGroup.members[curSelectedMod];
			if (curMod != null)
				curMod.selectBg.visible = true;
			bgButtons.color = FlxColor.BLACK;
			bgButtons.alpha = 0.2;
		}
	}

	var colorTween:FlxTween = null;

	function updateModDisplayData()
	{
		var curMod:ModItem = modsGroup.members[curSelectedMod];
		if (curMod == null)
			return;

		if (colorTween != null)
		{
			colorTween.cancel();
			colorTween.destroy();
		}
		colorTween = FlxTween.color(bg, 1, bg.color, curMod.bgColor, {onComplete: function(twn:FlxTween) colorTween = null});

		if (Math.abs(centerMod - curSelectedMod) > 2)
		{
			if (centerMod < curSelectedMod)
				centerMod = curSelectedMod - 2;
			else
				centerMod = curSelectedMod + 2;
		}
		updateItemPositions();

		icon.loadGraphic(curMod.icon.graphic, true, curMod.iconFrameWidth, curMod.iconFrameHeight);
		icon.antialiasing = curMod.icon.antialiasing;
		icon.setGraphicSize(150, 150);
		icon.updateHitbox();

		if (curMod.totalFrames > 0)
		{
			icon.animation.add("icon", curMod.iconFrames, curMod.iconFrameRate);
			icon.animation.play("icon");
			icon.animation.curAnim.curFrame = curMod.icon.animation.curAnim.curFrame;
		}

		if (modName.scaleX != 0.8)
			modName.setScale(0.8);
		modName.text = curMod.name;
		var newScale = Math.min(620 / (modName.width / 0.8), 0.8);
		modName.setScale(newScale, Math.min(newScale * 1.35, 0.8));
		modName.y = modNameInitialY - (modName.height / 2);
		modRestartText.visible = curMod.mustRestart;
		setDeleteArmed(null);
		modDesc.text = curMod.desc;

		for (button in buttons)
			if (button.focusChangeCallback != null)
				button.focusChangeCallback(button.onFocus);
		settingsButton.enabled = (curMod.settings != null && curMod.settings.length > 0);
	}

	var centerMod:Int = 2;

	function updateItemPositions()
	{
		var maxVisible = Math.max(4, centerMod + 2);
		var minVisible = Math.max(0, centerMod - 2);
		for (i => mod in modsGroup.members)
		{
			if (mod == null)
			{
				trace('Mod #$i is null, maybe it was ' + modsList.all[i]);
				continue;
			}

			mod.visible = (i >= minVisible && i <= maxVisible);
			mod.x = bgList.x + 5;
			mod.y = bgList.y + (86 * (i - centerMod + 2)) + 5;

			mod.alpha = 0.6;
			if (i == curSelectedMod)
				mod.alpha = 1;
			mod.selectBg.visible = (i == curSelectedMod && hoveringOnMods);
		}
	}

	var waitingToRestart:Bool = false;

	function moveModToPosition(?mod:String = null, position:Int = 0)
	{
		if (mod == null)
			mod = modsList.all[curSelectedMod];
		if (position >= modsList.all.length)
			position = 0;
		else if (position < 0)
			position = modsList.all.length - 1;

		trace('Moved mod $mod to position $position');
		var id:Int = modsList.all.indexOf(mod);
		if (position == id)
			return;

		var curMod:ModItem = modsGroup.members[id];
		if (curMod == null)
			return;

		var otherMod:ModItem = (position >= 0 && position < modsGroup.length) ? modsGroup.members[position] : null;
		if (curMod.mustRestart || (otherMod != null && otherMod.mustRestart))
			waitingToRestart = true;

		modsGroup.remove(curMod, true);
		modsList.all.remove(mod);
		modsGroup.insert(position, curMod);
		modsList.all.insert(position, mod);

		curSelectedMod = position;
		updateModDisplayData();
		updateItemPositions();

		if (!hoveringOnMods)
		{
			var curMod:ModItem = modsGroup.members[curSelectedMod];
			if (curMod != null)
				curMod.selectBg.visible = false;
		}
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
	}

	function checkToggleButtons()
	{
		final focused:Bool = (buttonEnableAll.enabled && buttonEnableAll.onFocus) || (buttonDisableAll.enabled && buttonDisableAll.onFocus);
		final keepFocus:Bool = focused && (buttonEnableAll.ignoreCheck || buttonDisableAll.ignoreCheck);

		buttonEnableAll.visible = buttonEnableAll.enabled = buttonEnableAll.active = modsList.disabled.length > 0;
		buttonDisableAll.visible = buttonDisableAll.enabled = buttonDisableAll.active = !buttonEnableAll.visible;

		// both buttons share a spot, the one shown now keeps the keyboard focus
		if (keepFocus)
		{
			final shown:MenuButton = buttonEnableAll.enabled ? buttonEnableAll : buttonDisableAll;
			shown.ignoreCheck = shown.onFocus = true;
		}
	}

	#if !web
	function openModsFolder()
	{
		#if android
		android.Tools.openDataFolder();
		#else
		if (!FileSystem.exists(Paths.mods()))
			FileSystem.createDirectory(Paths.mods());
		#if ios
		// FlxG.openURL only opens web links, this opens the folder in the Files app
		lime.system.System.openURL('shareddocuments://' + haxe.io.Path.normalize(Paths.mods()));
		#else
		CoolUtil.openFolder(Paths.mods());
		#end
		#end
	}
	#end

	function importMod()
	{
		lime.ui.FileDialog.openFile(FlxG.stage.window, 'Import a mod archive', function(files:Array<String>, filter:lime.ui.FileDialogFilter)
		{
			if (files == null || files.length < 1)
				return;

			importPickedMod(files[0]);
		}, [
			// Android's picker filters by file type, which many file providers do not know for 7z and rar
			new lime.ui.FileDialogFilter('Mod archive', #if android '*' #else 'zip;7z;rar;tar;gz;tgz;bz2;tbz2;xz;txz;lz;lzma' #end)
		]);
	}

	#if webassembly
	function importModFolder():Void
	{
		lime.ui.FileDialog.openDirectory(FlxG.stage.window, 'Import a mod folder', (folders:Array<String>) ->
		{
			if (folders != null && folders.length > 0)
				importPickedMod(folders[0], true);
		});
	}
	#end

	public function importPickedMod(path:String, directory:Bool = false):Void
	{
		if (FlxG.state != this || subState != null || importingMod)
		{
			#if webassembly
			Mods.releasePickedMod(path);
			#end
			return;
		}

		importingMod = true;
		switchSubState(substates.ModImportSubState, [path, function(folder:Null<String>, error:Null<String>)
		{
			importingMod = false;
			if (FlxG.state != this)
				return;
			if (error != null)
			{
				CoolUtil.showPopUp('Could not import the mod.\n$error', 'Import Mod');
				return;
			}
			trace('installed mod "$folder"');
			reload();
		}, directory]);
	}

	function reload()
	{
		callOnScripts('onReloadMods');
		saveTxt();
		#if FEATURE_CPPIA
		backend.scripting.CppiaMods.load(true);
		#end
		reloadGlobalScripts();
		FlxG.autoPause = ClientPrefs.data.autoPause;
		var curMod:ModItem = modsGroup.members[curSelectedMod];
		compileShaders(() ->
		{
			FlxTransitionableState.skipNextTransIn = true;
			FlxTransitionableState.skipNextTransOut = true;
			Funkin.switchState(ModsMenuState, [curMod != null ? curMod.folder : null]);
		});
	}

	// The mods' shaders compile before the menu is left
	function compileShaders(onComplete:Void->Void):Void
	{
		if (ClientPrefs.data.shaders)
		{
			switchSubState(substates.ShaderCompileSubState, [onComplete]);
			return;
		}

		onComplete();
	}

	function setDeleteArmed(folder:Null<String>)
	{
		deleteArmed = folder;
		if (deleteButton != null)
		{
			final label:String = folder != null ? "SURE?" : "DELETE";
			deleteButton.textOn.text = deleteButton.textOff.text = label;
			// centerOnBg places relative to the button, and the texts are already added to it
			deleteButton.centerOnBg(deleteButton.textOn);
			deleteButton.textOn.x += deleteButton.x;
			deleteButton.textOn.y += deleteButton.y - 30;
			deleteButton.centerOnBg(deleteButton.textOff);
			deleteButton.textOff.x += deleteButton.x;
			deleteButton.textOff.y += deleteButton.y;
		}
	}

	function deleteMod()
	{
		var curMod:ModItem = modsGroup.members[curSelectedMod];
		if (curMod == null)
			return;

		if (deleteArmed != curMod.folder)
		{
			setDeleteArmed(curMod.folder);
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
			return;
		}

		setDeleteArmed(null);
		try
		{
			Mods.deleteMod(curMod.folder);
		}
		catch (e:Dynamic)
		{
			CoolUtil.showPopUp('Could not delete the mod.\n$e', 'Delete Mod');
			return;
		}

		modsList.all.remove(curMod.folder);
		modsList.enabled.remove(curMod.folder);
		modsList.disabled.remove(curMod.folder);
		FlxG.sound.play(Paths.sound('cancelMenu'));
		reload();
	}

	function reloadGlobalScripts():Void
	{
		Mods.pushGlobalMods();
		Mods.loadTopMod();
		#if FEATURE_HSCRIPT
		backend.scripting.GlobalScript.reload();
		#end
	}

	/** Whether the list of mods is another one than before. */
	function saveTxt():Bool
	{
		var fileStr:String = '';
		for (mod in modsList.all)
		{
			if (mod.trim().length < 1)
				continue;

			if (fileStr.length > 0)
				fileStr += '\n';

			var on = '1';
			if (modsList.disabled.contains(mod))
				on = '0';
			fileStr += '$mod|$on';
		}

		var path:String = #if mobile Sys.getCwd() + #end 'modsList.txt';
		final changed:Bool = !FileSystem.exists(path) || File.getContent(path).trim() != fileStr;
		File.saveContent(path, fileStr);
		return changed;
	}
}

class ModItem extends FlxSpriteGroup
{
	public var selectBg:FlxSprite;
	public var icon:FlxSprite;
	public var text:FlxText;
	public var totalFrames:Int = 0;
	public var iconFrameWidth:Int = 150;
	public var iconFrameHeight:Int = 150;
	public var iconFrames:Array<Int> = [];
	public var iconFrameRate:Float = 10;

	// options
	public var name:String = 'Unknown Mod';
	public var desc:String = 'No description provided.';
	public var iconFps:Int = 10;
	public var bgColor:FlxColor = 0xFF665AFF;
	public var pack:Dynamic = null;
	public var folder:String = 'unknownMod';
	public var mustRestart:Bool = false;
	public var settings:Array<Dynamic> = null;

	public function new(folder:String)
	{
		super();

		this.folder = folder;
		pack = Mods.getPack(folder);

		var path:String = Paths.mods('$folder/data/settings.json');
		if (FileSystem.exists(path))
		{
			var data:String = File.getContent(path);
			try
			{
				// trace('trying to load settings: $folder');
				settings = Json.parse(data, path);
			}
			catch (e:Dynamic)
			{
				var errorTitle = 'Mod name: ' + Mods.currentModDirectory;
				var errorMsg = 'An error occurred: $e';
				CoolUtil.showPopUp(errorMsg, errorTitle);
			}
		}

		selectBg = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		selectBg.alpha = 0.8;
		selectBg.visible = false;
		add(selectBg);

		icon = new FlxSprite(5, 5);
		icon.antialiasing = ClientPrefs.data.antialiasing;
		add(icon);

		text = new FlxText(95, 38, 230, "", 16);
		text.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		text.borderSize = 2;
		text.y -= Std.int(text.height / 2);
		add(text);

		var isPixel = false;
		var bmp:Null<FlxGraphic> = null;
		var animated:Null<AnimatedIcon> = null;
		for (name in ['pack', 'pack-pixel'])
		{
			animated = loadAnimatedIcon(Paths.mods('$folder/$name.gif'), GIF) ?? loadAnimatedIcon(Paths.mods('$folder/$name.webp'), WEBP);
			if (animated != null)
			{
				isPixel = name == 'pack-pixel';
				bmp = animated.graphic;
				break;
			}
		}
		if (bmp == null)
		{
			bmp = Paths.cacheBitmap(Paths.mods('$folder/pack.png'));
			if (bmp == null)
			{
				bmp = Paths.cacheBitmap(Paths.mods('$folder/pack-pixel.png'));
				isPixel = true;
			}
		}
		if (animated != null)
		{
			iconFrameWidth = animated.width;
			iconFrameHeight = animated.height;
		}

		if (bmp != null)
		{
			icon.loadGraphic(bmp, true, iconFrameWidth, iconFrameHeight);
			if (isPixel)
				icon.antialiasing = false;
		}
		else
			icon.loadGraphic(Paths.image('unknownMod'), true, 150, 150);
		icon.setGraphicSize(75, 75);
		icon.updateHitbox();

		this.name = folder;
		if (pack != null)
		{
			if (pack.name != null)
				this.name = pack.name;
			if (pack.description != null)
				this.desc = pack.description;
			if (pack.iconFramerate != null)
				this.iconFps = pack.iconFramerate;
			if (pack.color != null)
			{
				this.bgColor = FlxColor.fromRGB(pack.color[0] != null ? pack.color[0] : 170, pack.color[1] != null ? pack.color[1] : 0,
					pack.color[2] != null ? pack.color[2] : 255);
			}
			this.mustRestart = (pack.restart == true);
		}
		text.text = this.name;

		if (animated != null)
		{
			totalFrames = animated.frameCount;
			iconFrames = animated.frames;
			iconFrameRate = animated.frameRate;
		}
		else if (bmp != null)
		{
			totalFrames = Math.floor(bmp.width / 150) * Math.floor(bmp.height / 150);
			iconFrames = [for (i in 0...totalFrames) i];
			iconFrameRate = iconFps;
		}
		if (totalFrames > 0)
		{
			icon.animation.add("icon", iconFrames, iconFrameRate);
			icon.animation.play("icon");
		}
		selectBg.scale.set(width + 5, height + 5);
		selectBg.updateHitbox();
	}

	// Frames past these are left out, so the sheet stays within what every GPU takes
	static inline final MAX_ICON_FRAMES:Int = 512;
	static inline final MAX_ICON_SHEET_SIZE:Int = 4096;

	/**
	 * Decodes an animated GIF or WebP into one sprite sheet. flixel plays every frame for as long as the others, so
	 * frames are repeated on a shared time step to keep each one's own delay.
	 */
	static function loadAnimatedIcon(file:String, type:lime.graphics.AnimationDecoderType):Null<AnimatedIcon>
	{
		if (!FileSystem.exists(file))
			return null;

		final bytes:Null<haxe.io.Bytes> = File.getBytes(file);
		final decoder:Null<lime.graphics.AnimationDecoder> = bytes != null ? lime.graphics.AnimationDecoder.fromBytes(bytes, type) : null;
		if (decoder == null)
			return null;

		final images:Array<lime.graphics.Image> = [];
		final durations:Array<Int> = [];
		while (decoder.getStatus() == OK && images.length < MAX_ICON_FRAMES)
		{
			final frame:Null<lime.graphics.AnimationDecoderFrame> = decoder.getFrame();
			if (frame == null || frame.buffer == null || frame.buffer.width <= 0 || frame.buffer.height <= 0)
				break;

			images.push(new lime.graphics.Image(frame.buffer));
			// Browsers play delays this short as 100ms too
			durations.push(frame.duration > 10 ? frame.duration : 100);
		}
		if (images.length == 0)
			return null;

		final width:Int = images[0].width;
		final height:Int = images[0].height;
		if (width > MAX_ICON_SHEET_SIZE || height > MAX_ICON_SHEET_SIZE)
			return null;

		final columns:Int = Std.int(Math.min(images.length, Math.floor(MAX_ICON_SHEET_SIZE / width)));
		final maxRows:Int = Math.floor(MAX_ICON_SHEET_SIZE / height);
		final frameCount:Int = Std.int(Math.min(images.length, columns * maxRows));
		final rows:Int = Math.ceil(frameCount / columns);

		final sheet:lime.graphics.Image = new lime.graphics.Image(null, 0, 0, columns * width, rows * height, 0x00000000);
		final source:lime.math.Rectangle = new lime.math.Rectangle(0, 0, width, height);
		final destination:lime.math.Vector2 = new lime.math.Vector2();
		for (i in 0...frameCount)
		{
			destination.setTo((i % columns) * width, Math.floor(i / columns) * height);
			sheet.copyPixels(images[i], source, destination);
		}

		var step:Int = durations[0];
		for (i in 1...frameCount)
			step = gcd(step, durations[i]);
		step = Std.int(Math.max(step, 10));

		final frames:Array<Int> = [];
		for (i in 0...frameCount)
			for (_ in 0...Std.int(Math.max(1, Math.round(durations[i] / step))))
				frames.push(i);

		final graphic:FlxGraphic = FlxGraphic.fromBitmapData(openfl.display.BitmapData.fromImage(sheet), false, file);
		return {
			graphic: graphic,
			width: width,
			height: height,
			frameCount: frameCount,
			frames: frames,
			frameRate: 1000 / step
		};
	}

	static function gcd(a:Int, b:Int):Int
	{
		while (b != 0)
		{
			final t:Int = b;
			b = a % b;
			a = t;
		}
		return a;
	}
}

typedef AnimatedIcon =
{
	var graphic:FlxGraphic;
	var width:Int;
	var height:Int;
	var frameCount:Int;
	var frames:Array<Int>;
	var frameRate:Float;
}

class MenuButton extends FlxSpriteGroup
{
	public var bg:FlxSprite;
	public var textOn:Alphabet;
	public var textOff:Alphabet;
	public var icon:FlxSprite;
	public var onClick:Void->Void = null;
	public var enabled(default, set):Bool = true;

	public function new(x:Float, y:Float, width:Int, height:Int, ?text:String = null, ?img:FlxGraphic = null, onClick:Void->Void = null, animWidth:Int = 0,
			animHeight:Int = 0)
	{
		super(x, y);

		bg = FlxSpriteUtil.drawRoundRect(new FlxSprite().makeGraphic(width, height, FlxColor.TRANSPARENT), 0, 0, width, height, 15, 15, FlxColor.WHITE);
		bg.color = FlxColor.BLACK;
		add(bg);

		if (text != null)
		{
			textOn = new Alphabet(0, 0, "", false);
			textOn.setScale(0.6);
			textOn.text = text;
			textOn.alpha = 0.6;
			textOn.visible = false;
			centerOnBg(textOn);
			textOn.y -= 30;
			add(textOn);

			textOff = new Alphabet(0, 0, "", true);
			textOff.setScale(0.52);
			textOff.text = text;
			textOff.alpha = 0.6;
			centerOnBg(textOff);
			add(textOff);
		}
		else if (img != null)
		{
			icon = new FlxSprite();
			if (animWidth > 0 || animHeight > 0)
				icon.loadGraphic(img, true, animWidth, animHeight);
			else
				icon.loadGraphic(img);
			centerOnBg(icon);
			add(icon);
		}

		this.onClick = onClick;
		setButtonVisibility(false);
	}

	public var focusChangeCallback:Bool->Void = null;
	public var onFocus(default, set):Bool = false;
	public var ignoreCheck:Bool = false;

	private var _needACheck:Bool = false;
	// set when the button gets enabled, so the click that enabled it can't also press it
	private var _skipClick:Bool = false;

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (!enabled)
		{
			onFocus = false;
			return;
		}

		if (Controls.instance.mobileC)
		{
			if (!ignoreCheck)
				onFocus = TouchUtil.overlaps(this);

			if (onFocus && TouchUtil.justReleased)
				onFocus = false;

			if (onFocus && onClick != null && TouchUtil.justPressed && !_skipClick)
				onClick();

			if (_needACheck)
			{
				_needACheck = false;
				setButtonVisibility(TouchUtil.overlaps(this));
			}
		}
		else
		{
			if (!ignoreCheck && !Controls.instance.controllerMode && FlxG.mouse.justMoved && FlxG.mouse.visible)
				onFocus = FlxG.mouse.overlaps(this);

			if (onFocus && onClick != null && FlxG.mouse.justPressed && !_skipClick)
				onClick();

			if (_needACheck)
			{
				_needACheck = false;
				if (!Controls.instance.controllerMode)
					setButtonVisibility(FlxG.mouse.overlaps(this));
			}
		}

		_skipClick = false;
	}

	function set_onFocus(newValue:Bool)
	{
		var lastFocus:Bool = onFocus;
		onFocus = newValue;
		if (onFocus != lastFocus && enabled)
			setButtonVisibility(onFocus);
		return newValue;
	}

	function set_enabled(newValue:Bool)
	{
		enabled = newValue;
		setButtonVisibility(false);
		alpha = enabled ? 1 : 0.4;

		_needACheck = enabled;
		_skipClick = enabled;
		return newValue;
	}

	public function setButtonVisibility(focusVal:Bool)
	{
		alpha = 1;
		bg.color = focusVal ? FlxColor.WHITE : FlxColor.BLACK;
		bg.alpha = focusVal ? 0.8 : 0.6;

		var focusAlpha = focusVal ? 1 : 0.6;
		if (textOn != null && textOff != null)
		{
			textOn.alpha = textOff.alpha = focusAlpha;
			textOn.visible = focusVal;
			textOff.visible = !focusVal;
		}
		else if (icon != null)
		{
			icon.alpha = focusAlpha;
			icon.color = focusVal ? FlxColor.BLACK : FlxColor.WHITE;
		}

		if (!enabled)
			alpha = 0.4;
		if (focusChangeCallback != null)
			focusChangeCallback(focusVal);
	}

	public function centerOnBg(spr:FlxSprite)
	{
		spr.x = bg.width / 2 - spr.width / 2;
		spr.y = bg.height / 2 - spr.height / 2;
	}
}
