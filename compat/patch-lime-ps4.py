"""Turns Lime 8.2.2's SDL window into a PS4 one: the screen belongs to PS4GL_GNM, SDL keeps input and timers.
usage: patch-lime-ps4.py LIME_DIR"""
import sys

root = sys.argv[1] + '/project/src/'


def patch(path, anchor, add, before=False):
    s = open(root + path).read()
    if anchor not in s:
        sys.exit('anchor not found in %s: %r' % (path, anchor))
    s = s.replace(anchor, add + anchor if before else anchor + add, 1)
    open(root + path, 'w').write(s)


w = 'backend/sdl/SDLWindow.cpp'
patch(w, 'namespace lime {', '''#include "ps4gl.h"
extern "C" void diagStep(const char*);

''', True)
patch(w, 'this->flags = flags;\n', '''
		#ifdef LIME_PS4
		sdlWindow = 0;
		if (ps4glInit (0)) {
			context = (SDL_GLContext)this;
			OpenGLBindings::Init ();
		} else {
			diagStep ("PS4: screen init failed");
		}
		return;
		#endif
''')


def method(signature, body):
    patch(w, signature + ' {\n', '\n\t\t#ifdef LIME_PS4\n\t\t' + body + '\n\t\t#endif\n')


method('void SDLWindow::ContextFlip ()', 'if (context) ps4glSwapBuffers (); return;')
method('void SDLWindow::ContextMakeCurrent ()', 'return;')
method('int SDLWindow::GetHeight ()', 'return 1080;')
method('int SDLWindow::GetWidth ()', 'return 1920;')
method('double SDLWindow::GetScale ()', 'return 1;')
method('SDLWindow::~SDLWindow ()', 'return;')

# glShaderBinary is the only way to load shaders here; Lime compiles it out for GLES2
g = 'graphics/opengl/OpenGLBindings.cpp'
s = open(root + g).read()
start = s.index('void lime_gl_shader_binary (value shaders')
guard = s.index('#ifdef LIME_GLES3_API', start)
s = s[:guard] + '#if defined(LIME_GLES3_API) || defined(LIME_PS4)' + s[guard + len('#ifdef LIME_GLES3_API'):]
open(root + g, 'w').write(s)
