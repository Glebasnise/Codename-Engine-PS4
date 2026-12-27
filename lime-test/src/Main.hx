import lime.app.Application;
import lime.media.AudioBuffer;
import lime.media.AudioManager;
import lime.media.AudioSource;
import lime.ui.Joystick;

// Test 6: music (OGG) and gamepad through Lime, no graphics yet
@:cppFileCode('
#include <string.h>
#include <SDL2/SDL.h>
#include <orbis/libkernel.h>
#include <orbis/SystemService.h>
#include <orbis/Sysmodule.h>

static void ps4Notify(const char* text) {
    OrbisNotificationRequest req;
    memset(&req, 0, sizeof(req));
    req.type = NotificationRequest;
    req.targetId = -1;
    req.useIconImageUri = 1;
    strcpy(req.iconUri, "cxml://psnotification/tex_icon_system");
    strncpy(req.message, text, sizeof(req.message) - 1);
    sceKernelSendNotificationRequest(0, &req, sizeof(req), 0);
}

static void ps4Step(const char* text) {
    ps4Notify(text);
    sceKernelUsleep(1500000);
}
// Runs before main(): if even this is missing, the app dies while being loaded
__attribute__((constructor)) static void ps4Loaded() { ps4Step("LIME 1: loaded"); }
')
class Main extends Application {
    static var MOD_MUSIC = "/data/codename/mods/test/music.ogg";

    var music:AudioSource;
    var beep:AudioSource;

    static function step(text:String)
        untyped __cpp__("ps4Step({0}.utf8_str())", text);

    static function notify(text:String)
        untyped __cpp__("ps4Notify({0}.utf8_str())", text);

    public function new() {
        super();
        step("LIME 3: application created");
        untyped __cpp__("((int (*)(unsigned int))&sceSysmoduleLoadModuleInternal)(0x80000010u)");
        untyped __cpp__("sceSystemServiceHideSplashScreen()");
        AudioManager.init();
        step("LIME 4: audio started");

        // A mod can replace the music with its own file
        var path = sys.FileSystem.exists(MOD_MUSIC) ? MOD_MUSIC : "/app0/assets/audio/music.ogg";
        var buffer = AudioBuffer.fromFile(path);
        var click = AudioBuffer.fromFile("/app0/assets/audio/beep.ogg");
        if (buffer == null || click == null) {
            notify("Lime: cannot load audio");
            return;
        }
        step("LIME 5: files loaded");
        music = new AudioSource(buffer);
        beep = new AudioSource(click);
        music.play();
        step("Lime OK. Playing " + path);

        Joystick.onConnect.add(connect);
        step("LIME 6: gamepad events hooked");
        for (joystick in Joystick.devices) connect(joystick);
        step("LIME 7: constructor done");
    }

    var frames = 0;

    override public function update(deltaTime:Int) {
        if (frames == 0) step("LIME 9: main loop running");
        if (++frames == 300) notify("LIME 10: still alive");
    }

    function connect(joystick:Joystick) {
        notify("Gamepad connected");
        joystick.onButtonDown.add(function(button:Int) {
            beep.stop();
            beep.play();
            if (button == 9) { // OPTIONS pauses the music
                if (music.gain > 0) music.gain = 0 else music.gain = 1;
            }
        });
    }

    static function main() {
        step("LIME 2: main");
        var app = new Main();
        step("LIME 8: entering main loop");
        app.exec();
        notify("LIME: main loop ended");
        while (true) untyped __cpp__("sceKernelUsleep(1000000)");
    }
}
