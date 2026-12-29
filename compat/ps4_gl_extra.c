
// Constant vertex attributes for PS4GL_GNM.
//
// Each attribute has its own repeated-value vertex buffer.
// This prevents one attribute's buffer update from changing another.

#include <string.h>
#include <GLES2/gl2.h>

#define VERTICES 65536
#define MAX_TRACKED_ATTRIBS 64

typedef struct {
    GLfloat value[4];
    GLuint buffer;
    GLboolean valid;
} ConstantAttrib;

static ConstantAttrib attribs[MAX_TRACKED_ATTRIBS];
static GLfloat repeated[VERTICES * 4];

static void constant(GLuint index, GLfloat x, GLfloat y,
                     GLfloat z, GLfloat w) {
    GLfloat value[4] = { x, y, z, w };
    GLint previous_array_buffer = 0;
    GLint max_attribs = 0;
    ConstantAttrib* state;
    int n;

    if (index >= MAX_TRACKED_ATTRIBS) return;

    glGetIntegerv(GL_MAX_VERTEX_ATTRIBS, &max_attribs);
    if (max_attribs > 0 && index >= (GLuint)max_attribs)
        return;

    state = &attribs[index];

    glGetIntegerv(GL_ARRAY_BUFFER_BINDING,
                  &previous_array_buffer);

    if (!state->buffer) {
        glGenBuffers(1, &state->buffer);
        if (!state->buffer) return;
        state->valid = GL_FALSE;
    }

    glBindBuffer(GL_ARRAY_BUFFER, state->buffer);

    if (!state->valid ||
        memcmp(state->value, value, sizeof(value)) != 0) {

        for (n = 0; n < VERTICES; ++n)
            memcpy(&repeated[n * 4], value, sizeof(value));

        glBufferData(GL_ARRAY_BUFFER, sizeof(repeated),
                     repeated, GL_STATIC_DRAW);

        memcpy(state->value, value, sizeof(value));
        state->valid = GL_TRUE;
    }

    glVertexAttribPointer(
        index, 4, GL_FLOAT, GL_FALSE,
        4 * sizeof(GLfloat), 0
    );

    glEnableVertexAttribArray(index);

    glBindBuffer(GL_ARRAY_BUFFER,
                 (GLuint)previous_array_buffer);
}

void glVertexAttrib1f(GLuint i, GLfloat x) {
    constant(i, x, 0.0f, 0.0f, 1.0f);
}

void glVertexAttrib1fv(GLuint i, const GLfloat* v) {
    if (v) constant(i, v[0], 0.0f, 0.0f, 1.0f);
}

void glVertexAttrib2f(GLuint i, GLfloat x, GLfloat y) {
    constant(i, x, y, 0.0f, 1.0f);
}

void glVertexAttrib2fv(GLuint i, const GLfloat* v) {
    if (v) constant(i, v[0], v[1], 0.0f, 1.0f);
}

void glVertexAttrib3f(GLuint i, GLfloat x, GLfloat y, GLfloat z) {
    constant(i, x, y, z, 1.0f);
}

void glVertexAttrib3fv(GLuint i, const GLfloat* v) {
    if (v) constant(i, v[0], v[1], v[2], 1.0f);
}

void glVertexAttrib4f(GLuint i, GLfloat x, GLfloat y,
                      GLfloat z, GLfloat w) {
    constant(i, x, y, z, w);
}

void glVertexAttrib4fv(GLuint i, const GLfloat* v) {
    if (v) constant(i, v[0], v[1], v[2], v[3]);
}
