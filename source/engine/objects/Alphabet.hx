package objects;

import flixel.graphics.frames.FlxAtlasFrames;

enum Alignment
{
	LEFT;
	CENTERED;
	RIGHT;
}

class Alphabet extends FlxSpriteGroup
{
	public var text(default, set):String;

	public var bold:Bool = false;
	public var letters:Array<AlphaCharacter> = [];

	public var isMenuItem:Bool = false;
	public var targetY:Int = 0;
	public var changeX:Bool = true;
	public var changeY:Bool = true;

	public var alignment(default, set):Alignment = LEFT;
	public var scaleX(default, set):Float = 1;
	public var scaleY(default, set):Float = 1;
	public var rows:Int = 0;

	public var distancePerItem:FlxPoint = FlxPoint.get(20, 120);
	public var startPosition:FlxPoint = FlxPoint.get(0, 0); // for the calculations

	public function new(x:Float, y:Float, text:String = "", ?bold:Bool = true)
	{
		super(x, y);

		this.startPosition.x = x;
		this.startPosition.y = y;
		this.bold = bold;
		this.text = text;

		moves = false;
		immovable = true;
	}

	public function setAlignmentFromString(align:String)
	{
		switch (align.toLowerCase().trim())
		{
			case 'right':
				alignment = RIGHT;
			case 'center' | 'centered':
				alignment = CENTERED;
			default:
				alignment = LEFT;
		}
	}

	private function set_alignment(align:Alignment)
	{
		alignment = align;
		updateAlignment();
		return align;
	}

	private function updateAlignment()
	{
		for (letter in letters)
		{
			var newOffset:Float = 0;
			switch (alignment)
			{
				case CENTERED:
					newOffset = letter.rowWidth / 2;
				case RIGHT:
					newOffset = letter.rowWidth;
				default:
					newOffset = 0;
			}

			letter.offset.x -= letter.alignOffset;
			letter.alignOffset = newOffset * scale.x;
			letter.offset.x += letter.alignOffset;
		}
	}

	private function set_text(newText:String)
	{
		newText = newText.replace('\\n', '\n');
		clearLetters();
		createLetters(newText);
		updateAlignment();
		this.text = newText;
		return newText;
	}

	public function clearLetters()
	{
		var i:Int = letters.length;
		while (i > 0)
		{
			--i;
			var letter:AlphaCharacter = letters[i];
			if (letter != null)
			{
				letter.kill();
				letters.remove(letter);
				remove(letter);
			}
		}
		letters = [];
		rows = 0;
	}

	public function setScale(newX:Float, newY:Null<Float> = null)
	{
		var lastX:Float = scale.x;
		var lastY:Float = scale.y;
		if (newY == null)
			newY = newX;
		@:bypassAccessor
		scaleX = newX;
		@:bypassAccessor
		scaleY = newY;

		scale.x = newX;
		scale.y = newY;
		softReloadLetters(newX / lastX, newY / lastY);
	}

	private function set_scaleX(value:Float)
	{
		if (value == scaleX)
			return value;

		var ratio:Float = value / scale.x;
		scale.x = value;
		scaleX = value;
		softReloadLetters(ratio, 1);
		return value;
	}

	private function set_scaleY(value:Float)
	{
		if (value == scaleY)
			return value;

		var ratio:Float = value / scale.y;
		scale.y = value;
		scaleY = value;
		softReloadLetters(1, ratio);
		return value;
	}

	public function softReloadLetters(ratioX:Float = 1, ratioY:Null<Float> = null)
	{
		if (ratioY == null)
			ratioY = ratioX;

		for (letter in letters)
		{
			if (letter != null)
			{
				letter.setupAlphaCharacter((letter.x - x) * ratioX + x, (letter.y - y) * ratioY + y);
			}
		}
	}

	override function update(elapsed:Float)
	{
		if (isMenuItem)
		{
			var lerpVal:Float = Math.exp(-elapsed * 9.6);
			if (changeX)
				x = FlxMath.lerp((targetY * distancePerItem.x) + startPosition.x, x, lerpVal);
			if (changeY)
				y = FlxMath.lerp((targetY * 1.3 * distancePerItem.y) + startPosition.y, y, lerpVal);
		}
		super.update(elapsed);
	}

