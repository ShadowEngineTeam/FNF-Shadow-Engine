package hscript;

class Interp
{
	public function new() {}

	public var customClasses:Map<String, CustomClassHandler>;
	public var variables:Map<String, Dynamic>;
	public var publicVariables:Map<String, Dynamic>;
	public var staticVariables:Map<String, Dynamic>;

	public function varExists(name:String):Bool { return false; }

	public function setVar(name:String, v:Dynamic):Void {}

	public function execute(expr:Expr):Dynamic { return null; }

	public function resolve(id:String, doException:Bool = true, allowProperty:Bool = true):Dynamic { return null; }

	private function get(o:Dynamic, f:String):Dynamic { return null; }

	private function set(o:Dynamic, f:String, v:Dynamic):Dynamic { return null; }
}
