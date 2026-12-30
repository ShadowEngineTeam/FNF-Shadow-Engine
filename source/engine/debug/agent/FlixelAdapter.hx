package debug.agent;

#if lime_agent_active
import flixel.FlxBasic;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.group.FlxSpriteGroup.FlxTypedSpriteGroup;
import flixel.math.FlxRect;
import flixel.sound.FlxSound;
import haxe.io.Path;
import limeagent.Adapter;
import limeagent.adapters.OpenFLAdapter;
import objects.Alphabet;

/** Adds the Flixel scene and sounds to lime-agent, which by itself only sees the OpenFL display list. **/
@:access(flixel.sound.FlxSound._source)
class FlixelAdapter extends OpenFLAdapter
{
	public function new():Void
	{
		super('flixel');
	}

	// The built-in OpenFL adapter already forwards uncaught errors
	override public function install():Void {}

	override public function handles(target:lime.ui.Window):Bool
	{
		return target == lime.app.Application.current.window;
	}

	override public function active():Bool
	{
		return FlxG.game != null && FlxG.state != null;
	}

	override public function tree(options:TreeOptions):Null<Array<TreeNode>>
	{
		final nodes:Array<TreeNode> = [];
		var state:Null<FlxState> = FlxG.state;
		// A substate draws over its parent and is not one of its members
		while (state != null && !options.full())
		{
			final children:Array<TreeNode> = [];
			for (member in state.members)
				addBasic(member, children, options, 1);
			options.count++;
			nodes.push({kind: Adapter.shortKind(state), x: 0, y: 0, width: FlxG.stage.stageWidth, height: FlxG.stage.stageHeight, children: children});
			state = state.subState;
		}
		return nodes.concat(super.tree(options) ?? []);
	}

	override public function audio():Null<Array<AudioTrack>>
	{
		final tracks:Array<AudioTrack> = [];
		final play:Null<states.PlayState> = states.PlayState.instance;
		function add(sound:Null<FlxSound>, name:Null<String>, group:String):Void
		{
			if (sound != null && sound._source != null)
				tracks.push({source: sound._source, name: name, group: group, volume: sound.volume});
		}
		add(FlxG.sound.music, play != null ? 'inst' : 'music', 'music');
		if (play != null)
		{
			add(play.vocals, 'vocals', 'music');
			add(play.opponentVocals, 'opponent vocals', 'music');
		}
		for (sound in FlxG.sound.list.members)
			if (sound != null && (play == null || (sound != play.vocals && sound != play.opponentVocals)))
				add(sound, null, 'sfx');
		return tracks;
	}

	function addBasic(basic:Null<FlxBasic>, out:Array<TreeNode>, options:TreeOptions, depth:Int):Void
	{
		if (basic == null || !basic.exists || options.full() || options.tooDeep(depth))
			return;

		final sprite:Null<FlxSprite> = Std.isOfType(basic, FlxSprite) ? cast basic : null;
		final shown:Bool = basic.visible && (sprite == null || sprite.alpha > 0);
		if (!shown && !options.includeHidden)
			return;

		if (Std.isOfType(basic, FlxTypedGroup))
		{
			for (member in (cast basic : FlxTypedGroup<FlxBasic>).members)
				addBasic(member, out, options, depth);
			return;
		}
		if (sprite == null)
			return;

		var node:TreeNode;
		if (Std.isOfType(sprite, Alphabet))
		{
			// One node for the word: a group has no size of its own, and its letters would use up maxNodes
			final letters:Array<TreeNode> = [
				for (letter in (cast sprite : Alphabet).group.members)
					if (letter != null && letter.exists && letter.visible) describeSprite(letter)
			];
			node = around(Adapter.shortKind(sprite), letters);
			node.children = null;
			node.text = Adapter.clip((cast sprite : Alphabet).text);
			final label:Null<String> = Adapter.labelOf(sprite);
			if (label != null)
				node.label = label;
		}
		else if (Std.isOfType(sprite, FlxTypedSpriteGroup))
		{
			final children:Array<TreeNode> = [];
			final label:Null<String> = Adapter.labelOf(sprite);
			final kind:String = Adapter.shortKind(sprite);
			// Plain groups say nothing of their own, their members go to the parent
			final flatten:Bool = label == null && (kind == 'FlxSpriteGroup' || kind == 'FlxTypedSpriteGroup');
			for (member in (cast sprite : FlxTypedSpriteGroup<FlxSprite>).group.members)
				addBasic(member, flatten ? out : children, options, flatten ? depth : depth + 1);
			if (flatten || (children.length == 0 && label == null))
				return;
			node = around(kind, children);
			if (label != null)
				node.label = label;
		}
		else
			node = describeSprite(sprite);

		if (!shown)
			node.hidden = true;
		options.count++;
		out.push(node);
	}

	function describeSprite(sprite:FlxSprite):TreeNode
	{
		final camera:FlxCamera = sprite.getCameras()[0] ?? FlxG.camera;
		final bounds:FlxRect = sprite.getScreenBounds(camera);
		// Camera space to game pixels to the stage. shortcut: camera rotation is ignored, add it if a rotated HUD misclicks
		final scaleX:Float = FlxG.scaleMode.scale.x;
		final scaleY:Float = FlxG.scaleMode.scale.y;
		final node:TreeNode = {
			kind: Adapter.shortKind(sprite),
			x: Math.round(FlxG.game.x + (camera.x + (bounds.x - camera.viewMarginLeft) * camera.zoom) * scaleX),
			y: Math.round(FlxG.game.y + (camera.y + (bounds.y - camera.viewMarginTop) * camera.zoom) * scaleY),
			width: Math.round(bounds.width * camera.zoom * scaleX),
			height: Math.round(bounds.height * camera.zoom * scaleY)
		};
		bounds.put();

		final text:Null<String> = Std.isOfType(sprite, FlxText) ? (cast sprite : FlxText).text : null;
		if (text != null)
			node.text = Adapter.clip(text);
		else if (sprite.graphic != null)
		{
			final key:Null<String> = sprite.graphic.assetsKey ?? sprite.graphic.key;
			if (key != null)
			{
				final animation:Null<String> = sprite.animation?.name;
				node.name = Path.withoutDirectory(key) + (animation != null ? ' ($animation)' : '');
			}
		}

		final label:Null<String> = Adapter.labelOf(sprite);
		if (label != null)
			node.label = label;
		return node;
	}

	static function around(kind:String, children:Array<TreeNode>):TreeNode
	{
		if (children.length == 0)
			return {kind: kind, x: 0, y: 0, width: 0, height: 0};

		var left:Int = children[0].x;
		var top:Int = children[0].y;
		var right:Int = left + children[0].width;
		var bottom:Int = top + children[0].height;
		for (child in children)
		{
			left = child.x < left ? child.x : left;
			top = child.y < top ? child.y : top;
			right = child.x + child.width > right ? child.x + child.width : right;
			bottom = child.y + child.height > bottom ? child.y + child.height : bottom;
		}
		return {kind: kind, x: left, y: top, width: right - left, height: bottom - top, children: children};
	}
}
#end