	public function snapToPosition()
	{
		if (isMenuItem)
		{
			if (changeX)
				x = (targetY * distancePerItem.x) + startPosition.x;
			if (changeY)
				y = (targetY * 1.3 * distancePerItem.y) + startPosition.y;
		}
	}

	private static var Y_PER_ROW:Float = 85;

	private function createLetters(newText:String)
	{
		var consecutiveSpaces:Int = 0;

		var xPos:Float = 0;
		var rowData:Array<Float> = [];
		rows = 0;
		for (character in newText.split(''))
		{
			if (character != '\n')
			{
				var spaceChar:Bool = (character == " " || (bold && character == "_"));
				if (spaceChar)
					consecutiveSpaces++;

				var isAlphabet:Bool = AlphaCharacter.isTypeAlphabet(character.toLowerCase());
				if (AlphaCharacter.allLetters.exists(character.toLowerCase()) && (!bold || !spaceChar))
				{
					if (consecutiveSpaces > 0)
					{
						xPos += 28 * consecutiveSpaces * scaleX;
						rowData[rows] = xPos;
						if (!bold && xPos >= FlxG.width * 0.65)
						{
							xPos = 0;
							rows++;
						}
					}
					consecutiveSpaces = 0;

					var letter:AlphaCharacter = cast recycle(AlphaCharacter, true);
					letter.scale.x = scaleX;
					letter.scale.y = scaleY;
					letter.rowWidth = 0;

					letter.setupAlphaCharacter(xPos, rows * Y_PER_ROW * scale.y, character, bold);
					@:privateAccess letter.parent = this;

					letter.row = rows;
					var off:Float = 0;
					if (!bold)
						off = 2;
					xPos += letter.width + (letter.letterOffset[0] + off) * scale.x;
					rowData[rows] = xPos;

					add(letter);
					letters.push(letter);
				}
			}
			else
			{
				xPos = 0;
				rows++;
			}
		}

		for (letter in letters)
		{
			letter.rowWidth = rowData[letter.row];
		}

		if (letters.length > 0)
			rows++;
	}

	override function destroy()
	{
		distancePerItem.put();
		startPosition.put();
		letters = FlxDestroyUtil.destroyArray(letters);
		active = false;
		super.destroy();
	}
}

/* ALPHABET LETTERS, SYMBOLS AND NUMBERS */
typedef Letter =
{
	?anim:Null<String>,
	?offsets:Array<Float>,
	?offsetsBold:Array<Float>
}

class AlphaCharacter extends FlxAnimate
{
	public var image(default, set):String;

