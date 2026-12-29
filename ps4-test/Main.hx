import flixel.FlxG;
import flixel.FlxGame;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup;
import lime.media.AudioBuffer;
import lime.media.AudioSource;
import lime.ui.Joystick;

typedef TestNote = {
    var sprite:FlxSprite;
    var hold:FlxSprite;
    var tail:FlxSprite;
    var length:Float;
    var time:Float;
    var lane:Int;
    var judged:Bool;
}

class Main extends openfl.display.Sprite {
    public function new() {
        super();
        addChild(new FlxGame(1280, 720, PlayState, 60, 60, true));
    }
}

class PlayState extends FlxState {
    static inline var RECEPTOR_Y:Float = 600;
    static inline var SCROLL_SPEED:Float = 0.45;
    static inline var SIZE:Float = 0.65;

    var notes:Array<TestNote> = [];
    var music:AudioSource;
    var hits:Int = 0;
    var misses:Int = 0;
    var songTime:Float = 0;
    var presses:Int = 0;
    var counter:FlxSprite;
    var shown:String = "";

    static var GLYPHS:Map<String, Array<Int>> = [
        "0" => [7,5,5,5,7], "1" => [2,6,2,2,7],
        "2" => [7,1,7,4,7], "3" => [7,1,7,1,7],
        "4" => [5,5,7,1,1], "5" => [7,4,7,1,7],
        "6" => [7,4,7,5,7], "7" => [7,1,1,1,1],
        "8" => [7,5,7,5,7], "9" => [7,5,7,1,7],
        "P" => [7,5,7,4,4], "R" => [6,5,6,5,5],
        "E" => [7,4,7,4,7], "S" => [7,4,7,1,7],
        "H" => [5,5,7,5,5], "I" => [7,2,2,2,7],
        "T" => [7,2,2,2,2], "M" => [5,7,7,5,5]
    ];

    var laneX:Array<Float> = [422, 542, 662, 782];
    var dirs = ["LEFT", "DOWN", "UP", "RIGHT"];
    var colors = ["purple", "blue", "green", "red"];

    var atlas:FlxAtlasFrames;
    var receptors:Array<FlxSprite> = [];
    var holdLayer:FlxGroup;
    var noteLayer:FlxGroup;

    override public function create():Void {
        super.create();

        FlxG.cameras.bgColor = 0xFF101820;

        // Colour test squares
        var test = [
            0xFFFF0000, 0xFF00FF00,
            0xFF0000FF, 0xFFFFFFFF,
            0xFFFFFF00, 0xFF00FFFF,
            0xFFFF00FF, 0xFF808080
        ];

        for (i in 0...test.length) {
            var square = new FlxSprite(
                900 + (i % 4) * 90,
                40 + Std.int(i / 4) * 90
            );
            square.makeGraphic(80, 80, test[i]);
            add(square);
        }

        counter = new FlxSprite(24, 24);
        counter.makeGraphic(320, 140, 0x00000000, true);
        add(counter);
        showCounter();

        atlas = loadArrows();

        // Original atlas previews
        for (i in 0...4) {
            var notePreview = piece(colors[i] + "0");
            notePreview.visible = true;
            notePreview.scale.set(0.42, 0.42);
            place(notePreview, 100 + i * 145, 145);
            add(notePreview);

            var arrowPreview = arrow();
            arrowPreview.animation.addByPrefix(
                "static",
                "arrow" + dirs[i],
                24,
                false
            );
            arrowPreview.animation.play("static");
            arrowPreview.scale.set(0.42, 0.42);
            place(arrowPreview, 100 + i * 145, 325);
            add(arrowPreview);
        }

        // =====================================
        // SHADER A/B COMPARISON
        // LEFT  = standard Flixel shader
        // RIGHT = raw texture shader
        // =====================================

        var normalCompare = arrow();
        normalCompare.animation.addByPrefix(
            "static",
            "arrowLEFT",
            24,
            false
        );
        normalCompare.animation.play("static");
        normalCompare.scale.set(0.55, 0.55);
        place(normalCompare, 285, 485);
        add(normalCompare);

        var rawCompare = arrow();
        rawCompare.animation.addByPrefix(
            "static",
            "arrowLEFT",
            24,
            false
        );
        rawCompare.animation.play("static");
        rawCompare.scale.set(0.55, 0.55);
        rawCompare.shader = new RawTextureShader();
        place(rawCompare, 565, 485);
        add(rawCompare);

        Boot.step("PS4 T0: LEFT=FLIXEL RIGHT=RAW");

        holdLayer = new FlxGroup();
        add(holdLayer);

        // Receptors
        for (i in 0...4) {
            var receptor = arrow();
            var dir = dirs[i].toLowerCase();

            receptor.animation.addByPrefix(
                "static", "arrow" + dirs[i], 24, false
            );

            receptor.animation.addByPrefix(
                "press", dir + " press", 24, false
            );

            receptor.animation.addByPrefix(
                "confirm", dir + " confirm", 24, false
            );

            receptor.animation.play("static");
            receptors.push(receptor);
            add(receptor);
        }

        noteLayer = new FlxGroup();
        add(noteLayer);

        Boot.step("PS4 T1: lanes ready");

        loadChart();
        Boot.step("PS4 T2: notes " + notes.length);

        lime.media.AudioManager.init();
        loadMusic();
        Boot.step("PS4 T3: music started");

        Joystick.onConnect.add(connectController);

        for (joystick in Joystick.devices) {
            connectController(joystick);
        }
    }

