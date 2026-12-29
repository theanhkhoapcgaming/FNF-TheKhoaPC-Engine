package mikolka.compatibility.freeplay;

import haxe.Exception;
import haxe.Json;
import backend.StageData;
import options.GameplayChangersSubstate;
import substates.ResetScoreSubState;
import mikolka.vslice.components.crash.UserErrorSubstate;
import openfl.utils.AssetType;
import mikolka.vslice.freeplay.pslice.BPMCache;
import mikolka.vslice.freeplay.FreeplayState;
import backend.Song;
import backend.Highscore;
import backend.WeekData;

class FreeplayHelpers
{
	public static var BPM(get, set):Float;

	public static function set_BPM(value:Float)
	{
		Conductor.bpm = value;
		return value;
	}

	public static function get_BPM()
	{
		return Conductor.bpm;
	}

	public static function loadSongs():Array<FreeplaySongData>
	{
		var songs = [];
		WeekData.reloadWeekFiles(false);
		// programmatically adds the songs via LevelRegistry and SongRegistry
		for (i in 0...WeekData.weeksList.length)
		{
			if (weekIsLocked(WeekData.weeksList[i]))
				continue;

			var leWeek:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]); // TODO tweak this
			if (leWeek == null)
				continue;

			WeekData.setDirectoryFromWeek(leWeek);
			for (song in leWeek.songs)
			{
				// trace("pushing "+song);
				var colors:Array<Int> = song[2];
				if (colors == null || colors.length < 3)
				{
					colors = [146, 113, 253];
				}
				var sngCard = new FreeplaySongData(i, song[0], song[1], FlxColor.fromRGB(colors[0], colors[1], colors[2]));
				// songName, weekNum, songCharacter, color
				if (sngCard.songDifficulties.length == 0)
					continue;

				songs.push(sngCard);
			}
		}
		return songs;
	}

	public static function moveToPlaystate(state:FreeplayState, cap:FreeplaySongData, currentDifficulty:String, ?targetInstId:String)
	{
		// FunkinSound.emptyPartialQueue();

		// Paths.setCurrentLevel(cap.songData.levelId);
		state.persistentUpdate = false;
		Mods.currentModDirectory = cap.folder;

		var diffId = cap.loadAndGetDiffId();
		if (diffId == -1)
		{
			trace("SELECTED DIFFICULTY IS MISSING: " + currentDifficulty);
			diffId = 0;
		}
		if (targetInstId != null && targetInstId != "default")
		{
			var instPath = '${Paths.formatToSongPath(targetInstId)}/Inst.ogg';
			if (Paths.fileExists(instPath, AssetType.BINARY, false, "songs"))
			{
				PlayState.altInstrumentals = targetInstId;
			}
			else
			{
				@:privateAccess
				state.capsuleOptionsMenu.busy = false;
				UserErrorSubstate.makeMessage("Missing instrumentals", 'Couldn\'t find Inst in \nsongs/${instPath}\nMake sure that there is a Inst.ogg file');
				return;
			}
		}
		else
			PlayState.altInstrumentals = null; // ? P-Slice

		var songLowercase:String = Paths.formatToSongPath(cap.getNativeSongId());
		var poop:String = Highscore.formatSong(songLowercase, diffId); // TODO //currentDifficulty);
		/*#if MODS_ALLOWED
			if(!NativeFileSystem.exists(Paths.modsJson(songLowercase + '/' + poop)) && !NativeFileSystem.exists(Paths.json(songLowercase + '/' + poop))) {
			#else
			if(!OpenFlAssets.exists(Paths.json(songLowercase + '/' + poop))) {
			#end
				poop = songLowercase;
				curDifficulty = 1;
				trace('Couldnt find file');
		}*/
		trace(poop);

		try
		{
			PlayState.SONG = Song.loadFromJson(poop, songLowercase);
			if(PlayState.SONG == null) throw "Song parsing failed!";
			PlayState.isStoryMode = false;
			PlayState.storyDifficulty = diffId;

			var directory = StageData.forceNextDirectory;
			LoadingState.loadNextDirectory();
			StageData.forceNextDirectory = directory;

			// @:privateAccess
			// if(PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
			// {
			// 	trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
			// 	Paths.freeGraphicsFromMemory();
			// }
			#if STRICT_LOADING_SCREEN
			if (!backend.ClientPrefs.data.strictLoadingScreen)
				LoadingState.prepareToSong();
			#end

			trace('CURRENT WEEK: ' + WeekData.getWeekFileName());
		}
		catch (e:Exception)
		{
			trace('ERROR! $e');
			UserErrorSubstate.makeMessage("Failed to load a song", '${e.message}\n\n${e.details()}');
			@:privateAccess {
				state.busy = false;
				state.letterSort.inputEnabled = true;
			}
			return;
		}

		#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
		LoadingState.loadAndSwitchState(new PlayState(), true);

		FlxG.sound.music.volume = 0;

		#if (MODS_ALLOWED && DISCORD_ALLOWED)
		DiscordClient.loadModRPC();
		#end
	}

	/**
	 * Base Game owns the Story Mode / Freeplay lore lock.
	 * A regular mod cannot disable this rule by supplying its own pack.json.
	 * A currently loaded mod may opt out with "IndependentMod": true.
	 */
	public static function loreLockEnabled():Bool
	{
		var basePack:Dynamic = null;
		var activePack:Dynamic = null;

		try
		{
			// Read Base Game directly: Paths.getTextFromFile("pack.json")
			// resolves the active mod first and is therefore not suitable here.
			basePack = haxe.Json.parse(sys.io.File.getContent("assets/basegame/pack.json"));
		}
		catch (e:Dynamic)
		{
			trace('[LoreLock] Could not read assets/basegame/pack.json: ' + e);
			return false;
		}

		var baseWantsLock:Bool =
			basePack != null
			&& Reflect.hasField(basePack, "lockStoryFreeplayUntilLore")
			&& Reflect.field(basePack, "lockStoryFreeplayUntilLore") == true;

		if (!baseWantsLock)
			return false;

		// Paths resolves pack.json from the currently active mod, if any.
		// A normal mod has no effect on the Base Game lock.
		if (Paths.fileExists("pack.json", TEXT))
		{
			try
			{
				activePack = Json.parse(Paths.getTextFromFile("pack.json"));
			}
			catch (e:Dynamic)
			{
				trace('[LoreLock] Could not read active pack.json: ' + e);
			}
		}

		var isIndependentMod:Bool =
			activePack != null
			&& Reflect.hasField(activePack, "IndependentMod")
			&& Reflect.field(activePack, "IndependentMod") == true;

		if (isIndependentMod)
		{
			trace('[LoreLock] Base Game lore lock bypassed by IndependentMod.');
			return false;
		}

		return true;
	}

	static function loreSaveKey():String
	{
		// Lore progress belongs to Base Game, not to whichever regular mod
		// happens to be active when the player views the lore.
		var packName:String = "default";
		try
		{
			var basePack:Dynamic =
				Json.parse(sys.io.File.getContent("assets/basegame/pack.json"));

			if (basePack != null && Reflect.hasField(basePack, "name"))
			{
				var parsedName:String = Std.string(Reflect.field(basePack, "name"));
				if (parsedName != null && parsedName.length > 0)
					packName = parsedName;
			}
		}
		catch (e:Dynamic)
		{
			trace('[LoreLock] Could not read Base Game pack name: ' + e);
		}

		packName = packName.split(" ").join("_");
		packName = packName.split("/").join("_");
		packName = packName.split("\\\\").join("_");
		return "pslice_lore_viewed_" + packName;
	}

	public static function hasViewedLore():Bool
	{
		if (!loreLockEnabled())
			return true;

		var value:Dynamic = Reflect.field(FlxG.save.data, loreSaveKey());
		return value == true;
	}

	public static function markLoreViewed():Void
	{
		if (!loreLockEnabled())
			return;

		Reflect.setField(FlxG.save.data, loreSaveKey(), true);
		FlxG.save.flush();
	}

	public static function weekIsLocked(name:String):Bool
	{
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		if (leWeek == null)
			return true;

		// Developer mode bypasses the pack's lore lock and normal week locks.
		if (backend.ClientPrefs.data.devMode)
			return false;

		if (loreLockEnabled() && !hasViewedLore())
			return true;

		return (!leWeek.startUnlocked
			&& leWeek.weekBefore != null
			&& leWeek.weekBefore.length > 0
			&& (!StoryMenuState.weekCompleted.exists(leWeek.weekBefore) || !StoryMenuState.weekCompleted.get(leWeek.weekBefore)));
	}

	public static function exitFreeplay()
	{
		BPMCache.instance.clearCache();
		Mods.loadTopMod();
		FlxG.signals.postStateSwitch.dispatch(); // ? for the screenshot plugin to clean itself
	}

	public inline static function openResetScoreState(state:FreeplayState, sng:FreeplaySongData, onScoreReset:() -> Void = null)
	{
		state.openSubState(new ResetScoreSubState(sng.songName, sng.loadAndGetDiffId(), sng.songCharacter, -1, onScoreReset));
	}

	public inline static function openGameplayChanges(state:FreeplayState)
	{
		if (!backend.ClientPrefs.data.devMode)
			return;

		state.openSubState(new GameplayChangersSubstate());
	}

	public static function loadDiffsFromWeek(songData:FreeplaySongData)
	{
		Mods.currentModDirectory = songData.folder;
		PlayState.storyWeek = songData.levelId; // TODO
		Difficulty.loadFromWeek();
	}

	public static function getDifficultyName()
	{
		return Difficulty.list[PlayState.storyDifficulty].toUpperCase();
	}

	public static function updateConductorSongTime(time:Float)
	{
		Conductor.songPosition = time;
	}
}
