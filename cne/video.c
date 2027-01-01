// Video through the PS4's own player, sceAvPlayer: MP4 (H.264 + AAC stereo 48000 Hz), one at a time.
// Structure layouts follow shadPS4's avplayer.h. Every step is logged: the video is optional,
// so any failure just returns and the engine starts as usual.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <malloc.h>
#include <pthread.h>
#include <orbis/libkernel.h>
#include <orbis/AudioOut.h>
#include "ps4gl.h"

void diagStep(const char* text);
int sceSysmoduleLoadModule(uint16_t id);

typedef struct {
    void* object;
    void* (*allocate)(void*, uint32_t, uint32_t);
    void (*deallocate)(void*, void*);
    void* (*allocateTexture)(void*, uint32_t, uint32_t);
    void (*deallocateTexture)(void*, void*);
} MemAllocator;

typedef struct {
    MemAllocator memory;
    struct { void* object; void* open; void* close; void* readOffset; void* size; } file;
    struct { void* object; void* callback; } event;
    int32_t debugLevel;
    uint32_t basePriority;
    int32_t videoBuffers;
    uint8_t autoStart;
    uint8_t reserved[3];
    const char* language;
} InitData;

typedef struct {
    uint8_t* data;
    uint8_t reserved[4];
    uint64_t timestamp;
    union {
        uint8_t raw[80];
        struct { uint16_t channels; uint8_t reserved[2]; uint32_t rate, size; } audio;
        struct {
            uint32_t width, height;
            float aspect;
            uint8_t language[4];
            uint32_t framerate, cropLeft, cropRight, cropTop, cropBottom, pitch;
            uint8_t lumaDepth, chromaDepth, fullRange;
        } video;
    } details;
} FrameInfo;

void* sceAvPlayerInit(InitData* data);
int sceAvPlayerAddSource(void* player, const char* path);
_Bool sceAvPlayerIsActive(void* player);
_Bool sceAvPlayerGetVideoDataEx(void* player, FrameInfo* info);
_Bool sceAvPlayerGetAudioData(void* player, FrameInfo* info);
int sceAvPlayerStop(void* player);
int sceAvPlayerStart(void* player);
int sceAvPlayerClose(void* player);

static void* memAlloc(void* object, uint32_t align, uint32_t size) {
    return memalign(align < 16 ? 16 : align, size);
}

static void memFree(void* object, void* memory) {
    free(memory);
}

// decoder output must be memory the video hardware can write to
static struct { void* address; off_t physical; size_t size; } blocks[64];

static void* textureAlloc(void* object, uint32_t align, uint32_t size) {
    size_t alignment = align < 0x4000 ? 0x4000 : align;
    size_t length = ((size_t)size + 0x3FFF) & ~(size_t)0x3FFF;
    for (int i = 0; i < 64; i++) {
        if (blocks[i].address) continue;
        off_t physical = 0;
        void* address = NULL;
        if (sceKernelAllocateDirectMemory(0, sceKernelGetDirectMemorySize(), length, alignment, 0, &physical) != 0) break;
        if (sceKernelMapDirectMemory(&address, length, 0x33, 0, physical, alignment) != 0) {
            sceKernelReleaseDirectMemory(physical, length);
            break;
        }
        blocks[i].address = address;
        blocks[i].physical = physical;
        blocks[i].size = length;
        return address;
    }
    diagStep("VIDEO: out of video memory");
    return NULL;
}

static void textureFree(void* object, void* memory) {
    for (int i = 0; i < 64; i++)
        if (memory && blocks[i].address == memory) {
            sceKernelMunmap(memory, blocks[i].size);
            sceKernelReleaseDirectMemory(blocks[i].physical, blocks[i].size);
            blocks[i].address = NULL;
        }
}

static volatile int finished;

// The player reads the file through us: it cannot be relied on to open /app0 by itself.
static FILE* video;
static uint64_t videoSize, videoRead;

static char realPath[1024];

static int fileOpen(void* object, const char* name) {
    video = fopen(realPath, "rb");
    if (!video) {
        diagStep("VIDEO: player could not open the file");
        return -1;
    }
    fseeko(video, 0, SEEK_END);
    videoSize = ftello(video);
    videoRead = 0;
    char text[80];
    snprintf(text, sizeof(text), "VIDEO: opened, %llu bytes", (unsigned long long)videoSize);
    diagStep(text);
    return 0;
}

