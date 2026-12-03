package backend.audio;

import flixel.sound.FlxSound;
#if lime_miniaudio
import lime.media.AudioFilter;
import lime.media.AudioSource;
import lime.media.filters.BandPassFilter;
import lime.media.filters.DelayFilter;
import lime.media.filters.HighPassFilter;
import lime.media.filters.HighShelfFilter;
import lime.media.filters.LowPassFilter;
import lime.media.filters.LowShelfFilter;
import lime.media.filters.NotchFilter;
import lime.media.filters.PeakFilter;
import lime.media.filters.ReverbFilter;
#end

/**
 * Live effects on playing sounds, through miniaudio's filters, and how loud a sound is right now.
 *
 * Filters are named per sound, follow the sound when it loads another one, and are all removed when the state
 * changes. They do nothing where miniaudio isn't used.
 *
 * | Type | Arguments | Properties for `setFilter()` |
 * |---|---|---|
 * | `lowpass`, `highpass` | cutoff Hz, order (1) | `cutoffFrequency` |
 * | `bandpass` | cutoff Hz, order (2) | `cutoffFrequency` |
 * | `notch` | frequency Hz, q (1) | `frequency`, `q` |
 * | `peak` | frequency Hz, gain dB, q (1) | `frequency`, `gainDB`, `q` |
 * | `lowshelf`, `highshelf` | frequency Hz, gain dB, slope (1) | `frequency`, `gainDB`, `shelfSlope` |
 * | `delay` | seconds, decay (0.5) | `decay` |
 * | `reverb` | room size, damping, wet volume (all 0 to 1, miniaudio's when left out) | `roomSize`, `damping`, `width`, `wetVolume`, `dryVolume`, `mode` |
 */
class SoundEffects
{
	#if lime_miniaudio
	static final effects:Array<SoundEffectList> = [];
	static var listening:Bool = false;
	#end

	/**
	 * Adds a filter named `name` to `sound`, replacing any it has by that name.
	 * @return Whether it was added.
	 */
	public static function addFilter(sound:Null<FlxSound>, name:String, type:String, ?a:Float, ?b:Float, ?c:Float):Bool
	{
		#if lime_miniaudio
		if (sound == null || name == null)
			return false;

		final filter:Null<AudioFilter> = createFilter(type, a, b, c);
		if (filter == null)
			return false;

		removeFilter(sound, name);

		var list:Null<SoundEffectList> = getList(sound);
		if (list == null)
		{
			list = {sound: sound, source: null, filters: []};
			effects.push(list);
		}
		list.filters.set(name, filter);
		attach(list);
		listen();
		return true;
		#else
		return false;
		#end
	}

	/**
	 * Sets `property` of the filter named `name` on `sound`, like `cutoffFrequency` of a `lowpass`.
	 * @return Whether the filter has the property.
	 */
	public static function setFilter(sound:Null<FlxSound>, name:String, property:String, value:Float):Bool
	{
		#if lime_miniaudio
		final filter:Null<AudioFilter> = getFilter(sound, name);
		if (filter == null || !Reflect.hasField(filter, property) && Reflect.getProperty(filter, property) == null)
			return false;

		Reflect.setProperty(filter, property, value);
		return true;
		#else
		return false;
		#end
	}

	/**
	 * Gets `property` of the filter named `name` on `sound`, or 0.
	 */
	public static function getFilterProperty(sound:Null<FlxSound>, name:String, property:String):Float
	{
		#if lime_miniaudio
		final filter:Null<AudioFilter> = getFilter(sound, name);
		final value:Dynamic = filter != null ? Reflect.getProperty(filter, property) : null;
		return value is Float || value is Int ? value : 0;
		#else
		return 0;
		#end
	}

	/**
	 * Removes the filter named `name` from `sound`, or all of its filters without a name.
	 */
	public static function removeFilter(sound:Null<FlxSound>, ?name:String):Void
	{
		#if lime_miniaudio
		final list:Null<SoundEffectList> = getList(sound);
		if (list == null)
			return;

		for (key in [for (key in list.filters.keys()) key])
			if (name == null || key == name)
			{
				disposeFilter(list, list.filters.get(key));
				list.filters.remove(key);
			}

		if (!list.filters.iterator().hasNext())
			effects.remove(list);
		#end
	}