    function loadArrows():FlxAtlasFrames {
        var base = "/app0/assets/images/game/notes/default";
        var image = openfl.display.BitmapData.fromFile(
            base + ".png"
        );

        if (image == null)
            Boot.step("MISSING " + base + ".png");

        var graphic = FlxG.bitmap.add(
            image,
            false,
            "arrows"
        );

        return FlxAtlasFrames.fromSparrow(
            graphic,
            Xml.parse(sys.io.File.getContent(base + ".xml"))
        );
    }

    function arrow():FlxSprite {
        var sprite = new FlxSprite();
        sprite.frames = atlas;
        sprite.scale.set(SIZE, SIZE);
        sprite.antialiasing = true;
        return sprite;
    }

    function piece(prefix:String):FlxSprite {
        var sprite = arrow();
        sprite.animation.addByPrefix(
            "idle",
            prefix,
            24,
            false
        );
        sprite.animation.play("idle");
        sprite.visible = false;
        return sprite;
    }

    function place(
        sprite:FlxSprite,
        x:Float,
        y:Float
    ):Void {
        sprite.x = x - sprite.frameWidth / 2;
        sprite.y = y - sprite.frameHeight / 2;
    }

    function hide(note:TestNote):Void {
        note.sprite.visible = false;

        if (note.hold != null)
            note.hold.visible = note.tail.visible = false;
    }

    function loadChart():Void {
        try {
            var json = sys.io.File.getContent(
                "/app0/assets/songs/Irida/charts/Hard.json"
            );

            var data:Dynamic = haxe.Json.parse(json);
            var lines:Array<Dynamic> = cast data.strumLines;
            var player:Dynamic = lines[1];
            var rawNotes:Array<Dynamic> = cast player.notes;

            for (raw in rawNotes) {
                var lane:Int = Std.int(raw.id);

                if (lane < 0 || lane > 3)
                    continue;

                var length:Float = raw.sLen * SCROLL_SPEED;
                var hold:FlxSprite = null;
                var tail:FlxSprite = null;

                if (length > 0) {
                    var end = lane == 0
                        ? "pruple end hold"
                        : colors[lane] + " hold end";

                    hold = piece(
                        colors[lane] + " hold piece"
                    );

                    hold.scale.y = length / hold.frameHeight;

                    tail = piece(end);
                    tail.flipY = true;

                    holdLayer.add(hold);
                    holdLayer.add(tail);
                }

                var note = piece(colors[lane] + "0");
                noteLayer.add(note);

                notes.push({
                    sprite: note,
                    hold: hold,
                    tail: tail,
                    length: length,
                    time: raw.time,
                    lane: lane,
                    judged: false
                });
            }

            trace("Chart loaded: " + notes.length + " notes");

        } catch (e:Dynamic) {
            Boot.step("CHART ERROR: " + Std.string(e));
        }
    }

