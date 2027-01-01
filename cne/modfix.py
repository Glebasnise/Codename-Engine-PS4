"""Video playback, and changes that let mods with shaders run. Runs from cne/generate.sh, after adapt.py.
usage: modfix.py CNE_DIR FLIXEL_DIR ENGINE_DIR"""
import os
import shutil
import sys

cne, flixel = sys.argv[1] + "/", sys.argv[2] + "/flixel/"
funkin = sys.argv[3] + "/source/funkin/"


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
# Video: compile the FlxVideoSprite (cne/src/hxvlc) that mod scripts import.
edit(cne + "engine.hxml", "--macro keep('IntIterator')", "--macro include('hxvlc')\n--macro keep('IntIterator')")
# Faster loading: optimize the atlas/JSON parsing too, not only the drawing code.
edit(cne + "build.sh", "$O/src/openfl/*) X=", "$O/src/openfl/*|$O/src/flxanimate/*|$O/src/haxe/*) X=")
# The player itself, cne/video.c. intro.c may be replaced by update.zip, so it is a file of its own.
edit(cne + "build.sh", "-o $O/obj/intro.o $HERE/intro.c\n",
     "-o $O/obj/intro.o $HERE/intro.c\n"
     "clang --target=x86_64-pc-freebsd12-elf -fPIC -funwind-tables -O2 -c -isysroot $T -isystem $T/include "
     "-I$L/work/ps4gl/include -D_GNU_SOURCE -D_BSD_SOURCE -o $O/obj/video.o $HERE/video.c\n")
# The engine's own video cutscenes need hxvlc: use the same player.
shutil.copy(os.path.join(cne, "port", "VideoCutscene.hx"), funkin + "game/cutscenes/VideoCutscene.hx")
# a song may have an .mkv or .mov cutscene: VideoCutscene picks the .mp4 next to it
edit(funkin + "game/PlayState.hx", "var dialogue = Paths.file('songs/$songName/${prefix}dialogue.xml');",
     """for (ext in [".mov", ".mkv"]) {
			if (!Assets.exists(videoCutscene)) videoCutscene = haxe.io.Path.withoutExtension(videoCutscene) + ext;
			if (!Assets.exists(videoCutsceneAlt)) videoCutsceneAlt = haxe.io.Path.withoutExtension(videoCutsceneAlt) + ext;
		}
		var dialogue = Paths.file('songs/$songName/${prefix}dialogue.xml');""")
