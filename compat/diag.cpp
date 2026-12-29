// On-screen diagnostic log for the lightweight PS4 test build.
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include "ps4gl.h"
#include "font8x8_basic.h"

#define COLS 60
#define ROWS 14
#define CH 10
#define W (COLS * 8)
#define H (ROWS * CH)

static char lines[ROWS][COLS + 1];
static int used;
static bool changed;

static void addLine(const char* text, int n) {
    if (used == ROWS) {
        memmove(lines[0], lines[1], sizeof(lines[0]) * (ROWS - 1));
        used--;
    }
    memcpy(lines[used], text, n);
    lines[used++][n] = 0;
    changed = true;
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
    int length = (int)strlen(text);
    for (int at = 0; at < length; at += COLS)
        addLine(text + at, length - at < COLS ? length - at : COLS);
}

// Called from ps4glSwapBuffers. Nothing is drawn on screen: messages go to log.txt only.
extern "C" void diagDraw() { }

static struct Started { Started() { diagStep("PS4 TEST: process started"); } } started;
