package backend;

class PixelDialogue
{
	public static function readConversation(song:String, name:String, erect:Bool):Null<Dynamic>
	{
		final folder:String = Paths.formatToSongPath(song);
		final names:Array<String> = erect ? [name + '-erect', name] : [name];
		for (file in names)
		{
			final base:String = 'data/$folder/$file';
			var path:String = Paths.getPath(base + '.json', TEXT, null, true);
			if (!ClientPrefs.data.naughtyness)
			{
				final censored:String = Paths.getPath(base + '-censored.json', TEXT, null, true);
				if (FileSystem.exists(censored))
					path = censored;
			}
			final data:Null<Dynamic> = readJson(path);
			if (data != null && data.dialogue is Array && data.dialogue.length > 0
				&& data.dialogue[0]?.speaker is String && data.dialogue[0]?.box is String)
				return data;
		}
		return null;
	}

	public static function readGraphic(name:String, box:Bool = false):Null<Dynamic>
	{
		final folder:String = box ? 'images/dialogueCharacter/box' : 'images/dialogueCharacter';
		return readJson(Paths.getPath('$folder/$name.json', TEXT, null, true));
	}

	static function readJson(path:String):Null<Dynamic>
	{
		if (!FileSystem.exists(path))
			return null;
		try
		{
			final text:Null<String> = File.getContent(path);
			return text == null ? null : Json.parse(text, path);
		}
		catch (error:haxe.Exception)
		{
			trace('Could not read dialogue data from $path: ${error.message}');
			return null;
		}
	}
}
