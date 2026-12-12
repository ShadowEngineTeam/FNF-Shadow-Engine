package hxemvideo.openfl;

#if openfl
import haxe.Int64;
import haxe.io.Bytes;
import haxe.io.BytesData;

import hxemvideo.HxEmVideo;
import hxemvideo.util.typeLimit.OneOfTwo;

import lime.app.Event;
import lime.utils.UInt8Array;

import openfl.Lib;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display3D.Context3D;
import openfl.events.Event as OpenFLEvent;
import openfl.utils.Assets;

import sys.FileSystem;

using StringTools;

/**
 * This class is a video player that uses the browser's video decoder on the web, where LibVLC does not run.
 * It plays the media in a hidden `<video>` element and copies every new frame into its `BitmapData`.
 */
@:access(openfl.display3D.textures.TextureBase)
@:access(openfl.display.BitmapData)
@:haxe.warning("-WDeprecated")
class Video extends Bitmap
{
	/**
	 * Caps the height of the frame that is copied to the GPU on the web, `0` keeps the video's own size.
	 * Without WebGPU every frame is read back from the browser's decoder, so a smaller value makes large videos much cheaper.
	 * WebGPU copies frames on the GPU and ignores it.
	 * Set it before loading a media.
	 */
	public static var webMaxHeight:Int = 0;

	/** The media resource locator (MRL). */
	public var mrl(get, never):Null<String>;

	/** Duration of the media in milliseconds. */
	public var duration(get, never):Int64;

	/** Indicates whether the media is currently playing. */
	public var isPlaying(get, never):Bool;

	/** Length of the media in milliseconds. */
	public var length(get, never):Int64;

	/** Current time position in the media in milliseconds. */
	public var time(get, set):Int64;

	/** Current playback position as a percentage (0.0 to 1.0). */
	public var position(get, set):Single;

	/** Playback rate of the media. */
	public var rate(get, set):Single;

	/** Volume of the media, from 0 to 1. */
	public var volume(get, set):Float;

	/** Indicates whether seeking is supported. */
	public var isSeekable(get, never):Bool;

