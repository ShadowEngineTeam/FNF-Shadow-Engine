package psychlua;

import lime.system.Clipboard;
import lime.system.PowerState;
import lime.system.System as LimeSystem;
import lime.ui.Window;
import sys.io.FileOutput;

/** The window, the device, and what is behind Lua's `os` and `io`. */
class SystemFunctions
{
	public static function implement(funk:FunkinLua)
	{
		funk.set("setWindowTitle", (title:String) -> window.title = title);
		funk.set("getWindowTitle", () -> window.title);
		funk.set("setWindowPosition", (x:Int, y:Int) -> window.move(x, y));
		funk.set("getWindowX", () -> window.x);
		funk.set("getWindowY", () -> window.y);
		funk.set("setWindowSize", (width:Int, height:Int) -> window.resize(width, height));
		funk.set("getWindowWidth", () -> window.width);
		funk.set("getWindowHeight", () -> window.height);
		funk.set("setWindowFullscreen", (fullscreen:Bool) -> FlxG.fullscreen = fullscreen);
		funk.set("isWindowFullscreen", () -> FlxG.fullscreen);
		funk.set("setWindowBorderless", (borderless:Bool) -> window.borderless = borderless);
		funk.set("getScreenResolutionX", () -> Std.int(window.display?.bounds.width ?? 0));
		funk.set("getScreenResolutionY", () -> Std.int(window.display?.bounds.height ?? 0));

		funk.set("vibrate", (?duration:Float = 0.1, ?amplitude:Float = 0.5, ?sharpness:Float = 1, ?period:Float = 0) ->
			HapticUtil.vibrate(period, duration, amplitude, sharpness));
		funk.set("vibratePattern", (durations:Array<Float>, amplitudes:Array<Float>, ?sharpnesses:Array<Float>) ->
			HapticUtil.vibratePattern(durations, amplitudes, sharpnesses));

		funk.set("getBatteryPercent", () -> LimeSystem.getPowerInfo()?.percent ?? -1);
		funk.set("isBatteryCharging", () -> LimeSystem.getPowerInfo()?.state == PowerState.CHARGING);
		funk.set("getClipboard", () -> Clipboard.text ?? '');
		funk.set("setClipboard", (text:String) -> Clipboard.text = text);
	}

	static var window(get, never):Window;

	static function get_window():Window
		return FlxG.stage.window;

	/** Lua's own `os` and `io`, which Luau leaves out. `LIBRARIES` takes the functions this sets, so scripts only see the libraries. */
	public static function implementLibraries(funk:FunkinLua):Void
	{
		funk.set("__getenv", (name:String) -> Sys.getEnv(name));
		funk.set("__execute", (command:String) -> command == null ? 1 : Sys.command(command));
		// After this frame, as closing destroys the script that called this
		funk.set("__exit", (?code:Int = 0) -> FlxG.signals.postUpdate.addOnce(() -> LimeSystem.exit(code)));
		funk.set("__remove", (path:String) -> attempt(path, () -> sys.FileSystem.isDirectory(path) ? sys.FileSystem.deleteDirectory(path) : sys.FileSystem.deleteFile(path)));
		funk.set("__rename", (path:String, newPath:String) -> attempt(path, () -> sys.FileSystem.rename(path, newPath)));
		funk.set("__tmpname", () -> haxe.io.Path.join([Sys.getEnv('TMPDIR') ?? Sys.getEnv('TEMP') ?? '/tmp', 'lua_${FlxG.random.int(0, 0x7FFFFFFE)}']));
		funk.set("__popen", function(command:String):String
		{
			#if desktop
			final process:sys.io.Process = new sys.io.Process(command);
			final output:String = process.stdout.readAll().toString();
			process.close();
			return output;
			#else
			return null;
			#end
		});
		funk.set("__read", (path:String) -> sys.FileSystem.exists(path) && !sys.FileSystem.isDirectory(path) ? sys.io.File.getContent(path) : null);

		// Local, as a script that ends closes the files it left open
		funk.addLocalCallback("__openOutput", function(path:String, mode:String):Dynamic
		{
			try
			{
				funk.openFiles.push(switch (mode)
				{
					case 'a': sys.io.File.append(path);
					case 'r': sys.io.File.update(path);
					default: sys.io.File.write(path);
				});
				return funk.openFiles.length - 1;
			}
			catch (e:Dynamic)
				return '$path: can not be written';
		});
		funk.addLocalCallback("__write", (file:Int, text:String) -> funk.openFiles[file].writeString(text));
		funk.addLocalCallback("__flush", (file:Int) -> funk.openFiles[file].flush());
		funk.addLocalCallback("__seek", (file:Int, position:Int) -> funk.openFiles[file].seek(position, SeekBegin));
		funk.addLocalCallback("__close", function(file:Int):Void
		{
			funk.openFiles[file].close();
			funk.openFiles[file] = null;
		});
	}

	/** Nothing when it worked, or else what Lua's functions return after nil. */
	static function attempt(path:String, run:Void->Void):String
	{
		if (!sys.FileSystem.exists(path))
			return '$path: No such file or directory';
		try
			run()
		catch (e:Dynamic)
			return '$path: $e';
		return null;
	}

