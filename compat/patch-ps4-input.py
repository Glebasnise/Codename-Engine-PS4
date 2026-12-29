
"""
Adds keyboard and D-pad controls to the PS4 Flixel test.
Usage: patch-ps4-input.py path/to/Main.hx
"""
import sys
from pathlib import Path

p = Path(sys.argv[1])
s = p.read_text()

def replace_once(old, new, label):
    global s
    if old not in s:
        raise SystemExit("Could not find Main.hx anchor: " + label)
    s = s.replace(old, new, 1)

# Log controller information and listen for D-pad hat events.
replace_once(
    'function connectController(joystick:Joystick):Void {\n',
    '''function connectController(joystick:Joystick):Void {
        Boot.step("PS4 INPUT: connected " + joystick.name
            + " buttons=" + joystick.numButtons
            + " axes=" + joystick.numAxes
            + " hats=" + joystick.numHats);

        joystick.onHatMove.add(function(hat:Int, value:lime.ui.JoystickHatPosition) {
            var v:Int = cast value;

            // SDL hat bits: UP=1, RIGHT=2, DOWN=4, LEFT=8.
            if ((v & 8) != 0) pressLane(0);
            if ((v & 4) != 0) pressLane(1);
            if ((v & 1) != 0) pressLane(2);
            if ((v & 2) != 0) pressLane(3);

            if (v == 0) {
                for (i in 0...4)
                    receptors[i].animation.play("static");
            }
        });

''',
    "controller connection"
)

# Log actual raw button numbers. This lets us verify the DS4 mapping
# instead of guessing which SDL button numbers the PS4 backend reports.
replace_once(
    '''        joystick.onButtonDown.add(function(button:Int) {
            var lane = laneOf(button);
''',
    '''        joystick.onButtonDown.add(function(button:Int) {
            Boot.step("PS4 INPUT: raw button down " + button);
            var lane = laneOf(button);
''',
    "button down"
)

replace_once(
    '''        joystick.onButtonUp.add(function(button:Int) {
            var lane = laneOf(button);
''',
    '''        joystick.onButtonUp.add(function(button:Int) {
            Boot.step("PS4 INPUT: raw button up " + button);
            var lane = laneOf(button);
''',
    "button up"
)

# Keyboard support. The build script must no longer define FLX_NO_KEYBOARD.
replace_once(
    '''        super.update(elapsed);

        if (music != null)
''',
    '''        super.update(elapsed);

        // Keyboard: arrows and WASD.
        if (FlxG.keys.justPressed.LEFT || FlxG.keys.justPressed.A)
            pressLane(0);
        if (FlxG.keys.justPressed.DOWN || FlxG.keys.justPressed.S)
            pressLane(1);
        if (FlxG.keys.justPressed.UP || FlxG.keys.justPressed.W)
            pressLane(2);
        if (FlxG.keys.justPressed.RIGHT || FlxG.keys.justPressed.D)
            pressLane(3);

        if (FlxG.keys.justReleased.LEFT || FlxG.keys.justReleased.A)
            receptors[0].animation.play("static");
        if (FlxG.keys.justReleased.DOWN || FlxG.keys.justReleased.S)
            receptors[1].animation.play("static");
        if (FlxG.keys.justReleased.UP || FlxG.keys.justReleased.W)
            receptors[2].animation.play("static");
        if (FlxG.keys.justReleased.RIGHT || FlxG.keys.justReleased.D)
            receptors[3].animation.play("static");

        if (music != null)
''',
    "keyboard update"
)

p.write_text(s)
print("PS4 keyboard and D-pad controls installed")
