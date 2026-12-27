"""On C++ targets Lime 8.2.2 passes GLShader objects to glShaderBinary, and the native side reads
each one as id 0, so no shader is ever loaded. Pass the integer ids, as Lime already does for HashLink.
usage: patch-lime-gl-ps4.py LIME_DIR"""
import sys

path = sys.argv[1] + "/src/lime/_internal/backend/native/NativeOpenGLRenderContext.hx"
text = open(path).read()
old = "NativeCFFI.lime_gl_shader_binary(shaders, binaryformat, binary, length);"
new = ("#if !hl\n\t\tvar ids = [for (s in shaders) s.id];\n"
       "\t\tNativeCFFI.lime_gl_shader_binary(ids, binaryformat, binary, length);\n"
       "\t\t#else\n\t\t" + old + "\n\t\t#end")
assert text.count(old) == 1, old
open(path, "w").write(text.replace(old, new))
