// Test 3: picture, gamepad and sound. Game logic is Haxe, SDL2 is called through C++ helpers.
@:cppFileCode('
#include <string.h>
#include <math.h>
#include <SDL2/SDL.h>
#include <orbis/libkernel.h>

static SDL_Window* gWindow = NULL;
static SDL_Renderer* gRenderer = NULL;
static SDL_Joystick* gPad = NULL;
static SDL_AudioDeviceID gAudio = 0;

static bool ps4AudioInit() {
    if (SDL_InitSubSystem(SDL_INIT_AUDIO) != 0) return false;
    SDL_AudioSpec want, have;
    SDL_zero(want);
    want.freq = 48000;
    want.format = AUDIO_S16SYS;
    want.channels = 2;
    want.samples = 512;
    gAudio = SDL_OpenAudioDevice(NULL, 0, &want, &have, 0);
    if (!gAudio) return false;
    SDL_PauseAudioDevice(gAudio, 0);
    return true;
}

// Queues a short sine beep (150 ms) that fades out
static void ps4Beep(double freq) {
    static Sint16 buf[7200 * 2];
    if (!gAudio) return;
    for (int i = 0; i < 7200; i++) {
        Sint16 v = (Sint16)(sin(6.283185307179586 * freq * i / 48000.0) * 9000.0 * (1.0 - i / 7200.0));
        buf[i * 2] = v;
        buf[i * 2 + 1] = v;
    }
    SDL_QueueAudio(gAudio, buf, sizeof(buf));
}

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

static bool ps4Init() {
    if (SDL_Init(SDL_INIT_VIDEO | SDL_INIT_JOYSTICK) != 0) return false;
    gWindow = SDL_CreateWindow("main", SDL_WINDOWPOS_UNDEFINED, SDL_WINDOWPOS_UNDEFINED, 1920, 1080, 0);
    if (!gWindow) return false;
    gRenderer = SDL_CreateSoftwareRenderer(SDL_GetWindowSurface(gWindow));
    if (!gRenderer) return false;
    if (SDL_NumJoysticks() > 0) gPad = SDL_JoystickOpen(0);
    return true;
}

static void ps4Poll() { SDL_Event e; while (SDL_PollEvent(&e)) {} }
static bool ps4Button(int i) { return gPad && SDL_JoystickGetButton(gPad, i) != 0; }
static double ps4Axis(int i) { return gPad ? SDL_JoystickGetAxis(gPad, i) / 32768.0 : 0.0; }
static void ps4Rect(int x, int y, int w, int h, int r, int g, int b) {
    SDL_Rect rect = { x, y, w, h };
    SDL_SetRenderDrawColor(gRenderer, r, g, b, 255);
    SDL_RenderFillRect(gRenderer, &rect);
}
static void ps4Present() { SDL_UpdateWindowSurface(gWindow); SDL_Delay(16); }
')
class Main {
    // Button numbers of the PS4 SDL2 port
    static inline var UP = 13;
    static inline var DOWN = 14;
    static inline var LEFT = 15;
    static inline var RIGHT = 16;

    static function button(i:Int):Bool return untyped __cpp__("ps4Button({0})", i);

    static function axis(i:Int):Float {
        var value:Float = untyped __cpp__("ps4Axis({0})", i);
        return Math.abs(value) < 0.3 ? 0 : value; // dead zone for stick drift
    }

    static function beep(freq:Float)
        untyped __cpp__("ps4Beep({0})", freq);

    static function rect(x:Int, y:Int, w:Int, h:Int, color:Int)
        untyped __cpp__("ps4Rect({0}, {1}, {2}, {3}, {4}, {5}, {6})", x, y, w, h,
            (color >> 16) & 255, (color >> 8) & 255, color & 255);

    static function main() {
        var ready:Bool = untyped __cpp__("ps4Init()");
        if (!ready) {
            var error:String = untyped __cpp__("::String(SDL_GetError())");
            untyped __cpp__("ps4Notify({0}.utf8_str())", "SDL error: " + error);
            while (true) untyped __cpp__("sceKernelUsleep(1000000)");
        }

        if (untyped __cpp__("!ps4AudioInit()")) {
            var error:String = untyped __cpp__("::String(SDL_GetError())");
            untyped __cpp__("ps4Notify({0}.utf8_str())", "Audio error: " + error);
        } else {
            for (note in [523.25, 659.25, 783.99]) beep(note); // start-up melody
        }

        var size = 160;
        var x = 880.0;
        var y = 460.0;
        var color = 0xFFFFFF;
        var frame = 0;
        var colors = [0x4080FF, 0xFF4040, 0xFF60D0, 0x40E070]; // cross, circle, square, triangle
        var notes = [261.63, 329.63, 392.0, 523.25];
        var held = [false, false, false, false];

        while (true) {
            untyped __cpp__("ps4Poll()");

            var dx = axis(0) + (button(RIGHT) ? 1 : 0) - (button(LEFT) ? 1 : 0);
            var dy = axis(1) + (button(DOWN) ? 1 : 0) - (button(UP) ? 1 : 0);
            x = Math.max(0, Math.min(1920 - size, x + dx * 14));
            y = Math.max(0, Math.min(1080 - size, y + dy * 14));

            // One beep per press, like the four arrows of a rhythm game
            for (i in 0...4) {
                var down = button(i);
                if (down && !held[i]) {
                    color = colors[i];
                    beep(notes[i]);
                }
                held[i] = down;
            }

            rect(0, 0, 1920, 1080, 0x201030);
            rect((frame++ * 8) % 1920, 1040, 200, 20, 0xFFD040); // moves while the app is alive
            rect(Std.int(x), Std.int(y), size, size, color);
            untyped __cpp__("ps4Present()");
        }
    }
}