    function loadMusic():Void {
        try {
            var buffer = AudioBuffer.fromFile(
                "/app0/assets/songs/Irida/song/Inst.ogg"
            );

            if (buffer == null) {
                Boot.step("AUDIO ERROR: buffer is null");
                return;
            }

            music = new AudioSource(buffer);
            music.play();

        } catch (e:Dynamic) {
            Boot.step("AUDIO ERROR: " + Std.string(e));
        }
    }

    function connectController(joystick:Joystick):Void {
        joystick.onButtonDown.add(function(button:Int) {
            var lane = laneOf(button);

            if (lane >= 0)
                pressLane(lane);
        });

        joystick.onButtonUp.add(function(button:Int) {
            var lane = laneOf(button);

            if (lane >= 0)
                receptors[lane].animation.play("static");
        });
    }

    function laneOf(button:Int):Int {
        return switch (button) {
            case 2, 15: 0;
            case 0, 14: 1;
            case 3, 13: 2;
            case 1, 16: 3;
            default: -1;
        };
    }

    function pressLane(lane:Int):Void {
        presses++;

        var best:TestNote = null;
        var bestDistance:Float = 161;

        for (note in notes) {
            if (note.judged || note.lane != lane)
                continue;

            var distance = Math.abs(note.time - songTime);

            if (distance < bestDistance) {
                bestDistance = distance;
                best = note;
            }
        }

        if (best != null && bestDistance <= 160) {
            best.judged = true;
            hide(best);
            hits++;
            receptors[lane].animation.play("confirm", true);
        } else {
            receptors[lane].animation.play("press", true);
        }
    }

    override public function update(elapsed:Float):Void {
        super.update(elapsed);

        if (music != null)
            songTime = music.currentTime;

        for (i in 0...4)
            place(receptors[i], laneX[i], RECEPTOR_Y);

        for (note in notes) {
            if (note.judged)
                continue;

            var distance = note.time - songTime;
            var x = laneX[note.lane];
            var y = RECEPTOR_Y - distance * SCROLL_SPEED;

            var onScreen = y > -100 && y - note.length < 820;

            note.sprite.visible = onScreen;
            place(note.sprite, x, y);

            if (note.hold != null) {
                note.hold.visible = note.tail.visible = onScreen;

                place(
                    note.hold,
                    x,
                    y - note.length / 2
                );

                place(
                    note.tail,
                    x,
                    y - note.length -
                    note.tail.frameHeight * SIZE / 2
                );
            }

            if (distance < -160) {
                note.judged = true;
                hide(note);
                misses++;
            }
        }

        showCounter();
    }

    function showCounter():Void {
        var text = "PRESS " + presses
            + "\nHIT " + hits
            + "\nMISS " + misses;

        if (text == shown)
            return;

        shown = text;

        var cell = 8;
        var pixels = counter.pixels;

        pixels.fillRect(
            pixels.rect,
            0x00000000
        );

        var rows = text.split("\n");

        for (line in 0...rows.length) {
            for (i in 0...rows[line].length) {
                var glyph = GLYPHS.get(
                    rows[line].charAt(i)
                );

                if (glyph == null)
                    continue;

                for (y in 0...5) {
                    for (x in 0...3) {
                        if ((glyph[y] & (4 >> x)) != 0) {
                            pixels.fillRect(
                                new openfl.geom.Rectangle(
                                    i * 4 * cell + x * cell,
                                    line * 6 * cell + y * cell,
                                    cell,
                                    cell
                                ),
                                0xFFFFFFFF
                            );
                        }
                    }
                }
            }
        }

        counter.dirty = true;
    }

    override public function destroy():Void {
        if (music != null) {
            music.stop();
            music.dispose();
        }

        super.destroy();
    }
}

// =============================================
// RAW TEXTURE SHADER
// Samples the texture without Flixel color effects
// =============================================

class RawTextureShader extends openfl.display.GraphicsShader {
    @:glFragmentSource("
#pragma header

void main(void)
{
    gl_FragColor = texture2D(
        bitmap,
        openfl_TextureCoordv
    );
}")
    public function new() {
        super();
    }
}
