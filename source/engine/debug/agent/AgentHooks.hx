package debug.agent;

#if lime_agent_active
import backend.CustomFadeTransition;
import backend.Difficulty;
import backend.Difficulty.Diff;
import backend.Highscore;
import backend.Song;
import limeagent.LimeAgent;
import objects.Character;
import objects.HealthIcon;
import objects.Note;
import objects.StrumNote;
import states.LoadingState;
import states.PlayState;
import substates.PauseSubState;

/**
 * What the engine tells lime-agent: state, loading, names for objects and commands.
 * `sensitive`, `capture` and `addOverlay` are left alone: the game has no private screens or native views,
 * and the window's own read back works.
**/
class AgentHooks
{
	public static function install():Void
	{
		LimeAgent.addAdapter(new FlixelAdapter());
		LimeAgent.busy = () -> FlxG.state is LoadingState || FlxG.state.subState is CustomFadeTransition;
		LimeAgent.label = label;
		LimeAgent.addInfo('state', stateInfo);
		LimeAgent.addInfo('song', songInfo);
		#if FEATURE_MODS
		LimeAgent.addInfo('mods', () -> {current: Mods.currentModDirectory, enabled: Mods.parseList().enabled});
		#end

		LimeAgent.addCommand('switch_state', switchState);
		LimeAgent.addCommand('reset_state', (_:Dynamic) ->
		{
			Funkin.resetState();
			return {ok: true};
		});
		LimeAgent.addCommand('load_song', loadSong);
		LimeAgent.addCommand('restart_song', restartSong);
		LimeAgent.addCommand('set_botplay', setBotplay);
	}

	static function stateInfo():Dynamic
	{
		return {
			state: Type.getClassName(Type.getClass(FlxG.state)),
			substate: FlxG.state.subState != null ? Type.getClassName(Type.getClass(FlxG.state.subState)) : null,
			music: FlxG.sound.music != null ? {playing: FlxG.sound.music.playing, timeMs: FlxG.sound.music.time} : null
		};
	}

	static function songInfo():Dynamic
	{
		final play:Null<PlayState> = PlayState.instance;
		if (play == null || PlayState.SONG == null)
			return null;

		return {
			song: PlayState.SONG.song,
			difficulty: Difficulty.getString(PlayState.storyDifficulty),
			timeMs: Conductor.songPosition,
			health: play.health,
			score: play.songScore,
			misses: play.songMisses,
			botplay: play.cpuControlled,
			paused: play.paused
		};
	}

	/** Names an object in the UI tree, and Lua sprites and texts by their tag. **/
	static function label(object:Dynamic):Null<String>
	{
		if (object is Character)
			return 'character ${(cast object : Character).curCharacter}';
		if (object is HealthIcon)
			return 'icon ${(cast object : HealthIcon).getCharacter()}';
		if (object is StrumNote)
			return 'strum ${(cast object : StrumNote).ID}';
		if (object is Note)
		{
			final note:Note = cast object;
			return 'note ${note.noteData} ${note.mustPress ? "player" : "opponent"}';
		}

		if (FlxG.state is MusicBeatState)
		{
			final state:MusicBeatState = cast FlxG.state;
			for (map in [(cast state.modchartSprites : Map<String, FlxSprite>), cast state.modchartTexts])
				for (tag => value in map)
					if (value == object)
						return tag;
		}

		final play:Null<PlayState> = PlayState.instance;
		if (play != null)
		{
			if (object == play.healthBar)
				return 'health bar';
			if (object == play.timeBar)
				return 'time bar';
			if (object == play.scoreTxt)
				return 'score text';
		}
		return null;
	}

	static function switchState(args:Dynamic):Dynamic
	{
		final name:String = args?.state ?? '';
		final state:Null<Class<Dynamic>> = Type.resolveClass(name.indexOf('.') < 0 ? 'states.$name' : name);
		var parent:Null<Class<Dynamic>> = state;
		while (parent != null && parent != FlxState)
			parent = Type.getSuperClass(parent);
		if (parent == null)
			throw 'No state "$name", pass {"state": "MainMenuState"}';

		Funkin.switchState(cast state);
		return {ok: true};
	}

	static function loadSong(args:Dynamic):Dynamic
	{
		final song:String = args?.song ?? '';
		if (song == '')
			throw 'Pass {"song": "bopeebo", "difficulty": "hard", "mod": "optional mod folder"}';

		#if FEATURE_MODS
		Mods.currentModDirectory = args.mod ?? Mods.currentModDirectory;
		#end
		Difficulty.resetList();
		final wanted:Diff = Difficulty.stringToDiff(args.difficulty ?? 'normal');
		// Erect, nightmare and mod difficulties are not in the default list
		final names:Array<String> = [for (diff in Difficulty.list) Difficulty.diffToString(diff).toLowerCase()];
		var difficulty:Int = names.indexOf(Difficulty.diffToString(wanted).toLowerCase());
		if (difficulty < 0)
			difficulty = Difficulty.list.push(wanted) - 1;

		final path:String = Paths.formatToSongPath(song);
		PlayState.SONG = Song.loadFromJson(Highscore.formatSong(path, difficulty), path);
		PlayState.isStoryMode = false;
		PlayState.storyDifficulty = difficulty;
		PlayState.altInstrumental = null;
		LoadingState.prepareToSong();
		LoadingState.loadAndSwitchState(PlayState);
		return {ok: true};
	}

	static function restartSong(args:Dynamic):Dynamic
	{
		if (PlayState.instance == null)
			throw 'No song is playing';

		PlayState.startOnTime = args?.timeMs ?? 0;
		PauseSubState.restartSong(true);
		return {ok: true};
	}

	static function setBotplay(args:Dynamic):Dynamic
	{
		if (PlayState.instance == null)
			throw 'No song is playing';

		PlayState.instance.cpuControlled = args?.on == true;
		return {ok: true, botplay: PlayState.instance.cpuControlled};
	}
}
#end
