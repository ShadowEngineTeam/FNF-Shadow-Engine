package psychlua;

#if FEATURE_VIDEOS
import hxffmpeg.flixel.FlxVideoSprite;
import objects.VideoSprite;
#end

class VideoFunctions
{
	#if FEATURE_VIDEOS
	static final looped:haxe.ds.WeakMap<FlxVideoSprite, Bool> = new haxe.ds.WeakMap();
	#end

	public static function implement(funk:FunkinLua)
	{
		#if FEATURE_VIDEOS
		// Local, as it calls back the script that plays it
		funk.addLocalCallback("playLuaVideoSprite", function(tag:String, path:String, ?x:Float = 0, ?y:Float = 0, ?front:Bool = false)
		{
			if (tag == null || tag.trim() == '')
			{
				FunkinLua.luaTrace('playLuaVideoSprite: tag cannot be empty!', false, false, FlxColor.RED);
				return;
			}
			if (path == null || path.trim() == '')
			{
				FunkinLua.luaTrace('playLuaVideoSprite: path cannot be empty!', false, false, FlxColor.RED);
				return;
			}

			var state:Dynamic = FunkinLua.getCurrentMusicState();
			var existingVideo = state.variables.get(tag);
			if (existingVideo != null) removeLuaVideo(tag, state);

			var videoSprite:FlxVideoSprite = new FlxVideoSprite();
			videoSprite.antialiasing = ClientPrefs.data.antialiasing;
			videoSprite.bitmap.onVideoFormatSetup.add(function()
			{
				videoSprite.updateHitbox();
				videoSprite.x = x;
				videoSprite.y = y;
			});
			videoSprite.bitmap.onEndReached.add(function()
			{
				if (looped.exists(videoSprite))
				{
					videoSprite.bitmap.time = 0;
					videoSprite.play();
					return;
				}
				funk.call('onVideoFinished', [tag]);
				removeLuaVideo(tag, state);
			});
			videoSprite.load(#if ON_DEMAND_ASSETS backend.WebAssets.assetId(Paths.video(path)) #else Paths.video(path) #end, VideoSprite.loadOptions());
			videoSprite.play();
			state.variables.set(tag, videoSprite);

			if (front)
				state.add(videoSprite);
			else
			{
				var position:Int = state.members.indexOf(cast state.gfGroup);
				if (state.members.indexOf(cast state.boyfriendGroup) < position) position = state.members.indexOf(cast state.boyfriendGroup);
				if (state.members.indexOf(cast state.dadGroup) < position) position = state.members.indexOf(cast state.dadGroup);
				state.insert(position, videoSprite);
			}
		});

		funk.set("pauseLuaVideo", function(tag:String)
		{
			var video = getLuaVideo(tag);
			if (video != null) video.pause();
		});

		funk.set("resumeLuaVideo", function(tag:String)
		{
			var video = getLuaVideo(tag);
			if (video != null) video.resume();
		});

		funk.set("removeLuaVideo", function(tag:String) { removeLuaVideo(tag, FunkinLua.getCurrentMusicState()); });

		funk.set("forceRemoveLuaVideo", function(tag:String) { removeLuaVideo(tag, FunkinLua.getCurrentMusicState()); });

		funk.set("luaVideoExists", function(tag:String):Bool { return getLuaVideo(tag) != null; });

		funk.set("isLuaVideoPlaying", function(tag:String):Bool
		{
			var video = getLuaVideo(tag);
			return (video != null) ? video.bitmap.isPlaying : false;
		});

		funk.set("setLuaVideoVolume", function(tag:String, volume:Float)
		{
			var video = getLuaVideo(tag);
			if (video != null) video.bitmap.volumeAdjust = volume;
		});

		funk.set("getLuaVideoDuration", function(tag:String):Float
		{
			var video = getLuaVideo(tag);
			return (video != null) ? haxe.Int64.toInt(video.bitmap.duration) / 1000.0 : 0.0;
		});

		funk.set("getLuaVideoTime", function(tag:String):Float
		{
			var video = getLuaVideo(tag);
			return (video != null) ? haxe.Int64.toInt(video.bitmap.time) / 1000.0 : 0.0;
		});

		funk.set("setLuaVideoRate", function(tag:String, rate:Float)
		{
			var video = getLuaVideo(tag);
			if (video != null) video.bitmap.rate = rate;
		});

		funk.set("getLuaVideoRate", function(tag:String):Float
		{
			var video = getLuaVideo(tag);
			return (video != null) ? video.bitmap.rate : 1.0;
		});

		funk.set("setLuaVideoTime", function(tag:String, time:Float):Void
		{
			final video = getLuaVideo(tag);
			if (video != null) video.bitmap.time = haxe.Int64.fromFloat(time * 1000);
		});

		funk.set("setLuaVideoLooped", function(tag:String, loop:Bool):Void
		{
			final video = getLuaVideo(tag);
			if (video == null) return;
			if (loop) looped.set(video, true);
			else looped.remove(video);
		});

		funk.set("getLuaVideoAudioTracks", function(tag:String):Array<String>
		{
			final video = getLuaVideo(tag);
			return video != null ? [for (i in 0...video.bitmap.audioTrackCount) video.bitmap.getAudioTrackName(i) ?? ''] : [];
		});

		funk.set("setLuaVideoAudioTrack", function(tag:String, track:Int):Void
		{
			final video = getLuaVideo(tag);
			if (video != null) video.bitmap.audioTrack = track - 1;
		});

		funk.set("getLuaVideoSubtitleTracks", function(tag:String):Array<String>
		{
			final video = getLuaVideo(tag);
			return video != null ? [for (i in 0...video.bitmap.spuTrackCount) video.bitmap.getSubtitleTrackName(i) ?? ''] : [];
		});

		funk.set("setLuaVideoSubtitleTrack", function(tag:String, track:Int):Void
		{
			final video = getLuaVideo(tag);
			if (video != null) video.bitmap.spuTrack = track - 1;
		});

		funk.set("getLuaVideoSubtitle", function(tag:String):String return getLuaVideo(tag)?.bitmap.subtitle ?? '');
		#else
		funk.set("setLuaVideoTime", function(tag:String, time:Float) {});
		funk.set("setLuaVideoLooped", function(tag:String, loop:Bool) {});
		funk.set("getLuaVideoAudioTracks", function(tag:String):Array<String> return []);
		funk.set("setLuaVideoAudioTrack", function(tag:String, track:Int) {});
		funk.set("getLuaVideoSubtitleTracks", function(tag:String):Array<String> return []);
		funk.set("setLuaVideoSubtitleTrack", function(tag:String, track:Int) {});
		funk.set("getLuaVideoSubtitle", function(tag:String):String return '');
		funk.set("playLuaVideoSprite", function(tag:String, path:String, ?x:Float = 0, ?y:Float = 0, ?front:Bool = false)
		{
			FunkinLua.luaTrace('playLuaVideoSprite: Video support is not enabled!', false, false, FlxColor.RED);
		});

		funk.set("pauseLuaVideo", function(tag:String)
		{
			FunkinLua.luaTrace('pauseLuaVideo: Video support is not enabled!', false, false, FlxColor.RED);
		});

		funk.set("resumeLuaVideo", function(tag:String)
		{
			FunkinLua.luaTrace('resumeLuaVideo: Video support is not enabled!', false, false, FlxColor.RED);
		});

		funk.set("removeLuaVideo", function(tag:String)
		{
			FunkinLua.luaTrace('removeLuaVideo: Video support is not enabled!', false, false, FlxColor.RED);
		});

		funk.set("forceRemoveLuaVideo", function(tag:String)
		{
			FunkinLua.luaTrace('forceRemoveLuaVideo: Video support is not enabled!', false, false, FlxColor.RED);
		});

		funk.set("luaVideoExists", function(tag:String):Bool { return false; });

		funk.set("isLuaVideoPlaying", function(tag:String):Bool { return false; });

		funk.set("setLuaVideoVolume", function(tag:String, volume:Float) {});

		funk.set("getLuaVideoDuration", function(tag:String):Float { return 0.0; });

		funk.set("getLuaVideoTime", function(tag:String):Float { return 0.0; });

		funk.set("setLuaVideoRate", function(tag:String, rate:Float) {});

		funk.set("getLuaVideoRate", function(tag:String):Float { return 1.0; });
		#end
	}

	#if FEATURE_VIDEOS
	static function getLuaVideo(tag:String):FlxVideoSprite
	{
		var sprite = FunkinLua.getCurrentMusicState().variables.get(tag);
		if (sprite != null && Std.isOfType(sprite, FlxVideoSprite)) return cast sprite;

		FunkinLua.luaTrace('getLuaVideo: Video "$tag" does ${(sprite == null) ? "not exist" : "is not a video"}!', false, false, FlxColor.RED);
		return null;
	}

	static function removeLuaVideo(tag:String, state:Dynamic)
	{
		var video = state.variables.get(tag);
		if (video == null || !Std.isOfType(video, FlxVideoSprite)) return;

		var videoSprite:FlxVideoSprite = cast video;
		state.variables.remove(tag);

		if (videoSprite.bitmap != null)
		{
			videoSprite.bitmap.onEndReached.removeAll();
			videoSprite.bitmap.onVideoFormatSetup.removeAll();
		}

		if (state.members != null && state.members.contains(videoSprite)) state.remove(videoSprite);
		videoSprite.destroy();
	}
	#end
}
