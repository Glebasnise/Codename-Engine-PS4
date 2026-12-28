import openfl.display.Window;

// Stands in for the code the lime tool normally generates
@:cppFileCode('
extern "C" void diagStep(const char*);
#include <orbis/SystemService.h>
#include <orbis/Sysmodule.h>
#include <orbis/libkernel.h>
')
class Boot {
	public static function step(text:String)
		untyped __cpp__("diagStep({0}.utf8_str())", text);

	static function main() {
		step("CNE 0: main started");
		try {
			var app = new openfl.display.Application();
			app.meta.set("title", "Friday Night Funkin' - Codename Engine");
			app.meta.set("file", "CodenameEngine");
			app.meta.set("company", "CodenameCrew");
			app.meta.set("version", "1.0.1");
			app.createWindow({title: "Codename Engine", width: 1920, height: 1080, frameRate: 60, context: {hardware: true}});
			untyped __cpp__("((int (*)(unsigned int))&sceSysmoduleLoadModuleInternal)(0x80000010u)");
			untyped __cpp__("sceSystemServiceHideSplashScreen()");
			step("CNE 1: window ready");

			// writable folders for mods and addons (/app0 is read-only)
			for (dir in ["/data/codename/mods", "/data/codename/addons"])
				if (!sys.FileSystem.exists(dir)) sys.FileSystem.createDirectory(dir);

			// the engine expects the library that a lime project normally registers
			lime.utils.Assets.registerLibrary("default", new lime.utils.AssetLibrary());
			step("CNE 2: asset library");

			funkin.backend.system.Main.preInit();
			step("CNE 3: preInit done");
			(cast app.window : Window).stage.addChild(new funkin.backend.system.Main());
			step("CNE 4: game added");
			app.exec();
		} catch (e:Dynamic) {
			step("CNE error: " + Std.string(e) + haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
		}
		while (true) untyped __cpp__("sceKernelUsleep(1000000)");
	}
}
