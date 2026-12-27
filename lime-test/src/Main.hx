import lime.app.Application;
import lime.graphics.Image;
import lime.graphics.RenderContext;
import lime.graphics.opengl.GL;
import lime.graphics.opengl.GLBuffer;
import lime.graphics.opengl.GLProgram;
import lime.graphics.opengl.GLShader;
import lime.graphics.opengl.GLTexture;
import lime.media.AudioBuffer;
import lime.media.AudioManager;
import lime.media.AudioSource;
import lime.ui.Joystick;
import lime.utils.Float32Array;

// First real Lime app on PS4: picture, music and gamepad, with mod files taken from /data as they are
@:cppFileCode('
extern "C" void diagStep(const char*);
#include <orbis/SystemService.h>
#include <orbis/Sysmodule.h>
#include <orbis/libkernel.h>
')
class Main extends Application {
    static var MOD = "/data/codename/mods/test/";

    var music:AudioSource;
    var beep:AudioSource;
    var program:GLProgram;
    var buffer:GLBuffer;
    var texture:GLTexture;
    var posLocation:Int;
    var uvLocation:Int;
    var rectLocation:lime.graphics.opengl.GLUniformLocation;
    var ready = false;
    var x = 0.0;
    var y = 0.0;
    var moveX = 0.0;
    var moveY = 0.0;

    static function step(text:String)
        untyped __cpp__("diagStep({0}.utf8_str())", text);

    static function modOr(name:String, fallback:String):String
        return sys.FileSystem.exists(MOD + name) ? MOD + name : fallback;

    override public function onWindowCreate() {
        step("PS4 M1: onWindowCreate");
        untyped __cpp__("((int (*)(unsigned int))&sceSysmoduleLoadModuleInternal)(0x80000010u)");
        untyped __cpp__("sceSystemServiceHideSplashScreen()");
        step("PS4 1: window created");

        AudioManager.init();
        var song = AudioBuffer.fromFile(modOr("music.ogg", "/app0/assets/audio/music.ogg"));
        var click = AudioBuffer.fromFile("/app0/assets/audio/beep.ogg");
        if (song != null && click != null) {
            music = new AudioSource(song);
            beep = new AudioSource(click);
            music.loops = 1000000;
            music.play();
        } else step("PS4: cannot load audio");

        Joystick.onConnect.add(connect);
        for (joystick in Joystick.devices) connect(joystick);
        step("PS4 2: audio started");
    }

    function shader(type:Int, file:String):GLShader {
        var code = sys.io.File.getBytes("/app0/assets/shaders/" + file);
        var result = GL.createShader(type);
        GL.shaderBinary([result], 0, lime.utils.Bytes.fromBytes(code), code.length);
        return result;
    }

    function setup() {
        program = GL.createProgram();
        GL.attachShader(program, shader(GL.VERTEX_SHADER, "tex.vert.sb"));
        GL.attachShader(program, shader(GL.FRAGMENT_SHADER, "tex.frag.sb"));
        GL.linkProgram(program);
        posLocation = GL.getAttribLocation(program, "a_pos");
        uvLocation = GL.getAttribLocation(program, "a_uv");
        rectLocation = GL.getUniformLocation(program, "u_rect");

        // x, y, u, v
        var data = new Float32Array([-1, -1, 0, 1,  1, -1, 1, 1,  -1, 1, 0, 0,  1, 1, 1, 0]);
        buffer = GL.createBuffer();
        GL.bindBuffer(GL.ARRAY_BUFFER, buffer);
        GL.bufferData(GL.ARRAY_BUFFER, data.byteLength, data, GL.STATIC_DRAW);

        var image = Image.fromFile(modOr("image.png", "/app0/assets/images/image.png"));
        if (image == null) image = Image.fromFile("/app0/assets/images/image.png");
        texture = GL.createTexture();
        GL.bindTexture(GL.TEXTURE_2D, texture);
        GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_MIN_FILTER, GL.LINEAR);
        GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_MAG_FILTER, GL.LINEAR);
        GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_WRAP_S, GL.CLAMP_TO_EDGE);
        GL.texParameteri(GL.TEXTURE_2D, GL.TEXTURE_WRAP_T, GL.CLAMP_TO_EDGE);
        GL.texImage2D(GL.TEXTURE_2D, 0, GL.RGBA, image.width, image.height, 0, GL.RGBA, GL.UNSIGNED_BYTE, image.data);
        ready = true;
        step("PS4 3: drawing");
    }

    override public function update(deltaTime:Int) {
        x = Math.max(-0.8, Math.min(0.8, x + moveX * deltaTime / 1000));
        y = Math.max(-0.65, Math.min(0.65, y + moveY * deltaTime / 1000));
    }

    override public function render(context:RenderContext) {
        if (!ready) setup();
        GL.viewport(0, 0, 1920, 1080);
        GL.clearColor(0.06, 0.13, 0.19, 1);
        GL.clear(GL.COLOR_BUFFER_BIT);
        GL.useProgram(program);
        GL.activeTexture(GL.TEXTURE0);
        GL.bindTexture(GL.TEXTURE_2D, texture);
        GL.bindBuffer(GL.ARRAY_BUFFER, buffer);
        GL.enableVertexAttribArray(posLocation);
        GL.enableVertexAttribArray(uvLocation);
        GL.vertexAttribPointer(posLocation, 2, GL.FLOAT, false, 16, 0);
        GL.vertexAttribPointer(uvLocation, 2, GL.FLOAT, false, 16, 8);
        GL.uniform4f(rectLocation, x, y, 0.19, 0.34);
        GL.drawArrays(GL.TRIANGLE_STRIP, 0, 4);
    }

    function connect(joystick:Joystick) {
        joystick.onAxisMove.add(function(axis, value:Float) {
            var v = Math.abs(value) < 0.3 ? 0 : value;
            if (cast(axis, Int) == 0) moveX = v;
            if (cast(axis, Int) == 1) moveY = -v;
        });
        joystick.onButtonDown.add(function(button) {
            if (beep == null) return;
            beep.stop();
            beep.play();
        });
    }

    static function main() {
        step("PS4 H1: main started");
        var app = new Main();
        app.createWindow({title: "Codename", width: 1920, height: 1080, context: {hardware: true}});
        step("PS4 H2: window ready");
        app.exec();
        while (true) untyped __cpp__("sceKernelUsleep(1000000)");
    }
}
