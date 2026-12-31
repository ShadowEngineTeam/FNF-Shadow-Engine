package psychlua;

import flixel.FlxBasic;
import flixel.effects.particles.FlxEmitter;
import flixel.effects.particles.FlxEmitter.FlxTypedEmitter;
import flixel.graphics.FlxGraphic;
import flixel.ui.FlxBar;
import flixel.util.FlxGradient;
import flixel.util.FlxSpriteUtil;
import backend.scripting.ScriptResult;
import flixel.FlxObject;
import substates.GameOverSubstate;

class LuaSpriteFunctions
{
	private static var game(get, never):backend.IMusicState;

	inline private static function get_game()
		return FunkinLua.getCurrentMusicState();

	public static function implement(funk:FunkinLua)
	{
		funk.set("makeLuaSprite", function(tag:String, ?image:String = null, ?x:Float = 0, ?y:Float = 0)
		{
			tag = tag.replace('.', '');
			LuaUtils.resetSpriteTag(tag);
			var leSprite:ModchartSprite = new ModchartSprite(x, y);
			if (image != null && image.length > 0)
				leSprite.loadGraphic(Paths.image(image));

			game.modchartSprites.set(tag, leSprite);
			leSprite.active = true;
		});

		funk.set("makeAnimatedLuaSprite", function(tag:String, ?image:String = null, ?x:Float = 0, ?y:Float = 0, ?spriteType:String = "auto",
				swfMode:Bool = false, cacheOnLoad:Bool = false)
		{
			tag = tag.replace('.', '');
			LuaUtils.resetSpriteTag(tag);
			var leSprite:ModchartSprite = new ModchartSprite(x, y);
			LuaUtils.loadFrames(leSprite, image, spriteType, {swfMode: swfMode, cacheOnLoad: cacheOnLoad});
			game.modchartSprites.set(tag, leSprite);
		});

		funk.set("makeGraphic", function(obj:String, width:Int = 256, height:Int = 256, color:String = 'FFFFFF')
		{
			var spr:FlxSprite = LuaUtils.getObjectDirectly(obj, false);
			if (spr != null)
				spr.makeGraphic(width, height, CoolUtil.colorFromString(color));
		});

		funk.set("addAnimationByPrefix", function(obj:String, name:String, prefix:String, framerate:Int = 24, loop:Bool = true)
		{
			var obj:Dynamic = LuaUtils.getObjectDirectly(obj, false);
			if (obj != null && obj.animation != null)
			{
				obj.animation.addByPrefix(name, prefix, framerate, loop);
				if (obj.animation.curAnim == null)
				{
					if (obj.playAnim != null)
						obj.playAnim(name, true);
					else
						obj.animation.play(name, true);
				}
				return true;
			}
			return false;
		});

		funk.set("addAnimation", function(obj:String, name:String, frames:Any, framerate:Int = 24, loop:Bool = true)
		{
			var obj:Dynamic = LuaUtils.getObjectDirectly(obj, false);
			if (obj != null && obj.animation != null)
			{
				obj.animation.add(name, LuaUtils.parseIndices(frames), framerate, loop);
				if (obj.animation.curAnim == null)
					obj.animation.play(name, true);
				return true;
			}
			return false;
		});

		funk.set("addAnimationByIndices", function(obj:String, name:String, prefix:String, indices:Any, framerate:Int = 24, loop:Bool = false)
		{
			return LuaUtils.addAnimByIndices(obj, name, prefix, indices, framerate, loop);
		});

		funk.set("playAnim", function(obj:String, name:String, forced:Bool = false, ?reverse:Bool = false, ?startFrame:Int = 0)
		{
			var obj:Dynamic = LuaUtils.getObjectDirectly(obj, false);
			if (obj.playAnim != null)
			{
				obj.playAnim(name, forced, reverse, startFrame);
				return true;
			}
			else
			{
				obj.animation.play(name, forced, reverse, startFrame);
				return true;
			}
			return false;
		});

		funk.set("addOffset", function(obj:String, anim:String, x:Float, y:Float)
		{
			var obj:Dynamic = LuaUtils.getObjectDirectly(obj, false);
			if (obj != null && obj.addOffset != null)
			{
				obj.addOffset(anim, x, y);
				return true;
			}
			return false;
		});

		funk.set("setScrollFactor", function(obj:String, scrollX:Float, scrollY:Float)
		{
			if (game.getLuaObject(obj, false) != null)
			{
				game.getLuaObject(obj, false).scrollFactor.set(scrollX, scrollY);
				return;
			}
			var object:FlxObject = Reflect.getProperty(LuaUtils.getTargetInstance(), obj);
			if (object != null)
				object.scrollFactor.set(scrollX, scrollY);
		});

		// Its other settings are set through `setProperty`, such as `tag.speed.start.min` or `tag.width`
		funk.set("makeLuaEmitter", function(tag:String, x:Float = 0, y:Float = 0, ?image:String, ?quantity:Int = 50, ?color:String = 'FFFFFF')
		{
			final emitter:FlxEmitter = new FlxEmitter(x, y);
			if (image != null && image.length > 0)
				emitter.loadParticles(Paths.image(image), quantity);
			else
				emitter.makeParticles(4, 4, CoolUtil.colorFromString(color), quantity);
			LuaUtils.resetSpriteTag(tag);
			FunkinLua.getCurrentMusicState().variables.set(tag, emitter);
		});
		funk.set("startLuaEmitter", function(tag:String, ?explode:Bool = false, ?frequency:Float = 0.1, ?quantity:Int = 0):Bool
		{
			final emitter:Dynamic = FunkinLua.getCurrentMusicState().variables.get(tag);
			if (!(emitter is FlxTypedEmitter))
				return false;
			(emitter : FlxEmitter).start(explode, frequency, quantity);
			return true;
		});
		funk.set("stopLuaEmitter", function(tag:String):Bool
		{
			final emitter:Dynamic = FunkinLua.getCurrentMusicState().variables.get(tag);
			if (!(emitter is FlxTypedEmitter))
				return false;
			(emitter : FlxEmitter).emitting = false;
			return true;
		});

		funk.set("makeLuaBar", function(tag:String, x:Float = 0, y:Float = 0, width:Int = 100, height:Int = 10, ?emptyColor:String = '000000',
				?fillColor:String = 'FFFFFF', ?direction:String = 'left_to_right', ?min:Float = 0, ?max:Float = 100)
		{
			final bar:FlxBar = new FlxBar(x, y, FlxBarFillDirection.createByName(direction.toUpperCase()), width, height);
			bar.createFilledBar(CoolUtil.colorFromString(emptyColor), CoolUtil.colorFromString(fillColor));
			addBar(tag, bar, min, max);
		});
		funk.set("makeLuaImageBar", function(tag:String, x:Float, y:Float, emptyImage:String, fillImage:String, ?direction:String = 'left_to_right',
				?min:Float = 0, ?max:Float = 100)
		{
			final fill:FlxGraphic = Paths.image(fillImage);
			final bar:FlxBar = new FlxBar(x, y, FlxBarFillDirection.createByName(direction.toUpperCase()), fill.width, fill.height);
			bar.createImageBar(Paths.image(emptyImage), fill);
			addBar(tag, bar, min, max);
		});

		funk.set("makeLuaGradient", function(tag:String, x:Float, y:Float, width:Int, height:Int, colors:Array<String>, ?rotation:Int = 90)
		{
			final sprite:FlxSprite = FlxGradient.createGradientFlxSprite(width, height, [for (color in colors) CoolUtil.colorFromString(color)], 1, rotation);
			sprite.setPosition(x, y);
			LuaUtils.resetSpriteTag(tag);
			FunkinLua.getCurrentMusicState().variables.set(tag, sprite);
		});

		// A transparent sprite of its own graphic, to draw on with the `canvas` functions
		funk.set("makeLuaCanvas", function(tag:String, x:Float = 0, y:Float = 0, width:Int = 100, height:Int = 100)
		{
			final canvas:FlxSprite = new FlxSprite(x, y).makeGraphic(width, height, FlxColor.TRANSPARENT, true);
			canvas.antialiasing = ClientPrefs.data.antialiasing;
			LuaUtils.resetSpriteTag(tag);
			FunkinLua.getCurrentMusicState().variables.set(tag, canvas);
		});
		funk.set("clearCanvas", (tag:String) -> draw(tag, canvas -> FlxSpriteUtil.fill(canvas, FlxColor.TRANSPARENT)));
		funk.set("canvasLine", function(tag:String, x1:Float, y1:Float, x2:Float, y2:Float, ?color:String = 'FFFFFF', ?thickness:Float = 1)
			return draw(tag, canvas -> FlxSpriteUtil.drawLine(canvas, x1, y1, x2, y2, {color: CoolUtil.colorFromString(color), thickness: thickness})));
		funk.set("canvasRect", function(tag:String, x:Float, y:Float, width:Float, height:Float, ?color:String = 'FFFFFF', ?corner:Float = 0,
				?lineColor:String, ?thickness:Float = 0)
			return draw(tag, canvas -> FlxSpriteUtil.drawRoundRect(canvas, x, y, width, height, corner, corner, CoolUtil.colorFromString(color),
				outline(lineColor, thickness))));
		funk.set("canvasCircle", function(tag:String, x:Float, y:Float, radius:Float, ?color:String = 'FFFFFF', ?lineColor:String, ?thickness:Float = 0)
			return draw(tag, canvas -> FlxSpriteUtil.drawCircle(canvas, x, y, radius, CoolUtil.colorFromString(color), outline(lineColor, thickness))));
		funk.set("canvasEllipse", function(tag:String, x:Float, y:Float, width:Float, height:Float, ?color:String = 'FFFFFF', ?lineColor:String,
				?thickness:Float = 0)
			return draw(tag, canvas -> FlxSpriteUtil.drawEllipse(canvas, x, y, width, height, CoolUtil.colorFromString(color), outline(lineColor, thickness))));
		funk.set("canvasTriangle", function(tag:String, x:Float, y:Float, height:Float, ?color:String = 'FFFFFF', ?lineColor:String, ?thickness:Float = 0)
			return draw(tag, canvas -> FlxSpriteUtil.drawTriangle(canvas, x, y, height, CoolUtil.colorFromString(color), outline(lineColor, thickness))));
		// `points` is x1, y1, x2, y2 and so on
		funk.set("canvasPolygon", function(tag:String, points:Array<Float>, ?color:String = 'FFFFFF', ?lineColor:String, ?thickness:Float = 0)
			return draw(tag, canvas -> FlxSpriteUtil.drawPolygon(canvas, LuaUtils.points(points), CoolUtil.colorFromString(color),
				outline(lineColor, thickness))));

		funk.set("addLuaSprite", function(tag:String, front:Bool = false)
		{
			var mySprite:FlxBasic = null;
			if (game.modchartSprites.exists(tag))
				mySprite = cast(game.modchartSprites.get(tag), FlxBasic);
			else if (game.variables.exists(tag))
				mySprite = cast(game.variables.get(tag), FlxBasic);

			if (mySprite == null)
				return false;

			if (front || !(game is PlayState))
				LuaUtils.getTargetInstance().add(mySprite);
			else if (!PlayState.instance.isDead)
				PlayState.instance.insert(PlayState.instance.members.indexOf(LuaUtils.getLowestCharacterGroup()), mySprite);
			else
				GameOverSubstate.instance.insert(GameOverSubstate.instance.members.indexOf(GameOverSubstate.instance.boyfriend), mySprite);
			return true;
		});

		funk.set("setGraphicSize", function(obj:String, x:Int, y:Int = 0, updateHitbox:Bool = true)
		{
			var spr:FlxSprite = resolveSprite(obj);
			if (spr != null)
			{
				spr.setGraphicSize(x, y);
				if (updateHitbox)
					spr.updateHitbox();
				return;
			}
			FunkinLua.luaTrace('setGraphicSize: Couldnt find object: ' + obj, false, false, FlxColor.RED);
		});

		funk.set("scaleObject", function(obj:String, x:Float, y:Float, updateHitbox:Bool = true)
		{
			var spr:FlxSprite = resolveSprite(obj);
			if (spr != null)
			{
				spr.scale.set(x, y);
				if (updateHitbox)
					spr.updateHitbox();
				return;
			}
			FunkinLua.luaTrace('scaleObject: Couldnt find object: ' + obj, false, false, FlxColor.RED);
		});

		funk.set("updateHitbox", function(obj:String)
		{
			var spr:FlxSprite = resolveSprite(obj);
			if (spr != null)
			{
				spr.updateHitbox();
				return;
			}
			FunkinLua.luaTrace('updateHitbox: Couldnt find object: ' + obj, false, false, FlxColor.RED);
		});

		funk.set("updateHitboxFromGroup", function(group:String, index:Int)
		{
			if (Std.isOfType(Reflect.getProperty(LuaUtils.getTargetInstance(), group), FlxTypedGroup))
				Reflect.getProperty(LuaUtils.getTargetInstance(), group).members[index].updateHitbox();
			else
				Reflect.getProperty(LuaUtils.getTargetInstance(), group)[index].updateHitbox();
		});

		funk.set("removeLuaSprite", function(tag:String, destroy:Bool = true)
		{
			if (!game.modchartSprites.exists(tag))
			{
				final object:Dynamic = game.variables.get(tag);
				if (destroy)
					LuaUtils.resetSpriteTag(tag);
				else if (object is FlxSprite || object is FlxTypedEmitter)
					LuaUtils.getTargetInstance().remove(object, true);
				return;
			}

			var pee:ModchartSprite = cast(game.modchartSprites.get(tag), ModchartSprite);
			LuaUtils.getTargetInstance().remove(pee, true);
			if (destroy)
			{
				pee.kill();
				pee.destroy();
				game.modchartSprites.remove(tag);
			}
		});

		funk.set("luaSpriteExists", (tag:String) -> game.modchartSprites.exists(tag));
		funk.set("luaTextExists", (tag:String) -> game.modchartTexts.exists(tag));
		funk.set("luaSoundExists", (tag:String) -> game.modchartSounds.exists(tag));

		funk.set("setObjectCamera", function(obj:String, camera:String = '')
		{
			var spr:FlxBasic = resolveSprite(obj);
			if (spr == null && game.variables.get(obj) is FlxTypedEmitter)
				spr = game.variables.get(obj);
			if (spr != null)
			{
				spr.cameras = [LuaUtils.cameraFromString(camera)];
				return true;
			}
			FunkinLua.luaTrace("setObjectCamera: Object " + obj + " doesn't exist!", false, false, FlxColor.RED);
			return false;
		});

		funk.set("setBlendMode", function(obj:String, blend:String = '')
		{
			var spr = resolveSprite(obj);
			if (spr != null)
			{
				spr.blend = LuaUtils.blendModeFromString(blend);
				return true;
			}
			FunkinLua.luaTrace("setBlendMode: Object " + obj + " doesn't exist!", false, false, FlxColor.RED);
			return false;
		});

		funk.set("screenCenter", function(obj:String, pos:String = 'xy')
		{
			var spr = resolveSprite(obj);
			if (spr != null)
			{
				switch (pos.trim().toLowerCase())
				{
					case 'x':
						spr.screenCenter(X);
					case 'y':
						spr.screenCenter(Y);
					default:
						spr.screenCenter(XY);
				}
				return;
			}
			FunkinLua.luaTrace("screenCenter: Object " + obj + " doesn't exist!", false, false, FlxColor.RED);
		});

		funk.set("objectsOverlap", function(obj1:String, obj2:String)
		{
			var objs = [resolveSprite(obj1), resolveSprite(obj2)];
			if (!objs.contains(null) && FlxG.overlap(objs[0], objs[1]))
				return true;
			return false;
		});

		funk.set("getPixelColor", function(obj:String, x:Int, y:Int)
		{
			var spr = resolveSprite(obj);
			if (spr != null)
				return spr.pixels.getPixel32(x, y);
			return FlxColor.BLACK;
		});

		funk.set("makeLuaCamera", function(tag:String, ?ddt:Bool)
		{
			if (ddt == null)
				ddt = false;
			final old:FlxCamera = game.modchartCameras.get(tag);
			if (old != null && FlxG.cameras.list.contains(old))
				FlxG.cameras.remove(old);

			var camera:FlxCamera = new FlxCamera();
			camera.bgColor.alpha = 0;
			FlxG.cameras.add(camera, ddt);
			game.modchartCameras.set(tag, camera);
		});
	}

	static function addBar(tag:String, bar:FlxBar, min:Float, max:Float):Void
	{
		bar.setRange(min, max);
		bar.value = max;
		LuaUtils.resetSpriteTag(tag);
		FunkinLua.getCurrentMusicState().variables.set(tag, bar);
	}

	static function draw(tag:String, shape:FlxSprite->Void):Bool
	{
		final canvas:FlxSprite = resolveSprite(tag);
		if (canvas == null)
			return false;
		shape(canvas);
		return true;
	}

	static function outline(color:Null<String>, thickness:Float):Null<LineStyle>
	{
		return thickness > 0 ? {color: CoolUtil.colorFromString(color ?? 'FFFFFF'), thickness: thickness} : null;
	}

	static function resolveSprite(obj:String):FlxSprite
	{
		var spr:FlxSprite = cast FunkinLua.getCurrentMusicState().getLuaObject(obj, false);
		if (spr != null)
			return spr;

		var split = obj.split('.');
		spr = LuaUtils.getObjectDirectly(split[0]);
		if (split.length > 1)
			spr = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);

		return spr;
	}
}
