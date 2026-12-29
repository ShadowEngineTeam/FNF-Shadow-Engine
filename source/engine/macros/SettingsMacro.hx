package macros;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;

class SettingsMacro
{
	/** Names settings had in older Psych Engine versions, and what they are now. */
	static final OLD_NAMES:Map<String, String> = ['globalAntialiasing' => 'antialiasing', 'cursing' => 'naughtyness', 'violence' => 'naughtyness'];

	static final settings:Map<String, ComplexType> = [];

	/** For `SaveVariables`: remembers its settings. Asking for its type would need classes that are not ready yet. */
	public static function collect():Array<Field>
	{
		final fields:Array<Field> = Context.getBuildFields();
		for (field in fields)
			switch (field.kind)
			{
				case FVar(type, _) if (type != null): settings.set(field.name, type);
				default:
			}
		return null;
	}

	/** Makes `ClientPrefs.downScroll` the same as `ClientPrefs.data.downScroll` for every setting, as it was before 0.7. */
	public static function build():Array<Field>
	{
		final fields:Array<Field> = Context.getBuildFields();
		// So that it was built
		switch (Context.getType('backend.ClientPrefs.SaveVariables'))
		{
			case TInst(_.get() => type, _): type.fields.get();
			default:
		}
		final names:Map<String, String> = [for (name in settings.keys()) name => name];
		for (old => name in OLD_NAMES)
			names.set(old, name);

		for (name => setting in names)
		{
			if (Lambda.exists(fields, field -> field.name == name))
				continue;
			final type:ComplexType = settings.get(setting);
			final pos:Position = Context.currentPos();
			function add(name:String, access:Array<Access>, kind:FieldType):Void
				fields.push({name: name, access: access, kind: kind, pos: pos, meta: [{name: ':noCompletion', pos: pos}]});
			add(name, [APublic, AStatic], FProp('get', 'set', type));
			add('get_$name', [AStatic], FFun({args: [], ret: type, expr: macro return data.$setting}));
			add('set_$name', [AStatic], FFun({args: [{name: 'value', type: type}], ret: type, expr: macro return data.$setting = value}));
		}
		return fields;
	}
}
#end
