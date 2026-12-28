"""Temporary shims so Codename Engine 1.0.1 type-checks against official Lime (the port has no
CNE Lime fork yet). Affects the audio visualiser, device switching and the editors.
usage: adapt.py ENGINE_DIR FLIXEL_DIR"""
import glob
import re
import sys

engine, flixel = sys.argv[1] + "/source/funkin/", sys.argv[2] + "/flixel/"


def edit(path, old, new):
    text = open(path, encoding="utf-8").read()
    assert old in text, (path, old)
    open(path, "w", encoding="utf-8").write(text.replace(old, new))


edit(flixel + "sound/FlxSound.hx", "	var _sound:Sound;\n", """	// added for Codename Engine
	public var offset:Float = 0;
	public var muted:Bool = false;
	public var loaded(get, never):Bool;
	public var buffer(get, never):lime.media.AudioBuffer;
	var _source(get, never):lime.media.AudioSource;

	function get_loaded():Bool return _sound != null;
	function get_buffer():lime.media.AudioBuffer return null;
	function get__source():lime.media.AudioSource return null;
	public function getActualTime():Float return time;

	var _sound:Sound;
""")
path = engine + "backend/system/modules/AudioSwitchFix.hx"
text = open(path).read()
a = text.index("public static function onAudioDisconnected")
b = text.index("private static var timer")
open(path, "w").write(text[:a] + "public static function onAudioDisconnected() {}\n\n\t" + text[b:])
edit(engine + "backend/utils/AudioAnalyzer.hx", "buffer.__srcVorbisFile.clone()", "null")
edit(flixel + "system/frontEnds/SoundFrontEnd.hx", "sound._sound != null", "@:privateAccess sound._sound != null")
# CNE's streaming backend does not exist in official Lime: never read from the live stream.
path = engine + "backend/utils/AudioAnalyzer.hx"
text = open(path).read()
a = text.index("inline function __canReadStream")
b = text.index("#if lime_vorbis", a)
open(path, "w").write(text[:a] + """inline function __canReadStream():Bool return false;

	inline function __readStream(startPos:Float, endPos:Float, callback:AudioAnalyzerCallback):Float return endPos;

	""" + text[b:])
edit(engine + "editors/charter/CharterStrumline.hx", "vocals.reset();", "@:privateAccess vocals.reset();")
edit(engine + "backend/system/Flags.hx", "Options.modchartingHoldSubdivisions = DEFAULT_MODCHART_HOLD_SUBDIVISIONS;", "")
# Engine's own StringTools uses helpers that only newer hxcpp has.
path = sys.argv[1] + "/source/StringTools.hx"
edit(path, "return untyped s.__StartsWith(start);", "return (s.length >= start.length && s.lastIndexOf(start, 0) == 0);")
text = open(path, encoding="utf-8").read()
text, n = re.subn(r"return untyped s\.__EndsWith\(end\);", "return (s.length >= end.length && s.indexOf(end, s.length - end.length) == s.length - end.length);", text)
assert n == 1, "StringTools.endsWith"
open(path, "w", encoding="utf-8").write(text)
# PS4: the game files are in /app0 and the working directory cannot be relied on.
assets = engine + "backend/assets/"
edit(assets + "AssetsLibraryList.hx", "loadLibraryFromFolder('assets', './assets/'", "loadLibraryFromFolder('assets', '/app0/assets/'")
edit(assets + "Paths.hx", "#else './assets' #end", "#else '/app0/assets' #end")
for name, old, new in (("modsPath", "./mods/", "/data/codename/mods/"), ("addonsPath", "./addons/", "/data/codename/addons/")):
    path = assets + "ModsFolder.hx"
    text = open(path, encoding="utf-8").read()
    text, n = re.subn(r'(%s\b[^=\n]*=\s*)(["\'])%s\2' % (name, re.escape(old)), r"\g<1>\g<2>%s\g<2>" % new, text)
    assert n == 1, name
    open(path, "w", encoding="utf-8").write(text)
count = 0
for path in glob.glob(engine + "**/*.hx", recursive=True):
    text = open(path, encoding="utf-8").read()
    new, n = re.subn(r"(Assets\.get(?:BitmapData|Music|Sound)\([^\n;]*?), true, false\)", r"\1, true)", text)
    if n:
        open(path, "w", encoding="utf-8").write(new)
        count += n
assert count, "no three-argument asset calls found"

# Startup marks: the last "CNE Mx" / "CNE Sx" line in log.txt names the step that crashes.
main = engine + "backend/system/Main.hx"
def mark(before, name):
    edit(main, before, 'Boot.step("CNE %s");\n\t\t%s' % (name, before))
mark("CrashHandler.init();", "M1 crash handler")
mark("addChild(game = new FunkinGame(", "M2 game")
mark("addChild(framerateSprite = new", "M3 fps counter")
mark("SystemInfo.init();", "M4 system info")
mark("WindowUtils.init();", "S1 window utils")
mark("FunkinCache.init();", "S2 cache")
mark("Paths.assetsTree = new AssetsLibraryList();", "S3 assets")
mark("ShaderResizeFix.init();", "S4 logs and paths")
mark("hscript.Interp.importRedirects =", "S5 scripts")
mark("funkin.options.PlayerSettings.init();", "S6 player settings")
mark("Conductor.init();", "S7 conductor")
mark("ModsFolder.init();", "S8 mods")
mark("initTransition();\n\t}", "S9 transition")
