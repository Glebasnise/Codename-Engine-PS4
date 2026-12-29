// Constant vertex attributes. PS4GL_GNM has none, and OpenFL needs them (openfl_Alpha and
// friends are set this way), so each value becomes a buffer that repeats it for every vertex.
#include <stdlib.h>
#include <string.h>
#include <GLES2/gl2.h>

#define VERTICES 65536
#define VALUES 64

static void constant(GLuint index, GLfloat x, GLfloat y, GLfloat z, GLfloat w) {
    static struct { GLfloat v[4]; GLuint buffer; } cache[VALUES];
    static int used, next;
    GLfloat v[4] = { x, y, z, w };
    GLint bound = 0;
    int i;
    glGetIntegerv(GL_ARRAY_BUFFER_BINDING, &bound);
    for (i = 0; i < used; i++)
        if (!memcmp(cache[i].v, v, sizeof(v))) break;
    if (i == used) {
        GLfloat* data = (GLfloat*)malloc(VERTICES * sizeof(v));
        int n;
        if (!data) return;
        for (n = 0; n < VERTICES; n++) memcpy(data + n * 4, v, sizeof(v));
        if (used < VALUES) used++;
        else i = next++ % VALUES;
        if (!cache[i].buffer) glGenBuffers(1, &cache[i].buffer);
        memcpy(cache[i].v, v, sizeof(v));
        glBindBuffer(GL_ARRAY_BUFFER, cache[i].buffer);
        glBufferData(GL_ARRAY_BUFFER, VERTICES * sizeof(v), data, GL_STATIC_DRAW);
        free(data);
    } else {
        glBindBuffer(GL_ARRAY_BUFFER, cache[i].buffer);
    }
    glVertexAttribPointer(index, 4, GL_FLOAT, GL_FALSE, sizeof(v), 0);
    glEnableVertexAttribArray(index);
    glBindBuffer(GL_ARRAY_BUFFER, (GLuint)bound);
}

void glVertexAttrib1f(GLuint i, GLfloat x) { constant(i, x, 0, 0, 1); }
void glVertexAttrib1fv(GLuint i, const GLfloat* v) { constant(i, v[0], 0, 0, 1); }
void glVertexAttrib2f(GLuint i, GLfloat x, GLfloat y) { constant(i, x, y, 0, 1); }
void glVertexAttrib2fv(GLuint i, const GLfloat* v) { constant(i, v[0], v[1], 0, 1); }
void glVertexAttrib3f(GLuint i, GLfloat x, GLfloat y, GLfloat z) { constant(i, x, y, z, 1); }
void glVertexAttrib3fv(GLuint i, const GLfloat* v) { constant(i, v[0], v[1], v[2], 1); }
void glVertexAttrib4f(GLuint i, GLfloat x, GLfloat y, GLfloat z, GLfloat w) { constant(i, x, y, z, w); }
void glVertexAttrib4fv(GLuint i, const GLfloat* v) { constant(i, v[0], v[1], v[2], v[3]); }
