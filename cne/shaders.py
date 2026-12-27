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
    # the converter's entry point already has a parameter called r
    return re.sub(r'(?<![.\w])r\b', 'radius_', original(source))


base.simplify = simplify
base.main()
