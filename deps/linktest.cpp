// Checks that the audio libraries link into a PS4 executable
#include <AL/al.h>
#include <AL/alc.h>
#include <vorbis/vorbisfile.h>
int main() {
    OggVorbis_File file;
    if (ov_fopen("/app0/none.ogg", &file) == 0) ov_clear(&file);
    ALCdevice* device = alcOpenDevice(0);
    ALCcontext* context = alcCreateContext(device, 0);
    alcMakeContextCurrent(context);
    ALuint source;
    alGenSources(1, &source);
    alSourcePlay(source);
    for (;;) {}
}