static int fileClose(void* object) {
    char text[80];
    snprintf(text, sizeof(text), "VIDEO: player closed the file after reading %llu bytes", (unsigned long long)videoRead);
    diagStep(text);
    if (video) fclose(video);
    video = NULL;
    return 0;
}

// the player may call this from several threads
static pthread_mutex_t fileLock = PTHREAD_MUTEX_INITIALIZER;

static int fileReadOffset(void* object, uint8_t* buffer, uint64_t position, uint32_t length) {
    int n = -1;
    pthread_mutex_lock(&fileLock);
    if (video && fseeko(video, position, SEEK_SET) == 0) n = (int)fread(buffer, 1, length, video);
    if (n > 0) videoRead += n;
    pthread_mutex_unlock(&fileLock);
    return n;
}

static uint64_t fileSize(void* object) {
    return videoSize;
}
static void* current;

// what the player reports: the only way to learn why a video does not start
static void onEvent(void* object, int event, int source, void* data) {
    char text[80];
    if (event == 0x20 && data) snprintf(text, sizeof(text), "VIDEO: player warning 0x%08x", *(uint32_t*)data);
    else snprintf(text, sizeof(text), "VIDEO: player event %d", event);
    diagStep(text);
    if (event == 2 /* ready */ && current) {
        snprintf(text, sizeof(text), "VIDEO: start returned 0x%08x", sceAvPlayerStart(current));
        diagStep(text);
    }
}

static void* audio(void* player) {
    static int16_t block[2048 * 2];
    int port = -1;
    uint32_t grain = 0;
    int mute = 0;
    sceAudioOutInit();   // fails harmlessly if already done
    while (!finished) {
        FrameInfo frame;
        memset(&frame, 0, sizeof(frame));
        if (!sceAvPlayerGetAudioData(player, &frame)) {
            sceKernelUsleep(2000);
            continue;
        }
        uint32_t channels = frame.details.audio.channels;
        uint32_t samples = channels ? frame.details.audio.size / (channels * 2) : 0;
        if (mute) continue;
        if (port < 0) {
            if (channels != 2 || frame.details.audio.rate != 48000 || samples < 256 || samples > 2048 || samples % 256) {
                diagStep("VIDEO: no sound, it must be AAC stereo 48000 Hz");
                mute = 1;
                continue;
            }
            grain = samples;
            port = sceAudioOutOpen(0xFF /* system user */, 0 /* main */, 0, grain, 48000, 1 /* 16-bit stereo */);
            if (port < 0) {
                diagStep("VIDEO: no audio port");
                mute = 1;
                continue;
            }
            diagStep("VIDEO: sound started");
        }
        if (samples != grain) continue;
        memcpy(block, frame.data, grain * 4);
        sceAudioOutOutput(port, block);
    }
    if (port >= 0) {
        sceAudioOutOutput(port, NULL);
        sceAudioOutClose(port);
    }
    return NULL;
}

static uint8_t clamp(int v) {
    return v < 0 ? 0 : v > 255 ? 255 : v;
}

// NV12 (BT.709) to RGBA, bottom row first as OpenGL wants it
static void convert(const FrameInfo* frame, uint8_t* rgba, int w, int h, int flip) {
    int pitch = frame->details.video.pitch ? frame->details.video.pitch : frame->details.video.width;
    int full = frame->details.video.fullRange;
    const uint8_t* luma = frame->data;
    const uint8_t* chroma = luma + (size_t)pitch * frame->details.video.height;
    int left = frame->details.video.cropLeft, top = frame->details.video.cropTop;
    for (int y = 0; y < h; y++) {
        const uint8_t* ly = luma + (size_t)(y + top) * pitch + left;
        const uint8_t* uv = chroma + (size_t)((y + top) / 2) * pitch + (left & ~1);
        uint8_t* out = rgba + (size_t)(flip ? h - 1 - y : y) * w * 4;
        for (int x = 0; x < w; x++, out += 4) {
            int Y = full ? ly[x] * 256 : (ly[x] - 16) * 298;
            int U = uv[x & ~1] - 128, V = uv[x | 1] - 128;
            out[0] = clamp((Y + (full ? 403 : 459) * V + 128) >> 8);
            out[1] = clamp((Y - (full ? 48 : 55) * U - (full ? 120 : 136) * V + 128) >> 8);
            out[2] = clamp((Y + (full ? 475 : 541) * U + 128) >> 8);
            out[3] = 255;
        }
    }
}

