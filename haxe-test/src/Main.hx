// Test 2: picture on screen + gamepad. Game logic is Haxe, SDL2 is called through C++ helpers.
@:cppFileCode('
#include <string.h>
#include <SDL2/SDL.h>
#include <orbis/libkernel.h>

static SDL_Window* gWindow = NULL;
static SDL_Renderer* gRenderer = NULL;
static SDL_Joystick* gPad = NULL;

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
    static inline var CROSS = 0;
    static inline var CIRCLE = 1;
    static inline var SQUARE = 2;
    static inline var TRIANGLE = 3;
    static inline var UP = 13;
    static inline var DOWN = 14;
    static inline var LEFT = 15;
    static inline var RIGHT = 16;

    static function button(i:Int):Bool return untyped __cpp__("ps4Button({0})", i);

    static function axis(i:Int):Float {
        var value:Float = untyped __cpp__("ps4Axis({0})", i);
        return Math.abs(value) < 0.15 ? 0 : value;
    }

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

        var size = 160;
        var x = 880.0;
        var y = 460.0;
        var color = 0xFFFFFF;
        var frame = 0;

        while (true) {
            untyped __cpp__("ps4Poll()");

            var dx = axis(0) + (button(RIGHT) ? 1 : 0) - (button(LEFT) ? 1 : 0);
            var dy = axis(1) + (button(DOWN) ? 1 : 0) - (button(UP) ? 1 : 0);
            x = Math.max(0, Math.min(1920 - size, x + dx * 14));
            y = Math.max(0, Math.min(1080 - size, y + dy * 14));

            if (button(CROSS)) color = 0x4080FF;
            if (button(CIRCLE)) color = 0xFF4040;
            if (button(SQUARE)) color = 0xFF60D0;
            if (button(TRIANGLE)) color = 0x40E070;

            rect(0, 0, 1920, 1080, 0x201030);
            rect((frame++ * 8) % 1920, 1040, 200, 20, 0xFFD040); // moves while the app is alive
            rect(Std.int(x), Std.int(y), size, size, color);
            untyped __cpp__("ps4Present()");
        }
    }
}
