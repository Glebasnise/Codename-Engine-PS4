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
extern "C" void diagDraw();
static char ps4LastLog[256] = "driver gave no message";
static void ps4Log (const char* text) { snprintf (ps4LastLog, sizeof (ps4LastLog), "%s", text); diagStep (text); }

''', True)
patch(w, 'this->flags = flags;\n', '''
		#ifdef LIME_PS4
		sdlWindow = 0;
		if (ps4glInit (0)) {
			context = (SDL_GLContext)this;
			diagStep (\"PS4 G1: screen ok\");
			OpenGLBindings::Init ();
			diagStep (\"PS4 G2: GL ready\");
		} else {
			char msg[320];
			snprintf (msg, sizeof (msg), "PS4: screen init failed | %s", ps4LastLog);
			diagStep (msg);
		}
		return;
		#endif
''')


def method(signature, body):
    patch(w, signature + ' {\n', '\n\t\t#ifdef LIME_PS4\n\t\t' + body + '\n\t\t#endif\n')


method('void SDLWindow::ContextFlip ()', 'if (context) { diagDraw (); ps4glSwapBuffers (); } return;')
method('void SDLWindow::ContextMakeCurrent ()', 'return;')
method('int SDLWindow::GetHeight ()', 'return 1080;')
method('int SDLWindow::GetWidth ()', 'return 1920;')
method('double SDLWindow::GetScale ()', 'return 1;')
method('SDLWindow::~SDLWindow ()', 'return;')
# checkpoints inside the Haxe window setup, to find the crash
method('const char* SDLWindow::GetContextType ()', 'diagStep ("PS4 W1: context type");')
method('void SDLWindow::SetTextInputEnabled (bool enabled)', 'diagStep ("PS4 W2: text input");')

# glShaderBinary is the only way to load shaders here; Lime compiles it out for GLES2
g = 'graphics/opengl/OpenGLBindings.cpp'
s = open(root + g).read()
start = s.index('void lime_gl_shader_binary (value shaders')
guard = s.index('#ifdef LIME_GLES3_API', start)
s = s[:guard] + '#if defined(LIME_GLES3_API) || defined(LIME_PS4)' + s[guard + len('#ifdef LIME_GLES3_API'):]
open(root + g, 'w').write(s)

# no libGL to load on PS4: GL is linked statically
s = open(root + g).read()
if s.count('#ifdef HX_LINUX\n\n\t\t\tOpenGLBindings::handle') != 1:
    sys.exit('libGL dlopen not found')
s = s.replace('#ifdef HX_LINUX\n\n\t\t\tOpenGLBindings::handle', '#if defined(HX_LINUX) && !defined(LIME_PS4)\n\n\t\t\tOpenGLBindings::handle')
open(root + g, 'w').write(s)

# finer checkpoints: GL version query, then frame rate
s = open(root + g).read()
call = 'value lime_gl_get_string (int pname) {\n'
if s.count(call) != 1 or s.count('namespace lime {') < 1:
    sys.exit('lime_gl_get_string not found')
s = s.replace(call, call + '\n\t\tdiagStep ("PS4 W3: GL string asked");\n\t\tif (glGetString (pname)) diagStep ((const char*)glGetString (pname));\n', 1)
s = s.replace('namespace lime {', 'extern "C" void diagStep(const char*);\n\nnamespace lime {', 1)
open(root + g, 'w').write(s)
patch('backend/sdl/SDLApplication.cpp', 'namespace lime {', 'extern "C" void diagStep(const char*);\n\n', True)
patch('backend/sdl/SDLApplication.cpp', 'void SDLApplication::SetFrameRate (double frameRate) {\n', '\n\t\tdiagStep ("PS4 W4: frame rate");\n')

# SDL must not take the screen before PS4GL does: no video subsystem, input and timers only
a = 'backend/sdl/SDLApplication.cpp'
s = open(root + a).read()
call = 'if (SDL_Init (initFlags) != 0) {'
if call not in s or 'SDL_INIT_VIDEO' not in s:
    sys.exit('SDL_Init not found')
s = s.replace(call, '#ifdef LIME_PS4\n\t\tinitFlags &= ~SDL_INIT_VIDEO;\n\t\t#endif\n\t\t' + call, 1)
open(root + a, 'w').write(s)

# if the screen still fails, show the driver's own error text
patch(w, 'sdlWindow = 0;\n', '\t\tps4glSetLogCallback (ps4Log);\n')

# The toolchain's SDL2 PS4 joystick driver counts the pads but never announces them, so Lime
# never opens one. Queue the "device added" events ourselves; Lime ignores a repeated connect.
patch(a, 'SDLJoystick::Init ();\n', '''
		#ifdef LIME_PS4
		for (int i = 0; i < SDL_NumJoysticks (); i++) {
			SDL_Event added;
			SDL_zero (added);
			added.type = SDL_JOYDEVICEADDED;
			added.jdevice.which = i;
			SDL_PushEvent (&added);
		}
		#endif
''')
