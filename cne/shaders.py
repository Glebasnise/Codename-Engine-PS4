"""compat/make-shaders.py with the extra simplifications the engine's shaders need.
usage: shaders.py PS4GL_DIR OUT_DIR SHADER..."""
import importlib.util
import os
import re
import sys

path = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'compat', 'make-shaders.py')
spec = importlib.util.spec_from_file_location('make_shaders', path)
base = importlib.util.module_from_spec(spec)
spec.loader.exec_module(base)
original = base.simplify


def simplify(source):
    s = original(source)
    # it cannot pass arrays between stages: one variable per element (blur shaders)
    for m in list(re.finditer(r'varying\s+(\w+)\s+(\w+)\s*\[\s*(\d+)\s*\]\s*;', s)):
        kind, name, count = m.group(1), m.group(2), int(m.group(3))
        s = s.replace(m.group(0), ''.join('varying %s %s_%d;\n' % (kind, name, i) for i in range(count)))
        s = re.sub(r'\b%s\s*\[\s*(\d+)\s*\]' % name, lambda n: '%s_%s' % (name, n.group(1)), s)
    # the converter's entry point already has a parameter called r
    # alpha arrives far above 1 on PS4 and multiplies every colour to white: keep it in range
    s = re.sub(r'\*\s*openfl_Alphav\b', '* clamp(openfl_Alphav, 0.0, 1.0)', s)
    return re.sub(r'(?<![.\w])r\b', 'radius_', s)


base.simplify = simplify
base.main()