static void* createPlayer(const char* file) {
    if (sceSysmoduleLoadModule(0x00A5 /* libSceAvPlayer */) != 0) {
        diagStep("VIDEO: player module not loaded");
        return NULL;
    }
    FILE* check = fopen(file, "rb");
    if (!check) {
        diagStep("VIDEO: no such video file");
        return NULL;
    }
    fclose(check);
    snprintf(realPath, sizeof(realPath), "%s", file);
    InitData init;
    memset(&init, 0, sizeof(init));
    init.memory.allocate = memAlloc;
    init.memory.deallocate = memFree;
    init.memory.allocateTexture = textureAlloc;
    init.memory.deallocateTexture = textureFree;
    init.file.open = (void*)fileOpen;
    init.file.close = (void*)fileClose;
    init.file.readOffset = (void*)fileReadOffset;
    init.file.size = (void*)fileSize;
    init.event.callback = (void*)onEvent;
    init.basePriority = 700;
    init.videoBuffers = 2;
    init.autoStart = 1;
    void* player = sceAvPlayerInit(&init);
    if (!player) {
        diagStep("VIDEO: player init failed");
        return NULL;
    }
    current = player;
    if (sceAvPlayerAddSource(player, "/app0/video.mp4") != 0) {
        diagStep("VIDEO: cannot open the video");
        current = NULL;
        sceAvPlayerClose(player);
        return NULL;
    }
    return player;
}

// ---- driven by FlxVideoSprite.hx and VideoCutscene.hx ----
int sceAvPlayerPause(void* player);
int sceAvPlayerResume(void* player);
int sceAvPlayerJumpToTime(void* player, uint64_t milliseconds);
uint64_t sceAvPlayerCurrentTime(void* player);

static void* cut;
static pthread_t cutThread;
static int cutHasThread, cutShown, cutWidth, cutHeight, cutAllocated;
static uint8_t* cutPixels;
static uint64_t cutOpened;

void videoClose(void) {
    if (!cut) return;
    current = NULL;
    finished = 1;
    if (cutHasThread) pthread_join(cutThread, NULL);
    sceAvPlayerStop(cut);
    sceAvPlayerClose(cut);
    cut = NULL;
    free(cutPixels);
    cutPixels = NULL;
    cutAllocated = 0;
}

int videoOpen(const char* file) {
    videoClose();
    cut = createPlayer(file);
    if (!cut) return 0;
    cutOpened = sceKernelGetProcessTime();
    cutShown = cutWidth = cutHeight = 0;
    finished = 0;
    cutHasThread = pthread_create(&cutThread, NULL, audio, cut) == 0;
    return 1;
}

// 1: a new picture is ready, 0: nothing new yet, -1: the video is over or broken
int videoPoll(void) {
    if (!cut) return -1;
    FrameInfo frame;
    memset(&frame, 0, sizeof(frame));
    if (!sceAvPlayerGetVideoDataEx(cut, &frame)) {
        if (sceAvPlayerIsActive(cut)) return 0;
        return !cutShown && sceKernelGetProcessTime() - cutOpened < 10000000 ? 0 : -1;
    }
    int w = frame.details.video.width - frame.details.video.cropLeft - frame.details.video.cropRight;
    int h = frame.details.video.height - frame.details.video.cropTop - frame.details.video.cropBottom;
    if (w <= 0 || h <= 0 || w > 1920 || h > 1088) return -1;
    if (w * h > cutAllocated) {
        free(cutPixels);
        cutPixels = (uint8_t*)malloc((size_t)w * h * 4);
        cutAllocated = cutPixels ? w * h : 0;
        if (!cutPixels) return -1;
    }
    convert(&frame, cutPixels, w, h, 0);
    cutWidth = w;
    cutHeight = h;
    cutShown = 1;
    return 1;
}

int videoWidth(void) { return cutWidth; }
int videoHeight(void) { return cutHeight; }

// into the texture that is bound now; the same size reuses its memory
void videoUpload(void) {
    if (cutShown) glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, cutWidth, cutHeight, 0, GL_RGBA, GL_UNSIGNED_BYTE, cutPixels);
}

void videoPause(void) { if (cut) sceAvPlayerPause(cut); }
void videoResume(void) { if (cut) sceAvPlayerResume(cut); }
void videoRestart(void) { if (cut) sceAvPlayerJumpToTime(cut, 0); }
double videoTime(void) { return cut ? (double)sceAvPlayerCurrentTime(cut) : 0; }
