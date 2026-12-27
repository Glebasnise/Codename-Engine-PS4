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
')
class Main extends Application {
    static var MOD_MUSIC = "/data/codename/mods/test/music.ogg";

    var music:AudioSource;
    var beep:AudioSource;

    static function notify(text:String)
        untyped __cpp__("ps4Notify({0}.utf8_str())", text);

    public function new() {
        super();
        untyped __cpp__("sceSystemServiceHideSplashScreen()");
        AudioManager.init();

        // A mod can replace the music with its own file
        var path = sys.FileSystem.exists(MOD_MUSIC) ? MOD_MUSIC : "/app0/assets/audio/music.ogg";
        var buffer = AudioBuffer.fromFile(path);
        var click = AudioBuffer.fromFile("/app0/assets/audio/beep.ogg");
        if (buffer == null || click == null) {
            notify("Lime: cannot load audio");
            return;
        }
        music = new AudioSource(buffer);
        beep = new AudioSource(click);
        music.play();
        notify("Lime OK. Playing " + path);

        Joystick.onConnect.add(connect);
        for (joystick in Joystick.devices) connect(joystick);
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
        notify("Lime: starting");
        var app = new Main();
        app.exec();
        while (true) untyped __cpp__("sceKernelUsleep(1000000)");
    }
}
