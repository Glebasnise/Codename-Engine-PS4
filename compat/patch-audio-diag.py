"""Diagnostics: report what Lime does when a sound reaches its end.
usage: patch-audio-diag.py LIME_DIR"""
import sys

path = sys.argv[1] + "/src/lime/_internal/backend/native/NativeAudioSource.hx"
text = open(path).read()

def replace(old, new):
    global text
    assert text.count(old) == 1, old
    text = text.replace(old, new)

def step(message):
    return 'untyped __cpp__("diagStep(\\"%s\\")");' % message

replace("class NativeAudioSource", "@:cppFileCode('extern \"C\" void diagStep(const char*);')\nclass NativeAudioSource")
replace("private function timer_onRun():Void\n\t{\n",
        "private function timer_onRun():Void\n\t{\n\t\t" + step("END 1: sound timer fired") + "\n")
replace("\t\t\tstop();\n\t\t}\n\n\t\tcompleted = true;\n\t\tparent.onComplete.dispatch();\n",
        "\t\t\tstop();\n\t\t}\n\t\t" + step("END 2: sound stopped") + "\n\n\t\tcompleted = true;\n\t\tparent.onComplete.dispatch();\n\t\t"
        + step("END 3: sound end handled") + "\n")
open(path, "w").write(text)
