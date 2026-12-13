package mobile.backend;

/**
 * A storage class for mobile.
 * @author Karim Akra and Homura Akemi (HomuHomu833)
 */
class StorageUtil
{
	public static function getStorageDirectory():String
		return #if mobile haxe.io.Path.addTrailingSlash(#if android getAndroidStorageDirectory() #elseif ios lime.system.System.documentsDirectory #else lime.system.System.applicationStorageDirectory #end) #elseif webassembly "/home/web_user/" #else Sys.getCwd() #end;

	#if android
	static function storagePreferencePath():String
		return haxe.io.Path.addTrailingSlash(lime.system.System.applicationStorageDirectory) + "useExternal.txt";

	static function androidDirectory(external:Bool):String
		return external ? "/sdcard/.ShadowEngine" : AndroidContext.getExternalFilesDir();

	static function usesExternalStorage():Bool
	{
		final path:String = storagePreferencePath();
		return sys.FileSystem.exists(path) && sys.io.File.getContent(path).trim().toLowerCase() == "true";
	}

	static function getAndroidStorageDirectory():String
		return androidDirectory(usesExternalStorage());

	public static function setExternalStorage(enabled:Bool):Void
	{
		final previous:String = Sys.getCwd();
		final previousSetting:Bool = usesExternalStorage();
		final directory:String = haxe.io.Path.addTrailingSlash(androidDirectory(enabled));
		try
		{
			if (!sys.FileSystem.exists(directory))
				sys.FileSystem.createDirectory(directory);
			FileSystem.setCwd(directory);
			sys.io.File.saveContent(storagePreferencePath(), Std.string(enabled));
		}
		catch (error:haxe.Exception)
		{
			FileSystem.setCwd(previous);
			ClientPrefs.data.useExternalStorage = previousSetting;
			CoolUtil.showPopUp('Could not switch storage to $directory\n${error.message}', 'Storage error');
		}
	}

	public static function requestPermissions():Void
	{
		if (AndroidVersion.SDK_INT >= AndroidVersionCode.TIRAMISU)
			AndroidPermissions.requestPermissions([
				'READ_MEDIA_IMAGES',
				'READ_MEDIA_VIDEO',
				'READ_MEDIA_AUDIO',
				'READ_MEDIA_VISUAL_USER_SELECTED'
			]);
		else
			AndroidPermissions.requestPermissions(['READ_EXTERNAL_STORAGE', 'WRITE_EXTERNAL_STORAGE']);

		if (!AndroidEnvironment.isExternalStorageManager())
			AndroidSettings.requestSetting('MANAGE_APP_ALL_FILES_ACCESS_PERMISSION');

		if ((AndroidVersion.SDK_INT >= AndroidVersionCode.TIRAMISU
			&& !AndroidPermissions.getGrantedPermissions().contains('android.permission.READ_MEDIA_IMAGES'))
			|| (AndroidVersion.SDK_INT < AndroidVersionCode.TIRAMISU
				&& !AndroidPermissions.getGrantedPermissions().contains('android.permission.READ_EXTERNAL_STORAGE')))
			CoolUtil.showPopUp('If you accepted the permissions you are all good!' + '\nIf you didn\'t then expect issues' + '\nPress OK to see what happens',
				'Notice!');

		final directory:String = getStorageDirectory();
		try
		{
			if (!sys.FileSystem.exists(directory))
				sys.FileSystem.createDirectory(directory);
		}
		catch (e:Dynamic)
		{
			CoolUtil.showPopUp('Please create directory to\n' + directory + '\nPress OK to close the game', 'Error!');
			lime.system.System.exit(1);
		}
	}
	#end
}