	/** Event triggered when the media is opening. */
	public var onOpening(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback starts. */
	public var onPlaying(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback stops. */
	public var onStopped(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when playback is paused. */
	public var onPaused(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when the end of the media is reached. */
	public var onEndReached(default, null):Event<Void->Void> = new Event<Void->Void>();

	/** Event triggered when an error occurs. */
	public var onEncounteredError(default, null):Event<String->Void> = new Event<String->Void>();

	/** Event triggered when the time changes. */
	public var onTimeChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the position changes. */
	public var onPositionChanged(default, null):Event<Single->Void> = new Event<Single->Void>();

	/** Event triggered when the length changes. */
	public var onLengthChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the duration of the media changes. */
	public var onMediaDurationChanged(default, null):Event<Int64->Void> = new Event<Int64->Void>();

	/** Event triggered when the format setup is initialized. */
	@:deprecated("onFormatSetup is deprecated, use onVideoFormatSetup instead")
	public var onFormatSetup(get, never):Event<Void->Void>;

	/** Event triggered when the video format setup is initialized. */
	public var onVideoFormatSetup(default, null):Event<Void->Void> = new Event<Void->Void>();

	@:noCompletion
	private inline function get_onFormatSetup():Event<Void->Void>
		return onVideoFormatSetup;

	@:noCompletion
	private var id:Int;

	@:noCompletion
	private var currentMrl:Null<String>;

	@:noCompletion
	private var pixels:Null<Bytes>;

	@:noCompletion
	private var pixelsArray:Null<UInt8Array>;

	@:noCompletion
	private var currentVolume:Float = 1;

	/**
	 * Initializes a Video object.
	 *
	 * @param smoothing Whether or not the object is smoothed when scaled.
	 */
	public function new(smoothing:Bool = true):Void
	{
		super(new BitmapData(1, 1, true, 0x000000), NEVER, smoothing);

		id = HxEmVideo.create();

		Lib.current.stage.addEventListener(OpenFLEvent.ENTER_FRAME, webUpdate);
	}

	/**
	 * Loads a media from the specified location.
	 *
	 * @param location The location of the media file or stream.
	 * @param options VLC style options, only `input-repeat` is used: above 0 loops the media.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function load(location:OneOfTwo<String, Bytes>, ?options:Array<String>):Bool
	{
		if (location == null)
			return false;

		var repeat:Int = 0;

		if (options != null)
		{
			for (option in options)
			{
				if (option.startsWith('input-repeat='))
					repeat = Std.parseInt(option.substr(13)) ?? 0;
			}
		}

		if (id > 0)
			HxEmVideo.set_loop(id, repeat > 0 ? 1 : 0);

		if ((location is Bytes))
		{
			final bytes:Bytes = cast(location, Bytes);
			final data:BytesData = bytes.getData();

			HxEmVideo.set_src_memory(id, cpp.NativeArray.address(data, 0).constRaw, bytes.length);

			currentMrl = null;

			return true;
		}

		final location:String = cast(location, String);

		if (location.contains('://'))
			HxEmVideo.set_src_url(id, location);
		else if (FileSystem.exists(location))
			HxEmVideo.set_src_file(id, location);
		else if (Assets.exists(location))
		{
			final url:String = Assets.getPath(location) ?? location;

			HxEmVideo.set_src_url(id, url);
		}
		else
			return false;

		currentMrl = location;

		return true;
	}

	/**
	 * Loads a media and gets it ready to play, paused.
	 *
	 * @param location The location of the media file or stream.
	 * @param options VLC style options, only `input-repeat` is used: above 0 loops the media.
	 * @return `true` if the media was loaded successfully, `false` otherwise.
	 */
	public function precache(location:OneOfTwo<String, Bytes>, ?options:Array<String>):Bool
	{
		return load(location, options);
	}

	/**
	 * Starts playback.
	 *
	 * @return `true` if playback started successfully, `false` otherwise.
	 */
	public function play():Bool
	{
		if (id > 0)
			HxEmVideo.play(id);

		return true;
	}

	/** Stops playback. */
	public function stop():Void
	{
		if (id > 0)
			HxEmVideo.stop(id);
	}

	/** Pauses playback. */
	public function pause():Void
	{
		if (id > 0)
			HxEmVideo.pause(id);
	}

	/** Resumes playback. */
	public function resume():Void
	{
		if (id > 0)
			HxEmVideo.resume(id);
	}

	/** Toggles the pause state. */
	public function togglePaused():Void
	{
		if (isPlaying)
			pause();
		else
			resume();
	}

	/** Frees the memory that is used to store the Video object. */
	public function dispose():Void
	{
		Lib.current.stage.removeEventListener(OpenFLEvent.ENTER_FRAME, webUpdate);

		if (id > 0)
		{
			HxEmVideo.dispose(id);

			id = 0;
		}

		pixels = null;
		pixelsArray = null;

		bitmapData.dispose();
	}

	@:noCompletion
	private function webUpdate(_:OpenFLEvent):Void
	{
		if (id <= 0)
			return;

		var event:Int = HxEmVideo.poll_event(id);

		while (event != 0)
		{
			switch (event)
			{
				case HxEmVideo.EVENT_LOADSTART:
					onOpening.dispatch();
				case HxEmVideo.EVENT_PLAYING:
					onPlaying.dispatch();
				case HxEmVideo.EVENT_STOPPED:
					onStopped.dispatch();
				case HxEmVideo.EVENT_PAUSE:
					onPaused.dispatch();
				case HxEmVideo.EVENT_ENDED:
					onEndReached.dispatch();
				case HxEmVideo.EVENT_ERROR:
					onEncounteredError.dispatch(errorMessage() ?? 'The browser could not play the media');
				case HxEmVideo.EVENT_PLAY_REJECTED:
					onEncounteredError.dispatch('The browser would not start the media');
				case HxEmVideo.EVENT_DURATIONCHANGE:
					onLengthChanged.dispatch(length);
					onMediaDurationChanged.dispatch(duration);
				case HxEmVideo.EVENT_TIMEUPDATE:
					onTimeChanged.dispatch(time);
					onPositionChanged.dispatch(position);
				case HxEmVideo.EVENT_LOADEDMETADATA:
					var frameWidth:Int = HxEmVideo.get_video_width(id);
					var frameHeight:Int = HxEmVideo.get_video_height(id);

					if (webMaxHeight > 0 && frameHeight > webMaxHeight && HxEmVideo.has_webgpu() == 0)
					{
						frameWidth = Std.int(frameWidth * webMaxHeight / frameHeight);
						frameHeight = webMaxHeight;
					}

					setupFrame(frameWidth, frameHeight);
			}

			if (id <= 0)
				return;

			event = HxEmVideo.poll_event(id);
		}

		if (bitmapData != null && bitmapData.__texture != null)
		{
			final texture:Float = bitmapData.__texture.__context.bgfx.getInternalTexture(bitmapData.__texture.__textureID);
			final copied:Int = HxEmVideo.copy_frame_webgpu(id, texture, bitmapData.width, bitmapData.height);

			if (copied >= 0)
			{
				if (copied > 0)
					__setRenderDirty();

				return;
			}
		}

		if (pixels != null && pixelsArray != null && bitmapData != null && bitmapData.__texture != null)
		{
			final copied:Int = HxEmVideo.read_frame(id, cpp.NativeArray.address(pixels.getData(), 0).raw, bitmapData.width, bitmapData.height);

			if (copied != 0)
			{
				cast(bitmapData.__texture, Texture).uploadFromTypedArray(pixelsArray);

				__setRenderDirty();
			}
		}
	}

	@:noCompletion
	private function setupFrame(width:Int, height:Int):Void
	{
		final context:Null<Context3D> = Lib.current.stage?.context3D;
		if (width <= 0 || height <= 0 || context == null)
			return;

		if (bitmapData != null && bitmapData.__texture != null && bitmapData.width == width && bitmapData.height == height)
			return;

		if (bitmapData != null)
			bitmapData.dispose();

		bitmapData = new BitmapData(0, 0, true, 0);

		bitmapData.rect.setTo(0, 0, width, height);

		bitmapData.__texture = new Texture(context, width, height, RGBA);
		bitmapData.__textureContext = bitmapData.__texture.__textureContext;
		bitmapData.__resize(width, height);
		bitmapData.__isValid = true;

		pixels = Bytes.alloc(width * height * 4);
		pixelsArray = UInt8Array.fromBytes(pixels);

		onVideoFormatSetup.dispatch();
	}

	@:noCompletion
	private override function __enterFrame(_):Void {}

	@:noCompletion
	private function errorMessage():Null<String>
	{
		if (id <= 0)
			return null;

		final size:Int = HxEmVideo.get_error_message(id, null, 0);
		if (size <= 0)
			return null;

		final buffer:Bytes = Bytes.alloc(size + 1);
		HxEmVideo.get_error_message(id, cast cpp.NativeArray.address(buffer.getData(), 0).raw, size + 1);
		return buffer.getString(0, size);
	}

	@:noCompletion
	private function lengthMs():Float
	{
		if (id <= 0)
			return -1;

		final duration:Float = HxEmVideo.get_duration(id);
		return Math.isFinite(duration) ? duration * 1000 : -1;
	}

	@:noCompletion
	private function timeMs():Float
	{
		return id > 0 ? HxEmVideo.get_current_time(id) * 1000 : 0;
	}

	@:noCompletion
	private function get_mrl():Null<String>
	{
		return currentMrl;
	}

	@:noCompletion
	private function get_duration():Int64
	{
		return Int64.fromFloat(lengthMs());
	}

	@:noCompletion
	private function get_isPlaying():Bool
	{
		return id > 0 && HxEmVideo.get_paused(id) == 0 && HxEmVideo.get_ended(id) == 0;
	}

	@:noCompletion
	private function get_length():Int64
	{
		return Int64.fromFloat(lengthMs());
	}

	@:noCompletion
	private function get_time():Int64
	{
		return Int64.fromFloat(timeMs());
	}

	@:noCompletion
	private function set_time(value:Int64):Int64
	{
		if (id > 0)
			HxEmVideo.set_current_time(id, Int64.toInt(value) / 1000);

		return value;
	}

	@:noCompletion
	private function get_position():Single
	{
		final length:Float = lengthMs();

		return length > 0 ? timeMs() / length : 0;
	}

	@:noCompletion
	private function set_position(value:Single):Single
	{
		final length:Float = lengthMs();

		if (length > 0)
			HxEmVideo.set_current_time(id, value * length / 1000);

		return value;
	}

	@:noCompletion
	private function get_rate():Single
	{
		return id > 0 ? HxEmVideo.get_playback_rate(id) : 1;
	}

	@:noCompletion
	private function set_rate(value:Single):Single
	{
		if (id > 0)
			HxEmVideo.set_playback_rate(id, value);

		return value;
	}

	@:noCompletion
	private function get_volume():Float
	{
		return currentVolume;
	}

	@:noCompletion
	private function set_volume(value:Float):Float
	{
		if (id > 0)
			HxEmVideo.set_volume(id, value);

		return currentVolume = value;
	}

	@:noCompletion
	private function get_isSeekable():Bool
	{
		return lengthMs() > 0 && HxEmVideo.get_ranges_length(id, HxEmVideo.RANGES_SEEKABLE) > 0;
	}

}
#end
