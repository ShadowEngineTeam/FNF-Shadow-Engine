package macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Type;

class Rendering2DCheck
{
	public static function install():Void
	{
		if (!Context.defined("openfl_2d_only") || !Context.defined("lime_2d_only"))
			Context.fatalError("Shadow Engine requires the OpenFL and Lime 2D profiles.", Context.currentPos());

		final sceneModules:Array<String> = [
			"openfl.display.Stage3D", "openfl.display3D.textures.CubeTexture", "openfl.geom.Matrix3D",
			"openfl.geom.Orientation3D", "openfl.geom.PerspectiveProjection", "openfl.geom.Utils3D",
			"openfl.geom.Vector3D", "openfl.utils.PerspectiveMatrix3D", "openfl.utils.AGALMiniAssembler"
		];
		final deviceFields:Array<String> = [
			"createCubeTexture", "setDepthTest", "setProgramConstantsFromMatrix", "__renderStage3D"
		];
		final bgfxFields:Array<String> = [
			"createTexture", "createTexture3D", "createTextureCube", "updateTexture3D", "updateTextureCube",
			"setViewTransform", "setTransform", "allocTransform", "setTransformCached"
		];
		final forbidden:Map<String, Array<String>> = [
			"openfl.display.Stage" => ["stage3Ds"],
			"openfl.display.DisplayObject" => ["z", "rotationX", "rotationY", "rotationZ", "scaleZ"],
			"openfl.display.Graphics" => ["__vertexBufferUVT", "__vertexBufferDataUVT"],
			"openfl.geom.Transform" => ["matrix3D", "perspectiveProjection"],
			"openfl.display3D.Context3D" => deviceFields,
			"openfl.display3D.IContext3D" => deviceFields,
			"openfl.display3D.backends.bgfx.BGFXContext3D" => deviceFields,
			"lime.graphics.bgfx.BGFX" => bgfxFields,
			"lime._internal.backend.native.NativeBGFXRenderContext" => bgfxFields,
			"lime.math.Matrix4" => ["createPerspective"]
		];

		Context.onAfterTyping(function(types:Array<ModuleType>):Void
		{
			for (type in types)
			{
				final declaration:BaseType = switch (type)
				{
					case TClassDecl(ref): ref.get();
					case TEnumDecl(ref): ref.get();
					case TTypeDecl(ref): ref.get();
					case TAbstract(ref): ref.get();
				};
				if (sceneModules.contains(declaration.module) || (declaration.module == "flixel.addons.display.FlxStarField"
					&& declaration.name == "FlxStarField3D"))
					Context.error('3D module ${declaration.module} entered the game.', declaration.pos);

				switch (type)
				{
					case TClassDecl(ref):
						final cls:ClassType = ref.get();
						final names:Null<Array<String>> = forbidden.get(cls.module);
						if (names != null)
						{
							for (field in cls.fields.get().concat(cls.statics.get()))
							{
								if (names.contains(field.name) || (cls.module == "openfl.display.Stage"
									&& field.name == "context3D" && field.isPublic))
									Context.error('3D API ${cls.module}.${field.name} entered the game.', field.pos);
							}
						}
					default:
				}
			}
		});
	}
}
#end
