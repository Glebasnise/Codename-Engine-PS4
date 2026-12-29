
"""
PS4 Lime SDL compatibility patch.
Enables joystick/controller events and adds safe device detection.
Usage: patch-lime-ps4.py LIME_DIR
"""
import sys

root = sys.argv[1] + '/project/src/'


def patch(path, anchor, add, before=False):
    p = root + path
    s = open(p).read()
    if anchor not in s:
        sys.exit('anchor not found in %s: %r' % (path, anchor))
    s = s.replace(anchor, add + anchor if before else anchor + add, 1)
    open(p, 'w').write(s)


# ------------------------------------------------------------
# PS4 joystick safe connection
# ------------------------------------------------------------

j = 'backend/sdl/SDLJoystick.cpp'

patch(j, '#include "SDLJoystick.h"\n', '''
#include <stdio.h>
extern "C" void diagStep(const char*);
''', False)

p = root + j
s = open(p).read()

old = """\t\t\tSDL_Joystick* joystick = SDL_JoystickOpen (deviceID);
\t\t\tint id = SDL_JoystickInstanceID (joystick);

\t\t\tif (joystick) {

\t\t\t\tjoysticks[id] = joystick;
\t\t\t\tjoystickIDs[deviceID] = id;
\t\t\t\treturn true;

\t\t\t}
"""

new = """\t\t\tSDL_Joystick* joystick = SDL_JoystickOpen (deviceID);

\t\t\tif (!joystick) {
\t\t\t\tchar msg[256];
\t\t\t\tsnprintf (msg, sizeof(msg),
\t\t\t\t\t"PS4 INPUT: joystick open failed: %d | %s",
\t\t\t\t\tdeviceID, SDL_GetError());
\t\t\t\tdiagStep(msg);
\t\t\t\treturn false;
\t\t\t}

\t\t\tint id = SDL_JoystickInstanceID (joystick);

\t\t\tif (id < 0) {
\t\t\t\tchar msg[256];
\t\t\t\tsnprintf (msg, sizeof(msg),
\t\t\t\t\t"PS4 INPUT: invalid joystick instance: %d",
\t\t\t\t\tdeviceID);
\t\t\t\tdiagStep(msg);
\t\t\t\tSDL_JoystickClose(joystick);
\t\t\t\treturn false;
\t\t\t}

\t\t\tjoysticks[id] = joystick;
\t\t\tjoystickIDs[deviceID] = id;

\t\t\tchar msg[256];
\t\t\tsnprintf (msg, sizeof(msg),
\t\t\t\t"PS4 INPUT: joystick connected id=%d device=%d buttons=%d axes=%d hats=%d",
\t\t\t\tid, deviceID,
\t\t\t\tSDL_JoystickNumButtons(joystick),
\t\t\t\tSDL_JoystickNumAxes(joystick),
\t\t\t\tSDL_JoystickNumHats(joystick));
\t\t\tdiagStep(msg);

\t\t\treturn true;
"""

if old not in s:
    sys.exit('SDLJoystick::Connect anchor not found')

s = s.replace(old, new, 1)
open(p, 'w').write(s)


# ------------------------------------------------------------
# PS4 window / OpenGL backend
# ------------------------------------------------------------

w = 'backend/sdl/SDLWindow.cpp'

patch(w, 'namespace lime {', '''#include "ps4gl.h"
extern "C" void diagStep(const char*);
extern "C" void diagDraw();
static char ps4LastLog[256] = "driver gave no message";

static void ps4Log (const char* text) {
    snprintf (ps4LastLog, sizeof (ps4LastLog), "%s", text);
    diagStep (text);
}

''', True)

patch(w, 'this->flags = flags;\n', '''
        #ifdef LIME_PS4
        sdlWindow = 0;
        ps4glSetLogCallback (ps4Log);

        if (ps4glInit (0)) {
            context = (SDL_GLContext)this;
            diagStep ("PS4 G1: screen ok");
            OpenGLBindings::Init ();
            diagStep ("PS4 G2: GL ready");
        } else {
            char msg[320];
            snprintf (msg, sizeof (msg),
                "PS4: screen init failed | %s", ps4LastLog);
            diagStep (msg);
        }

        return;
        #endif
''')


def method(signature, body):
    patch(w, signature + ' {\n',
          '\n        #ifdef LIME_PS4\n        ' +
          body + '\n        #endif\n')


method('void SDLWindow::ContextFlip ()',
       'if (context) { diagDraw (); ps4glSwapBuffers (); } return;')