	public static var allLetters:Map<String, Null<Letter>> = [
		// alphabet
		'a' => null,
		'b' => null,
		'c' => null,
		'd' => null,
		'e' => null,
		'f' => null,
		'g' => null,
		'h' => null,
		'i' => null,
		'j' => null,
		'k' => null,
		'l' => null,
		'm' => null,
		'n' => null,
		'o' => null,
		'p' => null,
		'q' => null,
		'r' => null,
		's' => null,
		't' => null,
		'u' => null,
		'v' => null,
		'w' => null,
		'x' => null,
		'y' => null,
		'z' => null,
		// additional alphabet
		'á' => null,
		'é' => null,
		'í' => null,
		'ó' => null,
		'ú' => null,
		'à' => null,
		'è' => null,
		'ì' => null,
		'ò' => null,
		'ù' => null,
		'â' => null,
		'ê' => null,
		'î' => null,
		'ô' => null,
		'û' => null,
		'ã' => null,
		'ë' => null,
		'ï' => null,
		'õ' => null,
		'ü' => null,
		'ä' => null,
		'ö' => null,
		'å' => null,
		'ø' => null,
		'æ' => null,
		'ñ' => null,
		'ç' => {
			offsetsBold: [0, -11]
		},
		'š' => null,
		'ž' => null,
		'ý' => null,
		'ÿ' => null,
		'ß' => null,
		'ā' => null,
		'ă' => null,
		'ą' => {offsets: [0, -9], offsetsBold: [0, -12]},
		'ć' => null,
		'ĉ' => null,
		'ċ' => null,
		'č' => null,
		'ď' => null,
		'đ' => null,
		'ē' => null,
		'ĕ' => null,
		'ė' => null,
		'ę' => {offsets: [0, -9], offsetsBold: [0, -12]},
		'ě' => null,
		'ĝ' => null,
		'ğ' => null,
		'ġ' => null,
		'ģ' => {offsetsBold: [0, -26]},
		'ĥ' => null,
		'ħ' => null,
		'ĩ' => null,
		'ī' => null,
		'ĭ' => null,
		'į' => {offsets: [0, -9], offsetsBold: [0, -13]},
		'ı' => null,
		'ĵ' => null,
		'ķ' => {offsets: [0, -18], offsetsBold: [0, -26]},
		'ĺ' => null,
		'ļ' => {offsets: [0, -18], offsetsBold: [0, -26]},
		'ľ' => null,
		'ł' => null,
		'ń' => null,
		'ņ' => {offsets: [0, -18], offsetsBold: [0, -26]},
		'ň' => null,
		'ŋ' => {offsets: [0, -3], offsetsBold: [0, -18]},
		'ō' => null,
		'ŏ' => null,
		'ő' => null,
		'œ' => null,
		'ŕ' => null,
		'ŗ' => {offsets: [0, -18], offsetsBold: [0, -26]},
		'ř' => null,
		'ś' => null,
		'ŝ' => null,
		'ş' => {offsets: [0, -11], offsetsBold: [0, -13]},
		'ţ' => {offsets: [0, -10], offsetsBold: [0, -14]},
		'ť' => null,
		'ŧ' => null,
		'ũ' => null,
		'ū' => null,
		'ŭ' => null,
		'ů' => null,
		'ű' => null,
		'ų' => {offsets: [0, -9], offsetsBold: [0, -14]},
		'ŵ' => null,
		'ŷ' => null,
		'ź' => null,
		'ż' => null,
		'ș' => {offsets: [0, -18], offsetsBold: [0, -26]},
		'ț' => {offsets: [0, -18], offsetsBold: [0, -26]},
		'ẁ' => null,
		'ẃ' => null,
		'ẅ' => null,
		'ỳ' => null,
		'ẽ' => null,
		'ð' => null,
		'þ' => {offsets: [0, -12]},
		'ə' => null,
		'б' => null,
		'в' => null,
		'г' => null,
		'ґ' => null,
		'д' => {offsetsBold: [0, -3]},
		'ђ' => {offsets: [0, -3], offsetsBold: [0, -5]},
		'ж' => null,
		'з' => null,
		'и' => null,
		'й' => null,
		'к' => null,
		'л' => null,
		'љ' => null,
		'м' => null,
		'н' => null,
		'њ' => null,
		'п' => null,
		'т' => null,
		'ћ' => null,
		'ў' => null,
		'ф' => {offsets: [0, -11]},
		'ц' => {offsets: [0, -7], offsetsBold: [0, -4]},
		'ч' => null,
		'џ' => {offsets: [0, -9], offsetsBold: [0, -6]},
		'ш' => null,
		'щ' => {offsets: [0, -7], offsetsBold: [0, -5]},
		'ъ' => null,
		'ы' => null,
		'ь' => null,
		'э' => null,
		'ю' => null,
		'я' => null,
		'є' => null,
		'ѓ' => null,
		'ќ' => null,
		'у' => null,
		'а' => {anim: 'a'},
		'е' => {anim: 'e'},
		'о' => {anim: 'o'},
		'р' => {anim: 'p'},
		'с' => {anim: 'c'},
		'х' => {anim: 'x'},
		'і' => {anim: 'i'},
		'ј' => {anim: 'j'},
		'ѕ' => {anim: 's'},
		'ё' => {anim: 'ë'},
		'ї' => {anim: 'ï'},
		// capitals that sit on the line in another way, or have another lowercase letter
		'Ģ' => {offsets: [0, -18], offsetsBold: [0, -26]},
		'Ę' => {offsets: [0, -11], offsetsBold: [0, -12]},
		'İ' => {anim: 'İ'},
		'Ŋ' => {offsets: [0, -9], offsetsBold: [0, -18]},
		'Þ' => null,
		'Д' => {offsets: [0, -5], offsetsBold: [0, -3]},
		'Ђ' => {offsets: [0, -5], offsetsBold: [0, -5]},
		'Ф' => null,
		'Ц' => {offsets: [0, -11], offsetsBold: [0, -4]},
		'Џ' => {offsets: [0, -12], offsetsBold: [0, -6]},
		'Щ' => {offsets: [0, -4], offsetsBold: [0, -5]},
		// numbers
		'0' => null,
		'1' => null,
		'2' => null,
		'3' => null,
		'4' => null,
		'5' => null,
		'6' => null,
		'7' => null,
		'8' => null,
		'9' => null,
		// symbols
		'&' => {offsetsBold: [0, 2]},
		'(' => {offsetsBold: [0, 0]},
		')' => {offsetsBold: [0, 0]},
		'[' => null,
		']' => {offsets: [0, -1]},
		'*' => {offsets: [0, 28], offsetsBold: [0, 40]},
		'+' => {offsets: [0, 7], offsetsBold: [0, 12]},
		'-' => {offsets: [0, 16], offsetsBold: [0, 16]},
		'<' => {offsetsBold: [0, -2]},
		'>' => {offsetsBold: [0, -2]},
		'\'' => {anim: 'apostrophe', offsets: [0, 32], offsetsBold: [0, 40]},
		'"' => {anim: 'quote', offsets: [0, 32], offsetsBold: [0, 40]},
		'!' => {anim: 'exclamation'},
		'?' => {anim: 'question'}, // also used for "unknown"
		'.' => {anim: 'period'},
		'❝' => {anim: 'start quote', offsets: [0, 24], offsetsBold: [0, 40]},
		'❞' => {anim: 'end quote', offsets: [0, 24], offsetsBold: [0, 40]},
		'_' => null,
		'#' => null,
		'$' => null,
		'%' => null,
		':' => {offsets: [0, 2], offsetsBold: [0, 8]},
		';' => {offsets: [0, -2], offsetsBold: [0, 4]},
		'@' => null,
		'^' => {offsets: [0, 28], offsetsBold: [0, 38]},
		',' => {anim: 'comma', offsets: [0, -6], offsetsBold: [0, -4]},
		'\\' => {anim: 'back slash', offsets: [0, 0]},
		'/' => {anim: 'forward slash', offsets: [0, 0]},
		'|' => null,
		'=' => {offsets: [0, 10], offsetsBold: [0, 10]},
		'`' => {offsets: [0, 32], offsetsBold: [0, 40]},
		'~' => {offsets: [0, 16], offsetsBold: [0, 20]},
		// additional symbols
		'¡' => {anim: 'inverted exclamation', offsets: [0, -20], offsetsBold: [0, -20]},
		'¿' => {anim: 'inverted question', offsets: [0, -20], offsetsBold: [0, -20]},
		'{' => null,
		'}' => null,
		'•' => {anim: 'bullet', offsets: [0, 18], offsetsBold: [0, 20]},
		// controller buttons
		'□' => {anim: 'square', offsets: [0, -5]},
		'△' => {anim: 'triangle', offsets: [0, -5]}
	];

