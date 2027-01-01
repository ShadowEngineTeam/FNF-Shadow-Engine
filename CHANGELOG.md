# Changelog

## 0.11.0 - Unreleased

- Lua can use particle emitters, motion paths, camera and sprite filters, drawing, sprite effects, bars, slice, tiled and cloth sprites, controller rumble, gestures and sound panning
- Switched rendering to bgfx and removed the old OpenGL renderer
- Text, shapes and gradients are drawn on the GPU with NanoVG instead of on the CPU with Cairo
- `BitmapData.applyFilter` runs on the GPU, with inner and knockout glows and shadows
- Pixel fills, copies, color changes and masks run on the GPU too: the editors' interface, the chart waveform and flixel-addons' effects
- Added a Renderer option (Vulkan/Metal first, then OpenGL; also `SDL_LIME_BGFX_RENDERER`), and a renderer that can't start falls back to another, Vulkan before OpenGL on Windows; the web offers WebGPU or WebGL
- Added a Low Latency (NVIDIA Reflex) option, and desktop windows are high DPI
- Render Scale (Native, Quality, Balanced, Performance) replaces Downscale Game on mobile and is available on every platform
- Shaders are compiled ahead of time: in the preloader, in the mods menu when mods change and while a song loads, with a pop-up for any that fail
- Shader blends now come from OpenFL and flixel, ColorSwap and PsychCamera follow them
- Shader mods can use HLSL (`.hlsl`) as well as GLSL, with more file name endings
- Added a web build: assets download on demand, mods, Lua and videos work, touch devices get the touch controls, and mods, `modsList.txt` and saves are kept between visits (threaded unless built with `HXCPP_NO_WASM_PTHREADS`)
- The web build has ASTC, BC and PNG images, and downloads only the best ones the device supports
- The web build downloads the pause and offset songs when they are needed instead of at startup
- Fixed the web build on upright phones: the landscape prompt stays until it is used, the loading screen keeps its 1280x720 shape and the FPS counter fits the game
- F11 toggles fullscreen while the web build is loading too
- Added `env.txt` on Android and iOS to set environment variables before the game starts
- Added a fourth FPS counter mode with bgfx's stats, and a Debug Display option to pick the mode on iOS and the web
- Added a Screenshot key on desktop and the web (F10 by default)
- Repeated debug messages are counted instead of stacked
- New app icons
- System Info works on every platform, shows the GPU name and no longer shows VRAM
- Added an Unlocked Framerate option (desktop and Android)
- The game keeps running in the background when Auto Pause is off (the web build included), at 30 FPS while unfocused
- Updated hxluau to Luau 0.751 and libffi 3.8.2
- Switched hxcpp's GC to the generational one
- Linux uses mimalloc, except on 32-bit
- 32-bit Linux needs a CPU with SSE2 (Pentium 4, Athlon 64 or newer), like 32-bit Windows
- CPPIA mods can use the JIT on iOS when StikDebug or another tool turns it on for the game (on iOS 26 pick its `universal.js` script), and are interpreted otherwise
- Added a native crash handler, and escaped exceptions report what was thrown
- Crashes before the game window opens show a pop-up too, and crash logs name the version, system, GPU, state and mods
- A damaged save file is put aside and reset instead of crashing the game at every start
- Added new Tracy profiler calls
- Base Game synced with Funkin (stages, cutscenes, deaths, dialogue, Erect tempo changes, re-charts and more)
- Base Game textures re-encoded as BC7 and ASTC, and their pixels can be read, so pixel-perfect overlaps and `CoolUtil.dominantColor()` work on them
- Added Scroll Velocity events
- Added `.srt` subtitles for song lyrics and cutscenes, with karaoke syllables (`{\k}` tags), their own font and font colors, `game.subtitles` for scripts and a Subtitles option. Missed notes turn the karaoke red until the next hit
- Added a Naughtyness option
- Characters singing alongside the player hold their miss poses as long as the player does
- Added Vibration, Menu Vibration and Note Vibration options and `HapticUtil`, which also rumble gamepads and vibrates phones on the web where the browser allows it (Chrome on Android), and gamepad LEDs follow health, red on death and green on retry, for gamepads with an RGB LED
- Reworked the game over: it uses the playing character when it has death animations, and characters can set its camera offset and zoom with `gameover`
- Added fakeout deaths and the `onGameOverStart`, `onGameOverMusicStart` and `onGameOverConfirm` script calls
- GF and Nene react to combos and drops
- Updated receptor art with glow animations, aligned notes to it and centered middlescroll
- The timer sits at the top in both scroll directions
- Android and iOS start without the "Touch Here to Play" screen, only the web keeps it
- The web build has one loading screen from the download to the game, and needs far less memory to start, which closed the tab on phones
- The web build no longer leaves fullscreen when the game starts
- The title screen uses Funkin's "Press Enter to Begin" and "Tap to Begin" text
- Text cutscenes can be skipped with Escape, Back on Android or the touch P button
- Reworked the rating and combo pop-ups
- Added song mixes: a Freeplay mix picker with every mix's instrumental, a Mix dropdown in the chart editor, and the mix shown in Discord. Instrumentals and vocals are looked up by mix and Erect suffix, falling back to the plain ones
- Charts can carry instrumental and vocal offsets
- Set Camera Bopping takes an optional offset
- Weeks can set the story mode track list text with `tracklist`, and stages can set `girlfriend_scroll`
- Story menu week titles stack by their heights
- Health icons can be made of other icons (`images/icons/<name>.json`)
- OG note skins and splashes work in HSV mode
- Pixel splashes in the Note Splash Editor, and pixel note splashes centered on their strums
- Videos play with hxffmpeg instead of hxvlc and hxemvideo, and can be MKV
- Sounds can be opus, flac and wav too
- Chart editor waveforms read F32 audio
- Scripts' `FileSystem` and `File` are the engine's `backend.io` ones
- Image paths and directory listings are cached, so assets resolve faster
- Loading runs on a thread pool, parses atlas, stage, character and event JSON ahead of PlayState, and preloads stage characters and the images their scripts load
- Keys, gamepad buttons and touches are handled the moment they happen and judged at their exact time, and the hit window is checked at the time of the press, so low framerates no longer drop early hits or allow very late ones
- Touch controls are drawn by what was used last, so touch and keys can be mixed on one device
- A finger can swipe between hitbox lanes
- Added the `onPausePost`, `onResume` and `onResumePost` script calls, and `onPause` is also called when the game pauses in the background
- Added `FlxG.mouse.locked`, `movementX`, `movementY` and `onLockLost` for cameras that look around
- Scripts can show the extra touch button for songs with a mechanic (`needsExtraButton`)
- Songs are judged and drawn behind the audio device's buffer
- Songs and music stream while they play instead of being decoded whole, so they start at once and use less memory, and menu, pause and Freeplay preview music load without freezing the game
- Fixed characters made of several texture atlases (Boyfriend, sserafim) staying in GPU memory after the song, and the web build keeping the audio of every song played
- Fixed a crash when a song is left during the game over screen, and Discord RPC leaving threads running
- Fixed the Character Editor having no stage on the web when opened from a song
- Lua and HScript errors name the script, the line, the function and what was null instead of only "Null Object Reference" or "Null Function Pointer"
- HScript supports regular expressions, map comprehensions and enum values without the enum's name, and setting a variable of the state by its name changes it
- Fixed Lua's `getDataFromSave` always giving the default, and `isRunning`, `getRunningScripts`, `callScript`, `removeLuaScript`, `removeHScript`, `getGlobalFromScript`, `setGlobalFromScript`, `setSoundVolume` and the camera shader functions failing
- Fixed `onSpawnNote` scripts finding the next note in `unspawnNotes` instead of the one that spawned, hold splashes staying behind when a script moves the strums to another camera, and red and green note splashes in charts without custom note colors
- Fixed pixel note splashes sitting off their strums with RGB notes disabled
- Fixed mixed up frames in the pixel note splashes
- Fixed hold splashes animating too fast while their strum moves
- Fixed characters and stages not being preloaded in builds with ASTC or BC images, and folders of images never being preloaded
- Fixed songs playing the normal vocals over the Erect instrumental when the Erect vocals are in one file
- Fixed characters made of a texture atlas and a sprite sheet, such as Pico, failing to load the second time
- Fixed the snow in the Christmas stages showing missing textures
- Removed base game files nothing uses
- Fixed Lua's `callMethod` without arguments, `runHaxeCode` ignoring its variables after the first call, and Lua functions doing nothing in coroutines
- Fixed script sounds jumping to full volume in songs without vocals, and conversations without typing sounds crashing the game
- Fixed scripts in `substatescripts/` never loading, as they were looked for as `subPauseSubState` instead of `PauseSubState`
- Fixed Lua's sound, tween, timer and sprite functions using the state of the newest script instead of the open one, `onVideoFinished` going to the newest script, and song functions failing while a submenu is open
- Mods made for Psych Engine 0.6.3 work better: settings and classes by their old names (`ClientPrefs.downScroll`, `Note`), `camFollowPos`, `healthBarBG`, `timeBarBG`, `sicks` and the like, `debugPrint` with more texts, `colorSwap`, and putting objects in order with the HUD
- Note skins and splashes outside of `noteSkins/` and `noteSplashes/` keep their own colors, as they did before 0.7, and a mod's `images/NOTE_assets.png` and `images/noteSplashes.png` replace the default ones again
- Added the Lua functions of Psych Engine 1.0: `setCameraScroll`, `addCameraScroll`, `getCameraScrollX/Y`, `setCameraFollowPoint`, `addCameraFollowPoint`, `getCameraFollowX/Y`, `loadMultipleFrames`, `updateScoreText`, `makeFlxAnimateSprite`, `loadAnimateAtlas`, custom substates, new arguments of older functions, and the `deaths`, `totalPlayed`, `totalNotesHit`, `modFolder`, `scoreZoom`, `loadedSongName` and `loadedSongPath` variables. Achievement and translation functions exist, but do nothing
- Added `changeNoteSkin` and `setSongTime` to Lua
- Added to Lua: ghost trails (`makeLuaTrail`, also behind texture atlas characters), endless backgrounds (`makeLuaBackdrop`, `setVelocity`), slanted sprites (`makeSkewedLuaSprite`), typed text (`makeLuaTypeText`, `startTypeText`, `resetTypeText`, `skipTypeText`, `onTypeTextCompleted`) and music visualizers (`makeLuaVisualizer`)
- Added to Lua: `setLuaVideoTime`, `setLuaVideoLooped`, and picking and reading the audio and subtitle tracks of videos
- Added to Lua: the title, position, size, borders and fullscreen of the window, `vibrate` and `vibratePattern`, the battery, and the clipboard
- Added to Lua: the device (`getDeviceModel`, `getPlatformName`, `getDeviceFormFactor`, `isChromebook`, `isDeXMode`, `isGooglePlayOnPC`, `getSystemLanguage`), the accelerometer and gyroscope (`getSensorData`), the controller light (`setGamepadLight`), `vibrateRamp`, `setScreenTimeout`, `openURL` for web pages, `assignSubtitles`, and pie dials, radial gauges and star fields (`makeLuaPieDial`, `makeLuaRadialGauge`, `makeLuaStarField`)
- Lua has the libraries of LuaJIT: all of `io`, `os`, `bit` and `package`, `require`, `loadstring`, `load`, `loadfile`, `dofile`, `collectgarbage`, `string.dump`, `debug.sethook` and more of `debug`
- A mod can have a `data/global.hx` (or `.lua`) that runs all the time, like the scripts in `data/global/`, and these get `onUpdate`, `onUpdatePost`, `onStepHit`, `onBeatHit` and `onSectionHit` too
- Fixed global scripts not starting or stopping when their mod is turned on or off
- `isRooted` and `isCharging` work
- `ClientPrefs.downScroll` and every other setting work without `data` in HScript too
- `setObjectOrder` puts an object right where another one is instead of leaving both in the same place
- Fixed `startTween` without options
- Removed `onNew` and `onNewPost`, which were called before any script was loaded
- Fixed closing a submenu erasing the song scripts' static variables and global callbacks, and the Lua script of a scripted substate not getting its callbacks and running on after it closes
- Fixed global scripts: `createGlobalCallback` crashed in them, HScript ones never got `onDestroy`, and their errors were hidden
- Fixed `switchScriptedState` and `openScriptedSubState` cutting the last letter of names without an extension, `addLuaScript`, `addHScript` and `removeHScript` never finding a script named without its extension, `isRunning` saying yes for closed scripts, and HScript's `anyGamepadPressed` returning nothing
- Lua's `callMethod` and `instanceArg` find sprites, texts and other objects made by scripts
- Fixed memory kept by Lua scripts that close themselves or fail to load, by `runHaxeCode`, by HScript classes, by `makeLuaCamera` and by the vocals of each song
- Added live sound filters (low/high/band-pass, notch, EQ, shelves, delay, reverb) and loudness for scripts: `addSoundFilter`, `setSoundFilter`, `getSoundFilter`, `removeSoundFilter`, `getSoundPeak` in Lua and `backend.audio.SoundEffects` in HScript
- Reworked the mods menu: mods are imported as zip, 7z, rar or tar archives (with a file picker on iOS), unpacked a file at a time, mods can be deleted, the mods folder button moved there, and mod icons can be animated GIF or WebP (`pack.gif`, `pack.webp`)
- Fixed doubled vocals and stacked song sync threads
- Fixed vocals playing after leaving PlayState
- Fixed a crash on ghost-tap misses
- Fixed the accuracy being too high after turning botplay off in the middle of a song, and in practice mode
- Fixed Nene's speaker visualizer
- Visualizers follow the volume of the game, and the one it has in the volume mixer of Windows and Linux, or of the device on macOS, iOS and Android
- Fixed the oversized BF in Graphics options
- Fixed image paths on case-sensitive file systems
- Fixed chart editor test play pop-ups, hold splashes and offsets
- Fixed the pause menu resuming by itself during lag
- Fixed Enable All and Disable All in the mods menu taking the same click
- Fixed Lua errors with a `%` in their message
- Fixed the Freeplay mix picker not showing in the web build: the embedded assets only listed files, never the mix folders in them
- Fixed asset paths in a different case than the file (`Images/Foo.PNG`) not being found among the embedded and on-demand assets, as the web and Linux have case-sensitive paths
- The web page now keeps the F keys from the browser while the game is open: F3 toggles the FPS counter on the web as everywhere else, instead of 3, and F11 toggles fullscreen. Also blocks pinch zoom and pull to refresh on mobile browsers, and in fullscreen Chromium locks the keyboard to the game (needs the new lime web template)
- Fixed Erect and Nightmare being offered by weeks and Freeplay songs that have no chart for them: Story mode keeps the ones every song of the week has, Freeplay the ones the selected song has
- EReg uses PCRE2's JIT
- Final builds are stripped and link-time optimized
- New iOS app icon
- Fixed memory leaks when typing and when leaving a menu while something flickers, a crash with broken font files, and sprites leaving their group when they are added to a state
- HScript can import far more: typedefs (`FlxGroup`, `FlxSignal`, `FlxEmitter`...), lime's enums and types, and `openfl.desktop`, `openfl.filesystem`, `openfl.globalization`, `openfl.sensors`, `flixel.addons.ui` and the Tiled, Ogmo and Pex loaders. Lua finds typedefs too
- Fixed `new FlxPoint()` and other abstracts being empty or crashing in HScript, their methods missing, constants like `FlxSort.ASCENDING` and `Event.CHANGE` being null, and `FlxColor` missing functions
- Fixed a crash when a song ends after a script left it for another state
- Fixed mods whose folders or files don't match the case the game looks for on iOS, like `data/Null-and-Void`
- Fixed HScript classes not overriding functions that the class they extend only inherits (`update` in a `FlxBackdrop`, `beatHit` in a state...), and `super.update()` crashing there. They can extend `FlxVideoSprite` too
- HScript can read and change lime's typed arrays with `[]`
- HScript errors say what is wrong in plain words, show the line with a `^` under it and suggest the name or import that was probably meant
- HScript supports interfaces, abstract classes, `static var` in functions, own iterators, patterns inside of patterns, enum functions like `getName()`, and `Std` and `Type` with its own classes and enums
- Lua finds constants like `FlxSort.ASCENDING` and `Event.CHANGE`, and the fields and functions of a `FlxPoint` like `velocity.length`
- Added CPPIA mods: compiled Haxe, turned into machine code where the device allows it (JIT). Shadow Code, an editor for them, comes with the desktop and web builds and is an app of its own on Android and iOS ([ShadowCode](https://github.com/ShadowEngineTeam/ShadowCode)), and `stubs/mod.hxml` builds them without it. Errors have the files and lines of the mod
- The classes of the touch controls and `DiscordClient` exist on every platform for mods, and do nothing where they aren't used. CPPIA mods can check the engine's features, like `#if FEATURE_DISCORD_RPC`
- Android: older versions have to be uninstalled before this one can be installed, which deletes their mods and saves, so make a copy of the game's folder first. The game shares its user with Shadow Code now, and Android doesn't allow changing that in an update
- Text fields type what the keyboard layout really types, like `;`, `ş`, `İ` and everything with AltGr, instead of the US layout's characters. Clicking anywhere in a field puts the cursor at the closest gap between two characters
- The menu letters, `vcr.ttf` and `pixel.otf` have the Latin and Cyrillic letters of Europe's languages, like `Ğ`, `ł`, `ő` and `Ж`. Accented and other letters that `pixel.otf` had wrong are redrawn, and letters that a mod's font doesn't have come from `vcr.ttf`
- The menu letters are a texture atlas in `images/alphabet`. An `alphabet.png` or `alphabet.xml` of a mod still works
- Every key of every keyboard layout can be a keybind of its own, like `Ş`, `Ü`, `ß`, `#`, `*` and AltGr. Symbol keys no longer count as number keys, and on the web a key is the same with and without Shift
- PS5, Switch and MFi controllers show the names of their own buttons, like PS4 and Xbox ones. `□` and `△` are menu letters and in `vcr.ttf`, instead of the `alphabet_playstation` image
- Fixed the volume bar being empty and the Week Editor not finding the base game's images in builds with BC or ASTC images

## 0.10.0 - Unreleased

- New framerate design (moveable, behind cursor)
- Overhauled custom classes/states support, added state redirect
- Per-animation flipX/flipY support for characters
- Added V-Slice character JSON detector
- Fixed memory leak caused by luaDebugCam
- Fixed FPS counter camera and desktop editor playstate
- Fixed iOS for real this time
- Fixed dragging issue
- Fixed error logs in hscript and addTextToDebug
- Fixed float imprecision
- Added Tracy profiler support
- Improved cleaning memory
- Improved hscript a bit
- Use Native File System for Mobile instead of relaying in OpenFL
- Added `startLuasNamed`
- Added TITLE_IOS
- Added iOS simulator building (main only)
- Enabled hxdiscord_rpc IO thread
- Updated some haxelib refs
- Updated gamemode config
- Updated touchpad assets
- Base Game has been added
- Enabled videos for the iOS simulator
- Sound extensions limited to ogg and mp3 for now
- HScript improvements a bit
- Fixed score popup memory leak
- `gf-empty` character replaces the transparent 1x1 girlfriend placeholder
- Fixed MemoryCounter build on MinGW

## 0.9.0 - 2026-05-20

- Switched hxluajit with hxluau (we are so roblox yes)
- Switched SScript with ShadowScript (hscript-improved fork)
- Overhauled flixel and openfl to use Funkin ones
- Updated V-Slice codes
- Fixed iOS (yet again) (maybe not?)
- Added scripted states for empty state shit idk
- Added ShadowCamera to fix blends
- Game now uses SDL3 (bugs for mobile mostly fixed and main loop is now nanoseconds delta time)
- New LuaAPI

## 0.7.0 - 2026-02-24

- Switched Scoring system fixed score to PBOT1
- Added Graphic null check and improved bitmap caching
- Made Sound Tray modable again
- Updated Haxelibs (mostly Lime fixes eg ANGLE)
- Erect song events (`events-erect.json`) support
- Added Play Animation to Chart Editor events
- Band-aid fix for ResultsScreen
- Removed V-Slice events for now
- Assets folder is a submodule now
- `forcePixelStage` renamed to `usePixelTextures`
- Removed HiDPI fixes for Windows
- Package name changed to `org.shadowengineteam.fnf`
- Save folder changed from `FNF-SE` to `ShadowEngineTeam`
- Switched S3TC to BPTC, supporting all BC GPU textures

## 0.6.0 - 2026-02-07

- HSV support (as an option) and pixel note splashes and hold splashes
- Mobile Controls under `MOBILE_CONTROLS_ALLOWED` compile flag
- IMusicState interface
- `openfl_dpi_aware` to fix mobile compatibility
- Emergency buttons (Shift + F4 for Main Menu, Shift + F5 for reset the state)
- Alternative file extension support for HScript files
- Undo, redo, and note skin preview in ChartingState
- Keystore keygen for Android
- GPU texture scripts and execution
- Downscale Game option for Android
- Alternative name for mobile
- Kade Engine clap and snap sounds in ChartingState
- Controller support improvements
- Game now uses ANGLE for rendering
- Renamed compile flags for more reasonable `#if` macros and `project.hxp`
- Refactored Editor UI and removed FNF-Modcharting-Tools
- Updated GPU texture handling (premultiply in GPU texture instead of shader)
- Split `library_shadows` for each work and updated references

## 0.4.5 - 2026-01-15

Several bug fixes. [Check tag differences from 0.4.4](https://github.com/FNF-SE/FNF-Shadow-Engine/compare/0.4.4...0.4.5).

## 0.4.4 - 2026-01-11

- Fixed Test Erect (forgot to add erect stage)
- Fixed Touch Here To Play
- Fixed SustainSplash for pixel
- Fixed CustomSubstate
- Reverted GC stuff
- Use alternative name for mobile
- Use Kade Engine clap and snap in ChartingState
- Added keystore keygen for Android
- Added alternative file extension support for hscript files
- Added emergency buttons (Shift + F4 for Main Menu, Shift + F5 for reset the state)
- Implemented undo, redo and note skin preview in ChartingState

## 0.4.0 - 2025-12-28

- Added `flixel-animate` with lua functions
- Added Erect and Nightmare difficulties
- Added 32-Bit's support globally
- Added NotesSubstate
- Fixed Video Cutscenes for lua, ControlsSubstate crash and iOS crash
- Removed ShadowBuildField due to our versioning system
- Unembedded Preloader and Soundtray assets for mods
- Rewrited Audio stuff with VS Camellia/CNE Audio stuff
- Some GC rewrite
- Sustain and SustainSplash rework
- SE Icon rework (mostly for mobile)
- FPS Counter rework
- FileSystem Overhaul (SE can check OpenFL assets in FileSystem codes, no more CopyState for mobile)

## 0.3.0 - 2025-11-11

- Removed more leftovers from GHR (Gacha Horror Recreation)
- Switched XML to HXP in the project file and added welcoming
- Added per-frame icon support (un-hardcoded icon splitting, winning icons supported)
- Added more V-Slice features
- Un-GPU'd texture pixel assets
- Fixed sRGB for S3TC
- Changed default note binds from WASD to DFJK
- Added state and substate scripting support
- Backwards compatibility fixes
- Rewrote Memory class to show exact game memory usage
- Switched from linc_luajit to hxluajit
- Improved shader handling (mostly for macOS)
- Slightly better mobile support

## 0.2.1 - 2025-10-19

- Remove leftovers from GHR (Gacha Horror Recreation)
- Added missing things from Psych
- Mobile Controls and Android changes (folder now at Android/data, see Options)
- Remove embedding code
- Some JSON formatting
- Added including all classes as possible macro
- Added our icon!!

## 0.2.0 - 2025-10-19

First release.