method('void SDLWindow::ContextMakeCurrent ()', 'return;')
method('int SDLWindow::GetHeight ()', 'return 1080;')
method('int SDLWindow::GetWidth ()', 'return 1920;')
method('double SDLWindow::GetScale ()', 'return 1;')
method('SDLWindow::~SDLWindow ()', 'return;')

method('const char* SDLWindow::GetContextType ()',
       'diagStep ("PS4 W1: context type");')

method('void SDLWindow::SetTextInputEnabled (bool enabled)',
       'diagStep ("PS4 W2: text input");')


# ------------------------------------------------------------
# OpenGL shader compatibility
# ------------------------------------------------------------

g = 'graphics/opengl/OpenGLBindings.cpp'
s = open(root + g).read()

start = s.index('void lime_gl_shader_binary (value shaders')
guard = s.index('#ifdef LIME_GLES3_API', start)

s = (
    s[:guard] +
    '#if defined(LIME_GLES3_API) || defined(LIME_PS4)' +
    s[guard + len('#ifdef LIME_GLES3_API'):]
)

if s.count('#ifdef HX_LINUX\n\n\t\t\tOpenGLBindings::handle') != 1:
    sys.exit('libGL dlopen not found')

s = s.replace(
    '#ifdef HX_LINUX\n\n\t\t\tOpenGLBindings::handle',
    '#if defined(HX_LINUX) && !defined(LIME_PS4)\n\n\t\t\tOpenGLBindings::handle'
)

call = 'value lime_gl_get_string (int pname) {\n'

if s.count(call) != 1:
    sys.exit('lime_gl_get_string not found')

s = s.replace(
    call,
    call + '''
        diagStep ("PS4 W3: GL string asked");
        if (glGetString (pname))
            diagStep ((const char*)glGetString (pname));
''',
    1
)

s = s.replace(
    'namespace lime {',
    'extern "C" void diagStep(const char*);\\n'
    'extern "C" void ps4ShaderSource(unsigned int, const char*);\\n\\n'
    'namespace lime {',
    1
)

open(root + g, 'w').write(s)


# Prebuilt PS4 shaders
call = 'void lime_gl_shader_source (int handle, HxString source) {\n'

if s.count(call) != 1:
    sys.exit('lime_gl_shader_source not found')

s = s.replace(
    call,
    call + '''
        #ifdef LIME_PS4
        ps4ShaderSource ((unsigned int)handle, source.__s);
        return;
        #endif

''',
    1
)

open(root + g, 'w').write(s)


# ------------------------------------------------------------
# SDL initialization and controller discovery
# ------------------------------------------------------------

a = 'backend/sdl/SDLApplication.cpp'

patch(a, 'namespace lime {',
      'extern "C" void diagStep(const char*);\\n\\n', True)

patch(a, 'void SDLApplication::SetFrameRate (double frameRate) {\n',
      '\n        diagStep ("PS4 W4: frame rate");\n')

p = root + a
s = open(p).read()

call = 'if (SDL_Init (initFlags) != 0) {'

if call not in s or 'SDL_INIT_VIDEO' not in s:
    sys.exit('SDL_Init not found')

s = s.replace(
    call,
    '#ifdef LIME_PS4\n'
    '\t\tinitFlags &= ~SDL_INIT_VIDEO;\n'
    '\t\tinitFlags |= SDL_INIT_EVENTS;\n'
    '\t\t#endif\n\t\t' + call,
    1
)

# Make sure SDL joystick and controller events are enabled.
anchor = 'SDLJoystick::Init ();\n'

if anchor not in s:
    sys.exit('SDLJoystick::Init anchor not found')

discovery = '''
        #ifdef LIME_PS4

        SDL_JoystickEventState (SDL_ENABLE);
        SDL_GameControllerEventState (SDL_ENABLE);
        SDL_PumpEvents ();

        int joystickCount = SDL_NumJoysticks ();

        char countMsg[128];
        snprintf (countMsg, sizeof(countMsg),
            "PS4 INPUT: SDL found %d joystick devices",
            joystickCount);
        diagStep(countMsg);

        for (int i = 0; i < joystickCount; i++) {

            const char* name = SDL_JoystickNameForIndex(i);
            SDL_JoystickGUID guid = SDL_JoystickGetDeviceGUID(i);

            char msg[256];
            snprintf (msg, sizeof(msg),
                "PS4 INPUT: device %d: %s | controller=%d",
                i,
                name ? name : "unknown",
                SDL_IsGameController(i) ? 1 : 0);
            diagStep(msg);

            SDL_Event added;
            SDL_zero (added);
            added.type = SDL_JOYDEVICEADDED;
            added.jdevice.which = i;
            SDL_PushEvent (&added);

            if (SDL_IsGameController(i)) {
                SDL_Event controllerAdded;
                SDL_zero (controllerAdded);
                controllerAdded.type = SDL_CONTROLLERDEVICEADDED;
                controllerAdded.cdevice.which = i;
                SDL_PushEvent (&controllerAdded);
            }
        }

        #endif
'''

