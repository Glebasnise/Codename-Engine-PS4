# Codename Engine on PS4 (work in progress)

`generate.sh` turns Codename Engine 1.0.1 into C++, `build.sh` compiles and links it for PS4
(workflow "Codename Engine"). It is not a runnable app yet.

Temporary limits (see `adapt.py` and `ssl_stubs.cpp`):

- no audio visualiser / waveform reading, no audio device switching (needs Codename's Lime fork);
- no HTTPS.

Next: a startup file (what the `lime` tool normally generates), game assets in the package, shaders.
