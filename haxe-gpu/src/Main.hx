// Test 5: does the PS4 GPU (Piglet, OpenGL ES 2.0) work from Haxe?
// Draws with scissor + clear only, so no shaders are needed yet.
@:cppFileCode('
#include <string.h>
#include <stdio.h>
#include <string>
#include <orbis/libkernel.h>
#include <orbis/SystemService.h>
#include <orbis/Sysmodule.h>
#include <orbis/Pigletv2VSH.h>

static EGLDisplay gDisplay;
static EGLSurface gSurface;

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
__attribute__((constructor)) static void ps4Loaded() { ps4Step("GPU 1: loaded"); }

// Returns NULL on success, otherwise the name of the failed step
static const char* gpuInit() {
    ps4Step("GPU 2: main");
    std::string path = std::string("/") + sceKernelGetFsSandboxRandomWord() + "/common/lib/libScePigletv2VSH.sprx";
    int start = 0;
    if ((int)sceKernelLoadStartModule(path.c_str(), 0, NULL, 0, NULL, &start) < 0) return "load module";

    ps4Step("GPU 3: module loaded");
    OrbisPglConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.size = sizeof(cfg);
    cfg.flags = ORBIS_PGL_FLAGS_USE_COMPOSITE_EXT | ORBIS_PGL_FLAGS_USE_FLEXIBLE_MEMORY | 0x60;
    cfg.processOrder = 1;
    cfg.systemSharedMemorySize = 250 * 1024 * 1024;
    cfg.videoSharedMemorySize = 512 * 1024 * 1024;
    cfg.maxMappedFlexibleMemory = 170 * 1024 * 1024;
    cfg.drawCommandBufferSize = 1024 * 1024;
    cfg.lcueResourceBufferSize = 1024 * 1024;
    cfg.dbgPosCmd_0x40 = 1920;
    cfg.dbgPosCmd_0x44 = 1080;
    cfg.unk_0x5C = 2;
    if (!scePigletSetConfigurationVSH(&cfg)) return "configuration";

    ps4Step("GPU 4: configured");
    gDisplay = eglGetDisplay(EGL_DEFAULT_DISPLAY);
    if (gDisplay == EGL_NO_DISPLAY) return "display";
    EGLint major, minor, count = 0;
    if (!eglInitialize(gDisplay, &major, &minor)) return "eglInitialize";
    if (!eglBindAPI(EGL_OPENGL_ES_API)) return "eglBindAPI";
    if (!eglSwapInterval(gDisplay, 0)) return "eglSwapInterval";

    ps4Step("GPU 5: EGL ready");
    const EGLint attribs[] = { EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 8,
        EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT, EGL_SURFACE_TYPE, EGL_WINDOW_BIT, EGL_NONE };
    EGLConfig config;
    if (!eglChooseConfig(gDisplay, attribs, &config, 1, &count) || count < 1) return "eglChooseConfig";

    static OrbisPglWindow window = { 0, 1920, 1080 };
    const EGLint windowAttribs[] = { EGL_RENDER_BUFFER, EGL_BACK_BUFFER, EGL_NONE };
    gSurface = eglCreateWindowSurface(gDisplay, config, &window, windowAttribs);
    if (gSurface == EGL_NO_SURFACE) return "surface";
    const EGLint contextAttribs[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
    EGLContext context = eglCreateContext(gDisplay, config, EGL_NO_CONTEXT, contextAttribs);
    if (context == EGL_NO_CONTEXT) return "context";
    if (!eglMakeCurrent(gDisplay, gSurface, gSurface, context)) return "eglMakeCurrent";
    ps4Step("GPU 6: context created");
    ps4Step("GPU 6A: context current");
    ((int (*)(unsigned int))&sceSysmoduleLoadModuleInternal)(0x80000010u);
    sceSystemServiceHideSplashScreen();
    ps4Step("GPU 7: splash hidden");
    return NULL;
}

static const char* gpuError() { const char* e = gpuInit(); return e ? e : ""; }

// Can the console compile GLSL at run time? Mods with shaders need this.
static bool gpuHasShaderCompiler() {
    GLboolean has = GL_FALSE;
    glGetBooleanv(GL_SHADER_COMPILER, &has);
    return has == GL_TRUE;
}

static void gpuRect(int x, int y, int w, int h, int color) {
    glScissor(x, 1080 - y - h, w, h);
    glClearColor(((color >> 16) & 255) / 255.0f, ((color >> 8) & 255) / 255.0f, (color & 255) / 255.0f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);
}
')
class Main {
    static function rect(x:Int, y:Int, w:Int, h:Int, color:Int)
        untyped __cpp__("gpuRect({0}, {1}, {2}, {3}, {4})", x, y, w, h, color);

    static function step(text:String)
        untyped __cpp__("ps4Step({0}.utf8_str())", text);

    static function notify(text:String)
        untyped __cpp__("ps4Notify({0}.utf8_str())", text);

    static function main() {
        var failed:String = untyped __cpp__("::String(gpuError())");
        if (failed != "") {
            notify("GPU failed at: " + failed);
            while (true) untyped __cpp__("sceKernelUsleep(1000000)");
        }
        var compiler:Bool = untyped __cpp__("gpuHasShaderCompiler()");
        step("GPU 8: shader compiler " + (compiler ? "yes" : "no"));

        var colors = [0x4080FF, 0xFF4040, 0xFF60D0, 0x40E070];
        var frame = 0;
        while (true) {
            untyped __cpp__("glEnable(GL_SCISSOR_TEST)");
            rect(0, 0, 1920, 1080, 0x201030);
            for (i in 0...4)
                rect(360 + i * 320, Std.int((frame * (6 + i * 2)) % 1180) - 100, 200, 100, colors[i]);
            if (frame == 0) step("GPU 9: first frame drawn");
            untyped __cpp__("eglSwapBuffers(gDisplay, gSurface)");
            if (frame == 0) step("GPU 10: first frame on screen");
            if (frame == 120) notify("GPU 11: 120 frames, all good");
            frame++;
            untyped __cpp__("sceKernelUsleep(16000)");
        }
    }
}
