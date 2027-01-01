package backend;

import flixel.input.keyboard.FlxKey;
import flixel.input.gamepad.FlxGamepad;
import flixel.input.gamepad.FlxGamepadInputID;
import flixel.input.gamepad.FlxGamepadManager;

class InputFormatter
{
	public static function getKeyName(key:FlxKey):String
	{
		switch (key)
		{
			case BACKSPACE:
				return "BckSpc";
			case CONTROL:
				return "Ctrl";
			case ALT:
				return "Alt";
			case CAPSLOCK:
				return "Caps";
			case PAGEUP:
				return "PgUp";
			case PAGEDOWN:
				return "PgDown";
			case ZERO:
				return "0";
			case ONE:
				return "1";
			case TWO:
				return "2";
			case THREE:
				return "3";
			case FOUR:
				return "4";
			case FIVE:
				return "5";
			case SIX:
				return "6";
			case SEVEN:
				return "7";
			case EIGHT:
				return "8";
			case NINE:
				return "9";
			case NUMPADZERO:
				return "#0";
			case NUMPADONE:
				return "#1";
			case NUMPADTWO:
				return "#2";
			case NUMPADTHREE:
				return "#3";
			case NUMPADFOUR:
				return "#4";
			case NUMPADFIVE:
				return "#5";
			case NUMPADSIX:
				return "#6";
			case NUMPADSEVEN:
				return "#7";
			case NUMPADEIGHT:
				return "#8";
			case NUMPADNINE:
				return "#9";
			case NUMPADMULTIPLY:
				return "#*";
			case NUMPADPLUS:
				return "#+";
			case NUMPADMINUS:
				return "#-";
			case NUMPADPERIOD:
				return "#.";
			case SEMICOLON:
				return ";";
			case COMMA:
				return ",";
			case PERIOD:
				return ".";
			// case SLASH:
			//	return "/";
			case GRAVEACCENT:
				return "`";
			case LBRACKET:
				return "[";
			// case BACKSLASH:
			//	return "\\";
			case RBRACKET:
				return "]";
			case QUOTE:
				return "'";
			case PRINTSCREEN:
				return "PrtScrn";
			case NONE:
				return '---';
			default:
				var label:String = Std.string(key);
				if (label.toLowerCase() == 'null')
					return '---';

				// The menu's letters don't have every keyboard's letters
				if (label.length == 1 && !AlphaCharacter.allLetters.exists(label.toLowerCase()))
					return 'Key ${label.charCodeAt(0)}';

				var arr:Array<String> = label.split('_');
				for (i in 0...arr.length)
					arr[i] = CoolUtil.capitalize(arr[i]);
				return arr.join(' ');
		}
	}

	/**
	 * The button or key of whatever was used last.
	 * @param gamepad The gamepad's button, `gamepadBinds` has the ones that can be changed.
	 * @param button The touch button's name.
	 * @param key The key's name.
	 */
	public static function getInputName(gamepad:FlxGamepadInputID, button:String, key:String):String
	{
		if (Funkin.controls.controllerMode)
			return getGamepadName(gamepad).toUpperCase();

		return Funkin.controls.touchShown ? button : key;
	}

	/**
	 * What to do with it: a touch button is touched, everything else is pressed.
	 */
	public static function getPressName():String
		return Funkin.controls.touchShown && !Funkin.controls.controllerMode ? 'Touch' : 'Press';

	/**
	 * What the menus show while they wait for the new key or button of a bind.
	 */
	public static function getBindingText():String
		return 'Hold ${getInputName(B, 'B', 'ESC')} to Cancel\nHold ${getInputName(BACK, 'C', 'Backspace')} to Delete';