	/**
	 * Removes every filter from every sound.
	 */
	public static function clear():Void
	{
		#if lime_miniaudio
		for (list in effects)
			for (filter in list.filters)
				disposeFilter(list, filter);
		effects.resize(0);
		#end
	}

	/**
	 * How loud `sound` is right now, from 0 to 1, before its volume: the left channel for 0, the right for 1, and
	 * both together otherwise. It is the loudest sample of the last few milliseconds the device played.
	 */
	public static function getPeak(sound:Null<FlxSound>, channel:Int = -1):Float
	{
		if (sound == null || !sound.playing)
			return 0;

		return switch (channel)
		{
			case 0: sound.amplitudeLeft;
			case 1: sound.amplitudeRight;
			default: sound.amplitude;
		}
	}

	#if lime_miniaudio
	static function createFilter(type:String, a:Null<Float>, b:Null<Float>, c:Null<Float>):Null<AudioFilter>
	{
		inline function int(value:Null<Float>, fallback:Int):Int
			return value != null ? Std.int(value) : fallback;

		return switch (type != null ? type.toLowerCase() : '')
		{
			case 'lowpass' if (a != null): new LowPassFilter(a, int(b, 1));
			case 'highpass' if (a != null): new HighPassFilter(a, int(b, 1));
			case 'bandpass' if (a != null): new BandPassFilter(a, int(b, 2));
			case 'notch' if (a != null): new NotchFilter(a, b ?? 1);
			case 'peak' if (a != null && b != null): new PeakFilter(a, b, c ?? 1);
			case 'lowshelf' if (a != null && b != null): new LowShelfFilter(a, b, c ?? 1);
			case 'highshelf' if (a != null && b != null): new HighShelfFilter(a, b, c ?? 1);
			case 'delay' if (a != null):
				final engine:Null<lime.media.miniaudio.MAEngine> = lime.media.AudioManager.engine;
				final sampleRate:Int = engine != null ? engine.get_sample_rate() : 48000;
				new DelayFilter(Std.int(Math.max(1, a * sampleRate)), b ?? 0.5);
			case 'reverb':
				final reverb:ReverbFilter = new ReverbFilter();
				if (a != null)
					reverb.roomSize = a;
				if (b != null)
					reverb.damping = b;
				if (c != null)
					reverb.wetVolume = c;
				reverb;
			default: null;
		}
	}

	static function getList(sound:Null<FlxSound>):Null<SoundEffectList>
	{
		if (sound != null)
			for (list in effects)
				if (list.sound == sound)
					return list;
		return null;
	}

	static function getFilter(sound:Null<FlxSound>, name:String):Null<AudioFilter>
	{
		final list:Null<SoundEffectList> = getList(sound);
		return list != null ? list.filters.get(name) : null;
	}

	// Puts the filters on the sound's current source, which changes when it loads another sound
	static function attach(list:SoundEffectList):Void
	{
		final source:Null<AudioSource> = @:privateAccess list.sound._source;
		if (source == null)
			return;

		for (filter in list.filters)
			source.addFilter(filter);
		list.source = source;
	}

	static function disposeFilter(list:SoundEffectList, filter:Null<AudioFilter>):Void
	{
		if (filter == null)
			return;

		// A source that was disposed has let go of its filters already
		if (list.source != null && list.source == @:privateAccess list.sound._source)
			list.source.removeFilter(filter);
		filter.dispose();
	}

	static function listen():Void
	{
		if (listening)
			return;
		listening = true;

		FlxG.signals.preStateSwitch.add(clear);
		FlxG.signals.postUpdate.add(() ->
		{
			for (list in effects.copy())
			{
				final source:Null<AudioSource> = @:privateAccess list.sound._source;
				if (source != list.source)
				{
					list.source = null;
					attach(list);
				}
			}
		});
	}
	#end
}

#if lime_miniaudio
typedef SoundEffectList =
{
	var sound:FlxSound;
	var source:Null<AudioSource>;
	var filters:Map<String, AudioFilter>;
}
#end