	var parent:Alphabet;

	public var alignOffset:Float = 0; // Don't change this
	public var letterOffset:Array<Float> = [0, 0];

	public var row:Int = 0;
	public var rowWidth:Float = 0;
	public var character:String = '?';

	public function new()
	{
		super(x, y);
		image = 'alphabet';
		antialiasing = ClientPrefs.data.antialiasing;

		moves = false;
		immovable = true;
	}

	public var curLetter:Letter = null;

	public function setupAlphaCharacter(x:Float, y:Float, ?character:String = null, ?bold:Null<Bool> = null)
	{
		this.x = x;
		this.y = y;

		if (parent != null)
		{
			if (bold == null)
				bold = parent.bold;
			this.scale.x = parent.scaleX;
			this.scale.y = parent.scaleY;
		}

		if (character != null)
		{
			this.character = character;
			curLetter = null;
			var lowercase:String = this.character.toLowerCase();
			if (allLetters.exists(this.character))
				curLetter = allLetters.get(this.character);
			else if (allLetters.exists(lowercase))
				curLetter = allLetters.get(lowercase);
			else
				curLetter = allLetters.get('?');

			var suffix:String = '';
			if (!bold)
			{
				if (isTypeAlphabet(lowercase))
				{
					if (lowercase != this.character)
						suffix = ' uppercase';
					else
						suffix = ' lowercase';
				}
				else
					suffix = ' normal';
			}
			else
				suffix = ' bold';

			var alphaAnim:String = lowercase;
			if (curLetter != null && curLetter.anim != null)
				alphaAnim = curLetter.anim;

			var anim:String = alphaAnim + suffix;
			addAnim(anim);
			animation.play(anim, true);
			if (animation.curAnim == null)
			{
				if (suffix != ' bold')
					suffix = ' normal';
				anim = 'question' + suffix;
				addAnim(anim);
				animation.play(anim, true);
			}
		}
		updateHitbox();
	}

