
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
    if 'applyFlixelEffects' in source:
        s = re.sub(r'void main\(\)\s*\{.*\}', 'void main() { gl_FragColor = texture2D(bitmap, openfl_TextureCoordv); }', s, flags=re.S)
    # it cannot pass arrays between stages: one variable per element (blur shaders)
    for m in list(re.finditer(r'varying\s+(\w+)\s+(\w+)\s*\[\s*(\d+)\s*\]\s*;', s)):
        kind, name, count = m.group(1), m.group(2), int(m.group(3))
        s = s.replace(m.group(0), ''.join('varying %s %s_%d;\n' % (kind, name, i) for i in range(count)))
        s = re.sub(r'\b%s\s*\[\s*(\d+)\s*\]' % name, lambda n: '%s_%s' % (name, n.group(1)), s)
    # the converter's entry point already has a parameter called r
    return re.sub(r'(?<![.\w])r\b', 'radius_', s)


base.simplify = simplify
base.main()
