
import flixel.FlxG;
import flixel.FlxGame;
import flixel.FlxSprite;
import flixel.FlxState;
import lime.media.AudioBuffer;
import lime.media.AudioSource;
import lime.ui.Joystick;

typedef TestNote = {
    var sprite:FlxSprite;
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
    static inline var RECEPTOR_Y:Float = 570;
    static inline var SCROLL_SPEED:Float = 0.22;

    var notes:Array<TestNote> = [];
    var music:AudioSource;
    var hits:Int = 0;
    var misses:Int = 0;
    var songTime:Float = 0;
    var logTimer:Float = 0;

    var laneX:Array<Float> = [390, 510, 630, 750];
    var laneColors:Array<Int> = [
        0xFFFF5555, 0xFF55AAFF, 0xFF55DD77, 0xFFBB77FF
    ];

    override public function create():Void {
        super.create();

        FlxG.cameras.bgColor = 0xFF101820;

        for (i in 0...4) {
            var lane = new FlxSprite(laneX[i], 100);
            lane.makeGraphic(64, 520, 0xFF263440);
            add(lane);

            var receptor = new FlxSprite(laneX[i], RECEPTOR_Y);
            receptor.makeGraphic(64, 12, laneColors[i]);
            add(receptor);
        }

        // no FlxText: the package has no font for it. Messages go to the log instead.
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
                if (lane < 0 || lane > 3) continue;

                var note = new FlxSprite();
                var sustain:Float = raw.sLen;
                var height:Int = sustain > 0
                    ? Std.int(Math.max(18, sustain * SCROLL_SPEED))
                    : 18;

                note.makeGraphic(48, height, laneColors[lane]);
                note.x = laneX[lane] + 8;
                add(note);

                notes.push({
                    sprite: note,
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
            if (button >= 0 && button < 4) {
                pressLane(button);
            }
        });
    }

    function pressLane(lane:Int):Void {
        var best:TestNote = null;
        var bestDistance:Float = 161;

        for (note in notes) {
            if (note.judged || note.lane != lane) continue;

            var distance = Math.abs(note.time - songTime);
            if (distance < bestDistance) {
                bestDistance = distance;
                best = note;
            }
        }

        if (best != null && bestDistance <= 160) {
            best.judged = true;
            best.sprite.visible = false;
            hits++;
        }
    }

    override public function update(elapsed:Float):Void {
        super.update(elapsed);

        if (music != null) {
            songTime = music.currentTime;
        }

        for (note in notes) {
            if (note.judged) continue;

            var distance = note.time - songTime;
            note.sprite.y = RECEPTOR_Y
                - distance * SCROLL_SPEED
                - note.sprite.height + 18;

            if (distance < -160) {
                note.judged = true;
                note.sprite.visible = false;
                misses++;
            }
        }

        // score in the log every 5 seconds
        logTimer += elapsed;
        if (logTimer >= 5) {
            logTimer = 0;
            Boot.step("TIME " + Std.int(songTime / 1000) + "s HITS " + hits + " MISSES " + misses);
        }
    }

    override public function destroy():Void {
        if (music != null) {
            music.stop();
            music.dispose();
        }
        super.destroy();
    }
}