	public static function isTypeAlphabet(c:String) // thanks kade
	{
		var ascii = StringTools.fastCodeAt(c, 0);
		return (ascii >= 65 && ascii <= 90) || (ascii >= 97 && ascii <= 122) || (ascii >= 192 && ascii <= 214) || (ascii >= 216 && ascii <= 246)
			|| (ascii >= 248 && ascii <= 591) || (ascii >= 1024 && ascii <= 1279);
	}

	/** The letters of `name`, from the image of a mod if one has it. */
	public static function getFrames(name:String):FlxAtlasFrames
	{
		#if FEATURE_MODS
		if (FileSystem.exists(Paths.modsImages(name)) || FileSystem.exists(Paths.modsXml(name)))
			return Paths.getSparrowAtlas(name);
		#end

		return Paths.isTextureAtlas(name) ? Paths.getTextureAtlas(name) : Paths.getSparrowAtlas(name);
	}

	function addAnim(name:String):Void
	{
		if (library != null)
			anim.addBySymbol(name, name, 24);
		else
			animation.addByPrefix(name, name, 24);
	}

	private function set_image(name:String)
	{
		if (frames == null) // first setup
		{
			image = name;
			frames = getFrames(name);
			return name;
		}

		var lastAnim:String = null;
		if (animation != null)
		{
			lastAnim = animation.name;
		}
		image = name;
		frames = getFrames(name);
		this.scale.x = parent.scaleX;
		this.scale.y = parent.scaleY;
		alignOffset = 0;

		if (lastAnim != null)
		{
			addAnim(lastAnim);
			animation.play(lastAnim, true);

			updateHitbox();
		}
		return name;
	}

	public function updateLetterOffset()
	{
		if (animation.curAnim == null)
		{
			trace(character);
			return;
		}

		var add:Float = 110;
		if (animation.curAnim.name.endsWith('bold'))
		{
			if (curLetter != null && curLetter.offsetsBold != null)
			{
				letterOffset[0] = curLetter.offsetsBold[0];
				letterOffset[1] = curLetter.offsetsBold[1];
			}
			add = 70;
		}
		else
		{
			if (curLetter != null && curLetter.offsets != null)
			{
				letterOffset[0] = curLetter.offsets[0];
				letterOffset[1] = curLetter.offsets[1];
			}
		}
		add *= scale.y;
		offset.x += letterOffset[0] * scale.x;
		offset.y += letterOffset[1] * scale.y - (add - height);
	}

	override public function updateHitbox()
	{
		super.updateHitbox();
		updateLetterOffset();
	}

	override function destroy()
	{
		active = false;
		super.destroy();
	}
}
