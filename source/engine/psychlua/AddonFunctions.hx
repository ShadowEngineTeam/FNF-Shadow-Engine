package psychlua;

import flixel.addons.display.FlxBackdrop;
import flixel.addons.display.FlxPieDial;
import flixel.addons.display.FlxRadialGauge;
import flixel.addons.display.FlxStarField.FlxStarField2D;
import flixel.addons.display.FlxStarField.FlxStarField3D;
import flixel.addons.effects.FlxSkewedSprite;
import flixel.addons.text.FlxTypeText;
import flixel.util.FlxAxes;
import objects.GhostTrail;
import objects.VisualizerBars;

/** Sprites from flixel-addons and funkin.vis. They are used by their tag like the ones of `makeLuaSprite`. */
class AddonFunctions
{
	public static function implement(funk:FunkinLua)
	{
		funk.set("makeLuaBackdrop", function(tag:String, image:String, ?axes:String = 'xy', ?spacingX:Float = 0, ?spacingY:Float = 0)
		{
			final backdrop:FlxBackdrop = new FlxBackdrop(Paths.image(image), FlxAxes.fromString(axes), spacingX, spacingY);
			backdrop.antialiasing = ClientPrefs.data.antialiasing;
			setObject(tag, backdrop);
		});
		funk.set("setVelocity", function(obj:String, x:Float = 0, y:Float = 0):Bool
		{
			final object:flixel.FlxObject = LuaUtils.getObjectDirectly(obj);
			if (object == null)
				return false;
			object.velocity.set(x, y);
			object.moves = true;
			return true;
		});

		funk.set("makeSkewedLuaSprite", function(tag:String, ?image:String, ?x:Float = 0, ?y:Float = 0, ?skewX:Float = 0, ?skewY:Float = 0)
		{
			final sprite:FlxSkewedSprite = new FlxSkewedSprite(x, y);
			if (image != null && image.length > 0)
				sprite.loadGraphic(Paths.image(image));
			sprite.skew.set(skewX, skewY);
			sprite.antialiasing = ClientPrefs.data.antialiasing;
			setObject(tag, sprite);
		});

		funk.set("makeLuaTrail", function(tag:String, obj:String, ?length:Int = 4, ?delay:Float = 0.1, ?alpha:Float = 0.4, ?difference:Float = 0.05):Bool
		{
			final target:FlxSprite = LuaUtils.getObjectDirectly(obj);
			if (target == null)
			{
				FunkinLua.luaTrace('makeLuaTrail: Couldnt find object: ' + obj, false, false, FlxColor.RED);
				return false;
			}

			final trail:GhostTrail = new GhostTrail(target, length, delay, alpha, difference);
			trail.cameras = target.cameras;
			setObject(tag, trail);

			final state:FlxState = LuaUtils.getTargetInstance();
			final behind:Int = Lambda.findIndex(state.members, member -> isIn(member, target));
			if (behind < 0)
				state.add(trail);
			else
				state.insert(behind, trail);
			return true;
		});

		// Fill them through their `amount`, from 0 to 1
		funk.set("makeLuaPieDial", function(tag:String, x:Float = 0, y:Float = 0, radius:Int = 50, ?color:String = 'FFFFFF', ?clockwise:Bool = true,
				?innerRadius:Int = 0)
		{
			final dial:FlxPieDial = new FlxPieDial(x, y, radius, CoolUtil.colorFromString(color), 36, CIRCLE, clockwise, innerRadius);
			dial.antialiasing = ClientPrefs.data.antialiasing;
			setObject(tag, dial);
		});
		funk.set("makeLuaRadialGauge", function(tag:String, x:Float = 0, y:Float = 0, ?image:String, ?radius:Int = 50, ?color:String = 'FFFFFF',
				?innerRadius:Int = 0)
		{
			final gauge:FlxRadialGauge = new FlxRadialGauge(x, y);
			if (image != null && image.length > 0)
				gauge.loadGraphic(Paths.image(image));
			else
				gauge.makeShapeGraphic(CIRCLE, radius, innerRadius, CoolUtil.colorFromString(color));
			gauge.antialiasing = ClientPrefs.data.antialiasing;
			setObject(tag, gauge);
		});
		funk.set("makeLuaStarField", function(tag:String, x:Int = 0, y:Int = 0, ?width:Int = 0, ?height:Int = 0, ?stars:Int = 300, ?is3D:Bool = false)
		{
			final field:FlxSprite = is3D ? new FlxStarField3D(x, y, width, height, stars) : new FlxStarField2D(x, y, width, height, stars);
			setObject(tag, field);
		});

		funk.set("makeLuaTypeText", function(tag:String, ?text:String = '', ?width:Int = 0, ?x:Float = 0, ?y:Float = 0)
		{
			tag = tag.replace('.', '');
			LuaUtils.resetTextTag(tag);
			final typed:TypeText = new TypeText(x, y, width, text, 16);
			typed.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			typed.cameras = [PlayState.instance?.camHUD ?? FlxG.camera];
			typed.scrollFactor.set();
			typed.borderSize = 2;
			FunkinLua.getCurrentMusicState().modchartTexts.set(tag, typed);
		});
		funk.set("startTypeText", function(tag:String, ?delay:Float = 0.04, ?sound:String):Bool
		{
			final typed:TypeText = getTypeText(tag);
			if (typed == null)
				return false;
			final state:backend.IMusicState = FunkinLua.getCurrentMusicState();
			typed.setSound(sound);
			typed.start(delay, true, false, null, () -> state.callOnLuas('onTypeTextCompleted', [tag]));
			return true;
		});
		funk.set("resetTypeText", function(tag:String, text:String):Bool
		{
			final typed:TypeText = getTypeText(tag);
			typed?.resetText(text);
			return typed != null;
		});
		funk.set("skipTypeText", function(tag:String):Bool
		{
			final typed:TypeText = getTypeText(tag);
			typed?.skip();
			return typed != null;
		});

		funk.set("makeLuaVisualizer", function(tag:String, x:Float, y:Float, width:Float, height:Float, ?bars:Int = 16, ?color:String = 'FFFFFF', ?sound:String)
		{
			final state:backend.IMusicState = FunkinLua.getCurrentMusicState();
			setObject(tag, new VisualizerBars(x, y, width, height, bars, CoolUtil.colorFromString(color), () -> SoundFunctions.getSound(state, sound)));
		});
	}

	static function setObject(tag:String, object:FlxSprite):Void
	{
		LuaUtils.resetSpriteTag(tag);
		FunkinLua.getCurrentMusicState().variables.set(tag, object);
	}

	static function getTypeText(tag:String):TypeText
	{
		final text:FlxText = FunkinLua.getCurrentMusicState().modchartTexts.get(tag);
		return text is TypeText ? cast text : null;
	}

	static function isIn(member:flixel.FlxBasic, object:flixel.FlxBasic):Bool
	{
		if (member == object)
			return true;
		if (member is FlxTypedGroup)
			return (cast member : FlxTypedGroup<flixel.FlxBasic>).members.contains(object);
		return member is FlxTypedSpriteGroup && (cast member : FlxTypedSpriteGroup<FlxSprite>).members.contains(cast object);
	}
}

/** Its sound ends with it. */
private class TypeText extends FlxTypeText
{
	public function setSound(sound:String):Void
	{
		if (sounds != null)
			for (old in sounds)
				old.destroy();
		sounds = sound != null && sound.length > 0 ? [FlxG.sound.load(Paths.sound(sound))] : null;
	}

	override function destroy():Void
	{
		setSound(null);
		super.destroy();
	}
}