	public static function getGamepadName(key:FlxGamepadInputID)
	{
		var gamepad:FlxGamepad = FlxG.gamepads.firstActive;
		var model:FlxGamepadModel = gamepad != null ? gamepad.detectedModel : UNKNOWN;

		switch (key)
		{
			// Analogs
			case LEFT_STICK_DIGITAL_LEFT:
				return "Left";
			case LEFT_STICK_DIGITAL_RIGHT:
				return "Right";
			case LEFT_STICK_DIGITAL_UP:
				return "Up";
			case LEFT_STICK_DIGITAL_DOWN:
				return "Down";
			case LEFT_STICK_CLICK:
				switch (model)
				{
					case PS4 | PS5 | MFI: return "L3";
					case XINPUT | SWITCH_PRO: return "LS";
					default: return "Analog Click";
				}

			case RIGHT_STICK_DIGITAL_LEFT:
				return "C. Left";
			case RIGHT_STICK_DIGITAL_RIGHT:
				return "C. Right";
			case RIGHT_STICK_DIGITAL_UP:
				return "C. Up";
			case RIGHT_STICK_DIGITAL_DOWN:
				return "C. Down";
			case RIGHT_STICK_CLICK:
				switch (model)
				{
					case PS4 | PS5 | MFI: return "R3";
					case XINPUT | SWITCH_PRO: return "RS";
					default: return "C. Click";
				}

			// Directional
			case DPAD_LEFT:
				return "D. Left";
			case DPAD_RIGHT:
				return "D. Right";
			case DPAD_UP:
				return "D. Up";
			case DPAD_DOWN:
				return "D. Down";

			// Top buttons
			case LEFT_SHOULDER:
				switch (model)
				{
					case PS4 | PS5 | MFI: return "L1";
					case XINPUT: return "LB";
					case SWITCH_PRO: return "L";
					case SWITCH_JOYCON_LEFT | SWITCH_JOYCON_RIGHT: return "SL";
					default: return "L. Bumper";
				}
			case RIGHT_SHOULDER:
				switch (model)
				{
					case PS4 | PS5 | MFI: return "R1";
					case XINPUT: return "RB";
					case SWITCH_PRO: return "R";
					case SWITCH_JOYCON_LEFT | SWITCH_JOYCON_RIGHT: return "SR";
					default: return "R. Bumper";
				}
			case LEFT_TRIGGER, LEFT_TRIGGER_BUTTON:
				switch (model)
				{
					case PS4 | PS5 | MFI: return "L2";
					case XINPUT: return "LT";
					case SWITCH_PRO | SWITCH_JOYCON_LEFT: return "ZL";
					default: return "L. Trigger";
				}
			case RIGHT_TRIGGER, RIGHT_TRIGGER_BUTTON:
				switch (model)
				{
					case PS4 | PS5 | MFI: return "R2";
					case XINPUT: return "RT";
					case SWITCH_PRO | SWITCH_JOYCON_RIGHT: return "ZR";
					default: return "R. Trigger";
				}

			// Buttons
			case A:
				switch (model)
				{
					case PS4 | PS5: return "X";
					case XINPUT | MFI | SWITCH_JOYCON_RIGHT: return "A";
					case SWITCH_PRO: return "B";
					default: return "Action Down";
				}
			case B:
				switch (model)
				{
					case PS4 | PS5: return "O";
					case XINPUT | MFI: return "B";
					case SWITCH_PRO: return "A";
					case SWITCH_JOYCON_RIGHT: return "X";
					default: return "Action Right";
				}
			case X:
				switch (model)
				{
					case PS4 | PS5: return "□";
					case XINPUT | MFI: return "X";
					case SWITCH_PRO: return "Y";
					case SWITCH_JOYCON_RIGHT: return "B";
					default: return "Action Left";
				}
			case Y:
				switch (model)
				{
					case PS4 | PS5: return "△";
					case XINPUT | MFI | SWITCH_JOYCON_RIGHT: return "Y";
					case SWITCH_PRO: return "X";
					default: return "Action Up";
				}

			case BACK:
				switch (model)
				{
					case PS4: return "Share";
					case PS5: return "Create";
					case XINPUT: return "Back";
					case SWITCH_PRO: return "-";
					default: return "Select";
				}
			case START:
				switch (model)
				{
					case PS4 | PS5: return "Options";
					case SWITCH_PRO | SWITCH_JOYCON_RIGHT: return "+";
					case SWITCH_JOYCON_LEFT: return "-";
					default: return "Start";
				}

			case NONE:
				return '---';

			default:
				var label:String = Std.string(key);
				if (label.toLowerCase() == 'null')
					return '---';

				var arr:Array<String> = label.split('_');
				for (i in 0...arr.length)
					arr[i] = CoolUtil.capitalize(arr[i]);
				return arr.join(' ');
		}
	}
}
