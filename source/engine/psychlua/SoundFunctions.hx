package psychlua;

import flixel.sound.FlxSound;
import backend.audio.SoundEffects;

class SoundFunctions
{
	private static var game(get, never):backend.IMusicState;

	inline private static function get_game()
		return FunkinLua.getCurrentMusicState();

	// Sound functions
	public static function implement(funk:FunkinLua)
	{
		funk.set("playMusic", function(sound:String, volume:Float = 1, loop:Bool = false)
		{
			FlxG.sound.playMusic(Paths.music(sound), volume, loop);
		});
		funk.set("playSound", function(sound:String, volume:Float = 1, ?tag:String = null, ?loop:Bool = false)
		{
			final game:backend.IMusicState = FunkinLua.getCurrentMusicState(); // The same one when it ends
			if (tag != null && tag.length > 0)
			{
				tag = tag.replace('.', '');
				if (game.modchartSounds.exists(tag))
				{
					game.modchartSounds.get(tag).stop();
				}
				game.modchartSounds.set(tag, FlxG.sound.play(Paths.sound(sound), volume, loop, null, true, function()
				{
					if (loop)
						return;
					game.modchartSounds.remove(tag);
					game.callOnLuas('onSoundFinished', [tag]);
				}));
				return;
			}
			FlxG.sound.play(Paths.sound(sound), volume, loop);
		});
		// Shows `data/<key>.srt` with a tagged sound, or with the music. Needs PlayState and subtitles turned on.
		funk.set("assignSubtitles", function(key:String, ?tag:String):Bool
		{
			final subtitles:Null<objects.Subtitles> = PlayState.instance?.subtitles;
			final sound:Null<FlxSound> = tag == null || tag.length == 0 ? FlxG.sound.music : game.modchartSounds.get(tag.replace('.', ''));
			if (subtitles == null || sound == null)
				return false;
			subtitles.assignSubtitles(key, sound);
			return true;
		});
		funk.set("stopSound", function(tag:String)
		{
			if (tag != null && tag.length > 1 && game.modchartSounds.exists(tag))
			{
				game.modchartSounds.get(tag).stop();
				game.modchartSounds.remove(tag);
			}
		});
		funk.set("pauseSound", function(tag:String)
		{
			if (tag != null && tag.length > 1 && game.modchartSounds.exists(tag))
			{
				game.modchartSounds.get(tag).pause();
			}
		});
		funk.set("resumeSound", function(tag:String)
		{
			if (tag != null && tag.length > 1 && game.modchartSounds.exists(tag))
			{
				game.modchartSounds.get(tag).play();
			}
		});
		funk.set("soundFadeIn", function(tag:String, duration:Float, fromValue:Float = 0, toValue:Float = 1)
		{
			if (tag == null || tag.length < 1)
			{
				FlxG.sound.music.fadeIn(duration, fromValue, toValue);
			}
			else if (game.modchartSounds.exists(tag))
			{
				game.modchartSounds.get(tag).fadeIn(duration, fromValue, toValue);
			}
		});
		funk.set("soundFadeOut", function(tag:String, duration:Float, toValue:Float = 0)
		{
			if (tag == null || tag.length < 1)
			{
				FlxG.sound.music.fadeOut(duration, toValue);
			}
			else if (game.modchartSounds.exists(tag))
			{
				game.modchartSounds.get(tag).fadeOut(duration, toValue);
			}
		});
		funk.set("soundFadeCancel", function(tag:String)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music.fadeTween != null)
				{
					FlxG.sound.music.fadeTween.cancel();
				}
			}
			else if (game.modchartSounds.exists(tag))
			{
				var theSound:FlxSound = game.modchartSounds.get(tag);
				if (theSound.fadeTween != null)
				{
					theSound.fadeTween.cancel();
					game.modchartSounds.remove(tag);
				}
			}
		});
		funk.set("getSoundVolume", function(tag:String)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
				{
					return FlxG.sound.music.volume;
				}
			}
			else if (game.modchartSounds.exists(tag))
			{
				return game.modchartSounds.get(tag).volume;
			}
			return 0;
		});
		funk.set("setSoundVolume", function(tag:String, value:Float)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
				{
					FlxG.sound.music.volume = value;
				}
			}
			else if (game.modchartSounds.exists(tag))
			{
				game.modchartSounds.get(tag).volume = value;
			}
		});
		funk.set("getSoundTime", function(tag:String)
		{
			if (tag != null && tag.length > 0 && game.modchartSounds.exists(tag))
			{
				return game.modchartSounds.get(tag).time;
			}
			return 0;
		});
		funk.set("setSoundTime", function(tag:String, value:Float)
		{
			if (tag != null && tag.length > 0 && game.modchartSounds.exists(tag))
			{
				var theSound:FlxSound = game.modchartSounds.get(tag);
				if (theSound != null)
				{
					var wasResumed:Bool = theSound.playing;
					theSound.pause();
					theSound.time = value;
					if (wasResumed)
						theSound.play();
				}
			}
		});
		// The music when there is no tag
		funk.set("getSoundPan", (?tag:String) -> getSound(game, tag)?.pan ?? 0.0);
		funk.set("setSoundPan", function(?tag:String, value:Float):Bool
		{
			final sound:Null<FlxSound> = getSound(game, tag);
			if (sound != null)
				sound.pan = value;
			return sound != null;
		});
		funk.set("setSoundLoop", function(?tag:String, looped:Bool):Bool
		{
			final sound:Null<FlxSound> = getSound(game, tag);
			if (sound != null)
				sound.looped = looped;
			return sound != null;
		});
		funk.set("getSoundPitch", function(tag:String)
		{
			if (tag != null && tag.length > 0 && game.modchartSounds.exists(tag))
			{
				return game.modchartSounds.get(tag).pitch;
			}
			return 0;
		});
		funk.set("setSoundPitch", function(tag:String, value:Float, doPause:Bool = false)
		{
			if (tag != null && tag.length > 0 && game.modchartSounds.exists(tag))
			{
				var theSound:FlxSound = game.modchartSounds.get(tag);
				if (theSound != null)
				{
					var wasResumed:Bool = theSound.playing;
					if (doPause)
						theSound.pause();
					theSound.pitch = value;
					if (doPause && wasResumed)
						theSound.play();
				}
			}
		});

		// Live effects, see backend.audio.SoundEffects for the filter types and their arguments
		funk.set("addSoundFilter", function(tag:String, name:String, type:String, ?a:Float, ?b:Float, ?c:Float):Bool
		{
			return SoundEffects.addFilter(getSound(game, tag), name, type, a, b, c);
		});
		funk.set("setSoundFilter", function(tag:String, name:String, property:String, value:Float):Bool
		{
			return SoundEffects.setFilter(getSound(game, tag), name, property, value);
		});
		funk.set("getSoundFilter", function(tag:String, name:String, property:String):Float
		{
			return SoundEffects.getFilterProperty(getSound(game, tag), name, property);
		});
		funk.set("removeSoundFilter", function(tag:String, ?name:String):Void
		{
			SoundEffects.removeFilter(getSound(game, tag), name);
		});
		funk.set("getSoundPeak", function(tag:String, channel:Int = -1):Float
		{
			return SoundEffects.getPeak(getSound(game, tag), channel);
		});
	}

	/**
	 * The sound tagged `tag`, or the music for an empty tag, `music` or `inst`, and the song's vocals for `vocals` and
	 * `opponentVocals`.
	 */
	public static function getSound(game:Dynamic, tag:String):Null<FlxSound>
	{
		if (tag == null || tag.length == 0)
			return FlxG.sound.music;

		final sounds:Null<Map<String, FlxSound>> = game != null ? game.modchartSounds : null;
		if (sounds != null && sounds.exists(tag))
			return sounds.get(tag);

		return switch (tag)
		{
			case 'music' | 'inst': FlxG.sound.music;
			case 'vocals' | 'opponentVocals' if (game != null): Reflect.getProperty(game, tag);
			default: null;
		}
	}
}
