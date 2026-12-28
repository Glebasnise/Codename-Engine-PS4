// Plays an MPEG-1 video (MP2 stereo 48 kHz sound) full screen before the engine starts.
// Decoder: pl_mpeg by Dominic Szablewski (MIT), fetched by build.sh.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <pthread.h>
#include <orbis/libkernel.h>
#include <orbis/AudioOut.h>
#include "ps4gl.h"
#define PL_MPEG_IMPLEMENTATION
#include "pl_mpeg.h"

void diagStep(const char* text);
void* SDL_GL_GetCurrentWindow(void);
void SDL_GL_SwapWindow(void* window);

#define GRAIN 1024
static const char* path;
static volatile int audioStarted;

static void* audio(void* unused) {
    plm_t* plm = plm_create_with_filename(path);
    sceAudioOutInit();   // fails harmlessly if already done
    int port = sceAudioOutOpen(0xFF /* system user */, 0 /* main */, 0, GRAIN, 48000, 1 /* 16-bit stereo */);
    if (!plm || port < 0) {
        diagStep("INTRO: no sound");
        audioStarted = 1;
    } else {
        static int16_t out[GRAIN * 2];
        int used = 0;
        plm_set_video_enabled(plm, 0);
        plm_samples_t* s;
        while ((s = plm_decode_audio(plm))) {
            for (unsigned int i = 0; i < s->count * 2; i++) {
                float v = s->interleaved[i] * 32767.0f;
                out[used++] = v > 32767 ? 32767 : v < -32768 ? -32768 : (int16_t)v;
                if (used == GRAIN * 2) {
                    audioStarted = 1;
                    sceAudioOutOutput(port, out);
                    used = 0;
                }
            }
        }
        sceAudioOutOutput(port, NULL);   // wait for the last block
    }
    audioStarted = 1;
    if (port >= 0) sceAudioOutClose(port);
    if (plm) plm_destroy(plm);
    return unused;
}

void introPlay(const char* file) {
    path = file;
    plm_t* plm = plm_create_with_filename(file);
    if (!plm) {
        diagStep("INTRO: video file not found");
        return;
    }
    plm_set_audio_enabled(plm, 0);
    int w = plm_get_width(plm), h = plm_get_height(plm);
    uint8_t* rgba = (uint8_t*)malloc(w * h * 4);
    uint8_t* flipped = (uint8_t*)malloc(w * h * 4);
    if (w <= 0 || h <= 0 || !rgba || !flipped) {
        diagStep("INTRO: bad video");
        plm_destroy(plm);
        return;
    }
    memset(rgba, 255, w * h * 4);   // the converter leaves alpha alone

    // fit into 1920x1080, keeping the shape
    int dw = 1920, dh = 1920 * h / w;
    if (dh > 1080) { dh = 1080; dw = 1080 * w / h; }
    int x = (1920 - dw) / 2, y = (1080 - dh) / 2;

    GLuint texture, frame;
    glGenTextures(1, &texture);
    glGenFramebuffers(1, &frame);
    void* window = SDL_GL_GetCurrentWindow();

    pthread_t thread;
    int hasThread = pthread_create(&thread, NULL, audio, NULL) == 0;
    while (hasThread && !audioStarted) sceKernelUsleep(1000);
    uint64_t start = sceKernelGetProcessTime();

    diagStep("INTRO: playing");
    plm_frame_t* f;
    while ((f = plm_decode_video(plm))) {
        double late = (sceKernelGetProcessTime() - start) / 1000000.0 - f->time;
        if (late > 0.1) continue;   // too slow: skip drawing, keep in step with the sound
        if (late < 0) sceKernelUsleep((unsigned int)(-late * 1000000));
        plm_frame_to_rgba(f, rgba, w * 4);
        for (int row = 0; row < h; row++)   // GL counts rows from the bottom
            memcpy(flipped + (h - 1 - row) * w * 4, rgba + row * w * 4, w * 4);
        glBindTexture(GL_TEXTURE_2D, texture);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, flipped);
        glBindTexture(GL_TEXTURE_2D, 0);
        glBindFramebuffer(0x8CA9 /* draw */, 0);
        glClearColor(0, 0, 0, 1);
        glClear(GL_COLOR_BUFFER_BIT);
        glBindFramebuffer(0x8CA8 /* read */, frame);
        glFramebufferTexture2D(0x8CA8, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texture, 0);
        glBlitFramebuffer(0, 0, w, h, x, y, x + dw, y + dh, GL_COLOR_BUFFER_BIT, GL_LINEAR);
        glBindFramebuffer(0x8CA8, 0);
        SDL_GL_SwapWindow(window);
    }
    if (hasThread) pthread_join(thread, NULL);
    glDeleteFramebuffers(1, &frame);
    glDeleteTextures(1, &texture);
    free(rgba);
    free(flipped);
    plm_destroy(plm);
    diagStep("INTRO: done");
}