	public static function closeFiles(files:Array<FileOutput>):Void
	{
		for (file in files)
			file?.close();
		files.resize(0);
	}

	/** What LuaJIT had and Luau does not. */
	public static final LIBRARIES:String = "
		local function take(name) local f = getfenv()[name] getfenv()[name] = nil return f end
		local read, openOutput, writeOutput, flush, seek, close, popen = take('__read'), take('__openOutput'), take('__write'), take('__flush'), take('__seek'), take('__close'), take('__popen')
		local remove, rename = take('__remove'), take('__rename')
		local function result(problem) if problem then return nil, problem, 1 end return true end

		os.getenv, os.execute, os.exit, os.tmpname = take('__getenv'), take('__execute'), take('__exit'), take('__tmpname')
		os.remove = function(path) return result(remove(path)) end
		os.rename = function(path, new) return result(rename(path, new)) end
		os.setlocale = function() return 'C' end

		local File = {}
		File.__index = File
		File.__tostring = function(self) return self.closed and 'file (closed)' or 'file ('..self.path..')' end

		local function readOne(self, format)
			local text, position = self.text, self.position
			if type(format) == 'number' then
				if position > #text and format > 0 then return nil end
				self.position = math.min(position + format, #text + 1)
				return text:sub(position, position + format - 1)
			end
			format = (format or 'l'):gsub('^%*', '')
			local kind = format:sub(1, 1)
			if kind == 'a' then
				self.position = #text + 1
				return text:sub(position)
			elseif kind == 'n' then
				local from, to = text:find('^%s*[+-]?[%w%.]+', position)
				if not from then return nil end
				self.position = to + 1
				return tonumber(text:sub(from, to))
			end
			if position > #text then return nil end
			local stop = text:find('\\n', position, true) or #text + 1
			self.position = stop + 1
			local line = text:sub(position, kind == 'L' and stop or stop - 1)
			return kind == 'L' and line or (line:gsub('\\r$', ''))
		end

		function File:read(...)
			if self.closed then error('attempt to use a closed file', 2) end
			if not self.readable then return nil, self.path..': not opened for reading', 9 end
			if self.changed then
				flush(self.output)
				self.text, self.changed = read(self.path) or '', false
			end
			if (...) == nil then return readOne(self) end
			local results = {}
			for i, format in {...} do
				results[i] = readOne(self, format)
				if results[i] == nil then break end
			end
			return unpack(results, 1, select('#', ...))
		end
		function File:lines(format) return function() return self:read(format) end end
		function File:write(...)
			if self.closed then error('attempt to use a closed file', 2) end
			if not self.output then return nil, self.path..': not opened for writing', 9 end
			for _, value in {...} do
				value = tostring(value)
				writeOutput(self.output, value)
				self.position += #value
			end
			self.changed = true
			return self
		end
		function File:seek(whence, offset)
			whence, offset = whence or 'cur', offset or 0
			if self.changed then
				flush(self.output)
				self.text, self.changed = read(self.path) or '', false
			end
			local base = whence == 'set' and 1 or whence == 'end' and #self.text + 1 or self.position
			self.position = math.max(1, base + offset)
			if self.output then seek(self.output, self.position - 1) end
			return self.position - 1
		end
		function File:flush() if self.output then flush(self.output) end return self end
		function File:setvbuf() return true end
		function File:close()
			if self.output and not self.closed then close(self.output) end
			self.closed = true
			return true
		end

		io = {}
		io.open = function(path, mode)
			mode = (mode or 'r'):gsub('b', '')
			local kind, both = mode:sub(1, 1), mode:find('+', 1, true) ~= nil
			local text = kind ~= 'w' and read(path) or nil
			if kind == 'r' and not text then return nil, path..': No such file or directory', 2 end
			local output
			if kind ~= 'r' or both then
				output = openOutput(path, kind)
				if type(output) == 'string' then return nil, output, 13 end
			end
			text = text or ''
			return setmetatable({path = path, text = text, position = kind == 'a' and #text + 1 or 1, output = output, readable = kind == 'r' or both}, File)
		end
		io.popen = function(command)
			local text = popen(command)
			if not text then return nil, 'not supported on this platform', 1 end
			return setmetatable({path = command, text = text, position = 1, readable = true}, File)
		end
		io.lines = function(path, format)
			local file, problem = io.open(path)
			if not file then error(problem, 2) end
			return file:lines(format)
		end
		io.close = function(file) return file:close() end
		io.type = function(file) return getmetatable(file) == File and (file.closed and 'closed file' or 'file') or nil end
		io.write = function(...) local parts = {...} for i, value in parts do parts[i] = tostring(value) end print(table.concat(parts)) end
		io.read = function() return nil end

		local function signed(n) return n >= 2147483648 and n - 4294967296 or n end
		bit = {}
		for name, run in pairs(bit32) do bit[name] = function(...) return signed(run(...)) end end
		bit.tobit = function(n) return signed(bit32.band(n)) end
		debug.getinfo = function(level)
			local source, line, name = debug.info(type(level) == 'number' and level + 1 or level, 'sln')
			return {source = '@'..source, short_src = source, currentline = line, name = name}
		end
		collectgarbage = function(option) return option == 'count' and gcinfo() or 0 end
	";
}