s = s.replace(anchor, anchor + discovery, 1)
open(p, 'w').write(s)


# ------------------------------------------------------------
# Forward raw joystick buttons to Lime Gamepad API
# ------------------------------------------------------------

p = root + a
s = open(p).read()

old = """\t\t\t\t\tJoystickEvent::Dispatch (&joystickEvent);

\t\t\t\t\t}
\t\t\t\t\tbreak;

\t\t\t\tcase SDL_JOYBUTTONUP:"""

new = """\t\t\t\t\tJoystickEvent::Dispatch (&joystickEvent);

\t\t\t\t\t\tgamepadEvent.type = GAMEPAD_BUTTON_DOWN;
\t\t\t\t\t\tgamepadEvent.button = event->jbutton.button;
\t\t\t\t\t\tgamepadEvent.id = event->jbutton.which;
\t\t\t\t\t\tGamepadEvent::Dispatch (&gamepadEvent);

\t\t\t\t\t}
\t\t\t\t\tbreak;

\t\t\t\tcase SDL_JOYBUTTONUP:"""

if 'gamepadEvent.type = GAMEPAD_BUTTON_DOWN;' not in s:
    if old not in s:
        sys.exit('Joystick button-down anchor not found')
    s = s.replace(old, new, 1)


old = """\t\t\t\t\tJoystickEvent::Dispatch (&joystickEvent);

\t\t\t\t\t}
\t\t\t\t\tbreak;

\t\t\t\tcase SDL_JOYHATMOTION:"""

new = """\t\t\t\t\tJoystickEvent::Dispatch (&joystickEvent);

\t\t\t\t\t\tgamepadEvent.type = GAMEPAD_BUTTON_UP;
\t\t\t\t\t\tgamepadEvent.button = event->jbutton.button;
\t\t\t\t\t\tgamepadEvent.id = event->jbutton.which;
\t\t\t\t\t\tGamepadEvent::Dispatch (&gamepadEvent);

\t\t\t\t\t}
\t\t\t\t\tbreak;

\t\t\t\tcase SDL_JOYHATMOTION:"""

if 'gamepadEvent.type = GAMEPAD_BUTTON_UP;' not in s:
    if old not in s:
        sys.exit('Joystick button-up anchor not found')
    s = s.replace(old, new, 1)


old = """\t\t\t\t\tJoystickEvent::Dispatch (&joystickEvent);

\t\t\t\t\t}
\t\t\t\t\tbreak;

\t\t\t\tcase SDL_JOYDEVICEREMOVED:"""

new = """\t\t\t\t\tJoystickEvent::Dispatch (&joystickEvent);

\t\t\t\t\t\tgamepadEvent.type = GAMEPAD_CONNECT;
\t\t\t\t\t\tgamepadEvent.id = joystickEvent.id;
\t\t\t\t\t\tGamepadEvent::Dispatch (&gamepadEvent);

\t\t\t\t\t}
\t\t\t\t\tbreak;

\t\t\t\tcase SDL_JOYDEVICEREMOVED:"""

if 'gamepadEvent.type = GAMEPAD_CONNECT;' not in s:
    if old not in s:
        sys.exit('Joystick connect anchor not found')
    s = s.replace(old, new, 1)


old = """\t\t\t\t\tJoystickEvent::Dispatch (&joystickEvent);
\t\t\t\t\tSDLJoystick::Disconnect (event->jdevice.which);"""

new = """\t\t\t\t\tJoystickEvent::Dispatch (&joystickEvent);

\t\t\t\t\t\tgamepadEvent.type = GAMEPAD_DISCONNECT;
\t\t\t\t\t\tgamepadEvent.id = event->jdevice.which;
\t\t\t\t\t\tGamepadEvent::Dispatch (&gamepadEvent);

\t\t\t\t\t\tSDLJoystick::Disconnect (event->jdevice.which);"""

if 'gamepadEvent.type = GAMEPAD_DISCONNECT;' not in s:
    if old not in s:
        sys.exit('Joystick disconnect anchor not found')
    s = s.replace(old, new, 1)

open(p, 'w').write(s)

print('PS4 joystick/controller input patch installed')
