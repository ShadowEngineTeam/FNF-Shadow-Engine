package backend;

#if FEATURE_DISCORD_RPC
import Sys.sleep;
import lime.app.Application;
import hxdiscord_rpc.Discord;
import hxdiscord_rpc.Types;

class DiscordClient
{
	public static var isInitialized:Bool = false;
	/** Goes up at every start and stop, which ends the thread of the one before. */
	private static var session:Int = 0;
	private static final _defaultID:String = "1482658467125661818";
	public static var clientID(default, set):String = _defaultID;
	private static var presence:DiscordRichPresence = #if (hxdiscord_rpc > "1.2.4") new DiscordRichPresence(); #else DiscordRichPresence.create(); #end

	public static function check()
	{
		if (ClientPrefs.data.discordRPC)
		{
			if (!isInitialized)
				initialize();
		}
		else if (isInitialized)
			shutdown();
	}

	public static function prepare()
	{
		if (!isInitialized && ClientPrefs.data.discordRPC)
			initialize();

		Application.current.window.onClose.add(function()
		{
			if (isInitialized)
				shutdown();
		});
	}

	public dynamic static function shutdown()
	{
		session++;
		Discord.Shutdown();
		isInitialized = false;
	}

	public static function initialize()
	{
		var discordHandlers:DiscordEventHandlers = #if (hxdiscord_rpc > "1.2.4") new DiscordEventHandlers(); #else DiscordEventHandlers.create(); #end
		discordHandlers.ready = cpp.Function.fromStaticFunction(DiscordCallbacks.onReady);
		discordHandlers.disconnected = cpp.Function.fromStaticFunction(DiscordCallbacks.onDisconnected);
		discordHandlers.errored = cpp.Function.fromStaticFunction(DiscordCallbacks.onError);
		Discord.Initialize(clientID, cpp.RawPointer.addressOf(discordHandlers), #if (hxdiscord_rpc > "1.2.4") false #else 1 #end, null);

		if (!isInitialized)
			trace("(Discord) Client initialized");

		final thisSession:Int = ++session;
		sys.thread.Thread.create(() ->
		{
			while (session == thisSession)
			{
				#if DISCORD_DISABLE_IO_THREAD
				Discord.UpdateConnection();
				#end
				Discord.RunCallbacks();

				// Wait 0.5 seconds until the next loop...
				Sys.sleep(0.5);
			}
		});
		isInitialized = true;
	}

	public static function changePresence(?details:String = 'In the Menus', ?state:Null<String>, ?smallImageKey:String, ?hasStartTimestamp:Bool,
			?endTimestamp:Float)
	{
		var startTimestamp:Float = 0;
		if (hasStartTimestamp)
			startTimestamp = Date.now().getTime();
		if (endTimestamp > 0)
			endTimestamp = startTimestamp + endTimestamp;

		presence.details = details;
		presence.state = state;
		presence.largeImageKey = 'icon';
		presence.largeImageText = "Version: " + states.MainMenuState.shadowEngineVersion;
		presence.smallImageKey = smallImageKey;
		// Obtained times are in milliseconds so they are divided so Discord can use it
		presence.startTimestamp = Std.int(startTimestamp / 1000);
		presence.endTimestamp = Std.int(endTimestamp / 1000);
		updatePresence();

		// trace('Discord RPC Updated. Arguments: $details, $state, $smallImageKey, $hasStartTimestamp, $endTimestamp');
	}

	public static function updatePresence()
		Discord.UpdatePresence(cpp.RawConstPointer.addressOf(presence));

	public static function resetClientID()
		clientID = _defaultID;

	private static function set_clientID(newID:String)
	{
		var change:Bool = (clientID != newID);
		clientID = newID;

		if (change && isInitialized)
		{
			shutdown();
			initialize();
			updatePresence();
		}
		return newID;
	}

	#if (FEATURE_MODS && FEATURE_DISCORD_RPC)
	public static function loadModRPC()
	{
		var pack:Dynamic = Mods.getPack();
		if (pack != null && pack.discordRPC != null && pack.discordRPC != clientID)
		{
			clientID = pack.discordRPC;
			trace('(Discord) Changing clientID to $clientID');
		}
	}
	#end

	#if FEATURE_LUA
	public static function addLuaCallbacks(funk:psychlua.FunkinLua)
	{
		funk.set("changeDiscordPresence", function(details:String, state:Null<String>, ?smallImageKey:String, ?hasStartTimestamp:Bool, ?endTimestamp:Float)
		{
			changePresence(details, state, smallImageKey, hasStartTimestamp, endTimestamp);
		});

		funk.set("changeDiscordClientID", function(?newID:String = null)
		{
			if (newID == null)
				newID = _defaultID;
			clientID = newID;
			trace('(Discord) Changing clientID to $newID');
		});
	}
	#end
}

/**
 * Private because scripts can't call functions that take C pointers, and Haxe doesn't make private classes scriptable.
 */
private class DiscordCallbacks
{
	public static function onReady(request:cpp.RawConstPointer<DiscordUser>):Void
	{
		var requestPtr:cpp.Star<DiscordUser> = cpp.ConstPointer.fromRaw(request).ptr;

		if (Std.parseInt(cast(requestPtr.discriminator, String)) != 0) // New Discord IDs/Discriminator system
			trace('(Discord) Connected to User (${cast (requestPtr.username, String)}#${cast (requestPtr.discriminator, String)})');
		else // Old discriminators
			trace('(Discord) Connected to User (${cast (requestPtr.username, String)})');

		DiscordClient.changePresence();
	}

	public static function onError(errorCode:Int, message:cpp.ConstCharStar):Void
	{
		trace('(Discord) Error ($errorCode: ${cast (message, String)})');
	}

	public static function onDisconnected(errorCode:Int, message:cpp.ConstCharStar):Void
	{
		trace('(Discord) Disconnected ($errorCode: ${cast (message, String)})');
	}
}
#else
/**
 * Does nothing where Discord isn't available, so mods that use it work on every platform.
 */
class DiscordClient
{
	public static var isInitialized:Bool = false;
	public static var clientID:String = '';

	public static function check():Void {}

	public static function prepare():Void {}

	public dynamic static function shutdown():Void {}

	public static function initialize():Void {}

	public static function changePresence(?details:String = 'In the Menus', ?state:Null<String>, ?smallImageKey:String, ?hasStartTimestamp:Bool,
		?endTimestamp:Float):Void {}

	public static function updatePresence():Void {}

	public static function resetClientID():Void {}

	#if FEATURE_MODS
	public static function loadModRPC():Void {}
	#end

	#if FEATURE_LUA
	public static function addLuaCallbacks(funk:psychlua.FunkinLua):Void {}
	#end
}
#end
