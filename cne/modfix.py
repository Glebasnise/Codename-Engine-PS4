"""Changes that let mods with videos and shaders run. Runs from cne/generate.sh, after adapt.py.
usage: modfix.py CNE_DIR FLIXEL_DIR"""
import sys

cne, flixel = sys.argv[1] + "/", sys.argv[2] + "/flixel/"


def edit(path, old, new):
    text = open(path, encoding="utf-8").read()
    assert text.count(old) == 1, (path, old)
    open(path, "w", encoding="utf-8").write(text.replace(old, new))


# No GLSL compiler on PS4: do not attach mod shaders to a camera or to the whole game,
# a filter with a broken program leaves the screen black.
for name in ("FlxCamera.hx", "FlxGame.hx"):
    edit(flixel + name, "public function addShader(shader:FlxShader)\n\t{\n",
         "public function addShader(shader:FlxShader)\n\t{\n"
         "\t\tif (Std.isOfType(shader, funkin.backend.shaders.CustomShader)) return null;\n")
# No video playback: compile the silent FlxVideoSprite (cne/src/hxvlc) that mod scripts import.
edit(cne + "engine.hxml", "--macro keep('IntIterator')", "--macro include('hxvlc')\n--macro keep('IntIterator')")
# Faster loading: optimize the atlas/JSON parsing too, not only the drawing code.
edit(cne + "build.sh", "$O/src/openfl/*) X=", "$O/src/openfl/*|$O/src/flxanimate/*|$O/src/haxe/*) X=")
