// OpenGL is not connected yet (SDL on PS4 has no GL; the GPU goes through Piglet).
// These keep Lime's window code linkable until the graphics stage.
#include "graphics/opengl/OpenGL.h"
#include "graphics/opengl/OpenGLBindings.h"

static void noGetIntegerv(GLenum, GLint* value) { if (value) *value = 0; }
static const GLubyte* noGetString(GLenum) { return (const GLubyte*)""; }

namespace lime {
    decltype(glGetIntegerv) glGetIntegerv = noGetIntegerv;
    decltype(glGetString) glGetString = noGetString;
    int OpenGLBindings::defaultFramebuffer = 0;
    int OpenGLBindings::defaultRenderbuffer = 0;
    bool OpenGLBindings::Init() { return false; }
}
