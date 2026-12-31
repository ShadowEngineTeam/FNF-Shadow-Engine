package psychlua;

import flixel.FlxCamera;
import flixel.graphics.frames.FlxFilterFrames;
import flixel.graphics.frames.FlxFramesCollection;
import openfl.filters.BlurFilter;
import openfl.filters.ColorMatrixFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.filters.BitmapFilter;
import openfl.filters.ShaderFilter;
import flixel.addons.display.FlxRuntimeShader;

class ShaderFunctions
{
	/** The camera shaders of the song, forgotten once it is left. */
	public static final storedFilters:Map<String, ShaderFilter> = [];

	public static function implement(funk:FunkinLua)
	{
		// shader shit
		funk.addLocalCallback("initLuaShader", function(name:String)
		{
			if (!ClientPrefs.data.shaders)
				return false;

			return funk.initLuaShader(name);
		});

		funk.addLocalCallback("addShaderToCam", function(cam:String, shader:String, ?index:String)
		{
			if (!ClientPrefs.data.shaders)
				return false;

			if (index == null || index.length < 1)
				index = shader;

			if (!funk.runtimeShaders.exists(shader) && !funk.initLuaShader(shader))
			{
				FunkinLua.luaTrace('addShaderToCam: Shader $shader is missing!', false, false, FlxColor.RED);
				return false;
			}

			var arr:Array<String> = funk.runtimeShaders.get(shader);
			var filter = new ShaderFilter(new FlxRuntimeShader(arr[0], arr[1]));
			storedFilters.set(index, filter);
			setFilters(cam, (getFilters(cam) ?? []).concat([filter]));
			return true;
		});

		funk.addLocalCallback("removeCamShader", function(cam:String, shader:String)
		{
			if (!storedFilters.exists(shader))
			{
				FunkinLua.luaTrace('removeCamShader: $shader does not exist!', false, false, FlxColor.YELLOW);
				return false;
			}

			final filters:Array<BitmapFilter> = getFilters(cam);
			if (filters == null)
			{
				FunkinLua.luaTrace('removeCamShader: camera $cam does not have any shaders!', false, false, FlxColor.YELLOW);
				return false;
			}

			final filter:ShaderFilter = storedFilters.get(shader);
			setFilters(cam, filters.filter(other -> other != filter));
			storedFilters.remove(shader);
			return true;
		});

		funk.addLocalCallback("clearCamShaders", function(cam:String) setFilters(cam, []));

		funk.addLocalCallback("setSpriteShader", function(obj:String, shader:String)
		{
			if (!ClientPrefs.data.shaders)
				return false;

			if (!funk.runtimeShaders.exists(shader) && !funk.initLuaShader(shader))
			{
				FunkinLua.luaTrace('setSpriteShader: Shader $shader is missing!', false, false, FlxColor.RED);
				return false;
			}

			var split:Array<String> = obj.split('.');
			var leObj:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				leObj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (leObj != null)
			{
				var arr:Array<String> = funk.runtimeShaders.get(shader);
				leObj.shader = new FlxRuntimeShader(arr[0], arr[1]);
				return true;
			}
			return false;
		});

		// `options` can have color, alpha, blurX, blurY, strength, distance, angle and matrix
		funk.set("addCameraFilter", function(tag:String, camera:String, type:String, ?options:Dynamic):Bool
		{
			final filter:Null<BitmapFilter> = makeFilter(type, options);
			if (filter == null)
				return false;
			removeCameraFilter(tag);
			final target:FlxCamera = LuaUtils.cameraFromString(camera);
			final filters:Array<BitmapFilter> = target.filters != null ? target.filters.copy() : [];
			filters.push(filter);
			target.filters = filters;
			FunkinLua.getCurrentMusicState().variables.set('cameraFilter_$tag', {camera: target, filter: filter});
			return true;
		});
		funk.set("removeCameraFilter", removeCameraFilter);
		funk.set("setSpriteFilter", function(obj:String, type:String, ?options:Dynamic):Bool
		{
			final sprite:FlxSprite = LuaUtils.getObjectDirectly(obj);
			final filter:Null<BitmapFilter> = makeFilter(type, options);
			if (sprite == null || sprite.frames == null || filter == null)
				return false;
			// Room around each frame for what spreads out of it
			final pad:Int = Math.ceil(2 * (Math.max(option(options, 'blurX', 8), option(options, 'blurY', 8)) + option(options, 'distance', 4)));
			FlxFilterFrames.fromFrames(unfiltered(sprite), pad, pad, [filter]).applyToSprite(sprite, true, true);
			return true;
		});
		funk.set("removeSpriteFilter", function(obj:String):Bool
		{
			final sprite:FlxSprite = LuaUtils.getObjectDirectly(obj);
			if (sprite == null || !(sprite.frames is FlxFilterFrames))
				return false;
			sprite.setFrames(unfiltered(sprite), true);
			return true;
		});

		funk.set("removeSpriteShader", function(obj:String)
		{
			var split:Array<String> = obj.split('.');
			var leObj:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				leObj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (leObj != null)
			{
				leObj.shader = null;
				return true;
			}
			return false;
		});

		funk.set("getShaderBool", function(obj:String, prop:String)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("getShaderBool: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return null;
			}
			return shader.getBool(prop);
		});

