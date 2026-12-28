// On-screen log for the Lime test: the last messages in the top-left corner.
// Every message also goes to /data/codename/log.txt, which survives a crash.
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <orbis/libkernel.h>
#include "ps4gl.h"
#include "font8x8_basic.h"

#define COLS 60
#define ROWS 14
#define CH 10                       // line height in font pixels
#define W (COLS * 8)
#define H (ROWS * CH)

static char lines[ROWS][COLS + 1];
static int used;
static bool changed;
static bool drawn;   // until the first frame the on-screen log cannot be seen

static void addLine(const char* text, int n) {
    if (used == ROWS) {
        memmove(lines[0], lines[1], sizeof(lines[0]) * (ROWS - 1));
        used--;
    }
    memcpy(lines[used], text, n);
    lines[used++][n] = 0;
    changed = true;
}

// used only when there is no screen to write on
static void notify(const char* text) {
    OrbisNotificationRequest req;
    memset(&req, 0, sizeof(req));
    req.type = NotificationRequest;
    req.targetId = -1;
    strncpy(req.message, text, sizeof(req.message) - 1);
    sceKernelSendNotificationRequest(0, &req, sizeof(req), 0);
}

extern "C" void diagStep(const char* text) {
    static bool opened;
    mkdir("/data/codename", 0777);
    FILE* file = fopen("/data/codename/log.txt", opened ? "a" : "w");
    if (file) {
        opened = true;
        fprintf(file, "%s\n", text);
        fclose(file);
    }
    // before the first frame show notifications, and give each time to appear before a crash
    if (!drawn) {
        notify(text);
        sceKernelUsleep(1500000);
    }
    int length = (int)strlen(text);
    for (int at = 0; at < length; at += COLS)
        addLine(text + at, length - at < COLS ? length - at : COLS);
}

// called right before each frame is shown
extern "C" void diagDraw() {
    static GLuint texture, frame;
    static unsigned int pixels[H][W];
    if (!used) return;
    drawn = true;
    if (!texture) {
        glGenTextures(1, &texture);
        glGenFramebuffers(1, &frame);
        changed = true;
    }
    if (changed) {
        for (int y = 0; y < H; y++)
            for (int x = 0; x < W; x++) {
                int row = y / CH, c = x / 8 < (int)strlen(lines[row]) ? (unsigned char)lines[row][x / 8] : ' ';
                bool on = y % CH < 8 && c < 128 && (font8x8_basic[c][y % CH] >> (x % 8) & 1);
                pixels[H - 1 - y][x] = on ? 0xFFFFFFFFu : 0xFF000000u;   // row 0 is the bottom
            }
        glBindTexture(GL_TEXTURE_2D, texture);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, W, H, 0, GL_RGBA, GL_UNSIGNED_BYTE, pixels);
        glBindTexture(GL_TEXTURE_2D, 0);
        changed = false;
    }
    glBindFramebuffer(0x8CA8 /* GL_READ_FRAMEBUFFER */, frame);
    glFramebufferTexture2D(0x8CA8, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texture, 0);
    glBindFramebuffer(0x8CA9 /* GL_DRAW_FRAMEBUFFER */, 0);
    glBlitFramebuffer(0, 0, W, H, 20, 1060 - H * 2, 20 + W * 2, 1060, GL_COLOR_BUFFER_BIT, GL_NEAREST);
    glBindFramebuffer(0x8CA8, 0);
}

// written while the program is still loading: tells a failed load from a crash before main
static struct Started { Started() { diagStep("PS4 0: process started"); } } started;