		funk.set("getShaderBoolArray", function(obj:String, prop:String)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("getShaderBoolArray: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return null;
			}
			return shader.getBoolArray(prop);
		});
		funk.set("getShaderInt", function(obj:String, prop:String)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("getShaderInt: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return null;
			}
			return shader.getInt(prop);
		});
		funk.set("getShaderIntArray", function(obj:String, prop:String)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("getShaderIntArray: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return null;
			}
			return shader.getIntArray(prop);
		});
		funk.set("getShaderFloat", function(obj:String, prop:String)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("getShaderFloat: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return null;
			}
			return shader.getFloat(prop);
		});
		funk.set("getShaderFloatArray", function(obj:String, prop:String)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("getShaderFloatArray: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return null;
			}
			return shader.getFloatArray(prop);
		});

		funk.set("setShaderBool", function(obj:String, prop:String, value:Bool)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("setShaderBool: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return false;
			}
			shader.setBool(prop, value);
			return true;
		});
		funk.set("setShaderBoolArray", function(obj:String, prop:String, values:Dynamic)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("setShaderBoolArray: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return false;
			}
			shader.setBoolArray(prop, values);
			return true;
		});
		funk.set("setShaderInt", function(obj:String, prop:String, value:Int)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("setShaderInt: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return false;
			}
			shader.setInt(prop, value);
			return true;
		});
		funk.set("setShaderIntArray", function(obj:String, prop:String, values:Dynamic)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("setShaderIntArray: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return false;
			}
			shader.setIntArray(prop, values);
			return true;
		});
		funk.set("setShaderFloat", function(obj:String, prop:String, value:Float)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("setShaderFloat: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return false;
			}
			shader.setFloat(prop, value);
			return true;
		});
		funk.set("setShaderFloatArray", function(obj:String, prop:String, values:Dynamic)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("setShaderFloatArray: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return false;
			}

			shader.setFloatArray(prop, values);
			return true;
		});

		funk.set("setShaderSampler2D", function(obj:String, prop:String, bitmapdataPath:String)
		{
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace("setShaderSampler2D: Shader is not FlxRuntimeShader!", false, false, FlxColor.RED);
				return false;
			}

			// trace('bitmapdatapath: $bitmapdataPath');
			var value = Paths.image(bitmapdataPath);
			if (value != null && value.bitmap != null)
			{
				// trace('Found bitmapdata. Width: ${value.bitmap.width} Height: ${value.bitmap.height}');
				shader.setBitmapData(prop, value.bitmap);
				return true;
			}
			return false;
		});
	}

	public static function getShader(obj:String):FlxRuntimeShader
	{
		if (storedFilters.exists(obj))
			return cast(storedFilters[obj].shader, FlxRuntimeShader);

		var split:Array<String> = obj.split('.');
		var target:FlxSprite = null;
		if (split.length > 1)
			target = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
		else
			target = LuaUtils.getObjectDirectly(split[0]);

		if (target == null)
		{
			FunkinLua.luaTrace('Error on getting shader: Object $obj not found', false, false, FlxColor.RED);
			return null;
		}
		return cast(target.shader, FlxRuntimeShader);
	}

	static function getFilters(cam:String):Array<BitmapFilter>
	{
		final target:Dynamic = getCam(cam);
		return target == FlxG.game ? @:privateAccess FlxG.game._filters : (target : FlxCamera).filters;
	}

	static function setFilters(cam:String, filters:Array<BitmapFilter>):Void
	{
		final target:Dynamic = getCam(cam);
		if (target == FlxG.game)
			FlxG.game.setFilters(filters);
		else
			(target : FlxCamera).filters = filters;
	}

	public static function getCam(obj:String):Dynamic
	{
		if (obj.toLowerCase().trim() == "global")
			return FlxG.game;
		return LuaUtils.cameraFromString(obj);
	}
	static function removeCameraFilter(tag:String):Bool
	{
		final variables:Map<String, Dynamic> = FunkinLua.getCurrentMusicState().variables;
		final entry:Null<{camera:FlxCamera, filter:BitmapFilter}> = variables.get('cameraFilter_$tag');
		if (entry == null)
			return false;
		variables.remove('cameraFilter_$tag');
		if (entry.camera.filters != null)
			entry.camera.filters = entry.camera.filters.filter(filter -> filter != entry.filter);
		return true;
	}

	static function unfiltered(sprite:FlxSprite):FlxFramesCollection
	{
		return sprite.frames is FlxFilterFrames ? (cast sprite.frames : FlxFilterFrames).sourceFrames : sprite.frames;
	}

	static function option(options:Dynamic, name:String, fallback:Float):Float
	{
		final value:Null<Float> = options == null ? null : Reflect.field(options, name);
		return value ?? fallback;
	}

	static function makeFilter(type:String, options:Dynamic):Null<BitmapFilter>
	{
		final name:Null<String> = options == null ? null : Reflect.field(options, 'color');
		final color:FlxColor = name == null ? FlxColor.BLACK : CoolUtil.colorFromString(name);
		final alpha:Float = option(options, 'alpha', 1);
		final blurX:Float = option(options, 'blurX', 8);
		final blurY:Float = option(options, 'blurY', 8);
		final strength:Float = option(options, 'strength', 1);
		return switch (type.toLowerCase())
		{
			case 'blur':
				new BlurFilter(blurX, blurY);
			case 'glow':
				new GlowFilter(name == null ? FlxColor.WHITE : color.rgb, alpha, blurX, blurY, strength);
			case 'dropshadow':
				new DropShadowFilter(option(options, 'distance', 4), option(options, 'angle', 45), color.rgb, alpha, blurX, blurY, strength);
			case 'colormatrix':
				final matrix:Null<Array<Float>> = options == null ? null : Reflect.field(options, 'matrix');
				matrix != null && matrix.length == 20 ? new ColorMatrixFilter(matrix) : null;
			default:
				null;
		}
	}
}
