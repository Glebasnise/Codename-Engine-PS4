// Startup diagnostics for the Lime test. Linked after all libraries, so this
// constructor runs after every other static constructor.
#include <string.h>
#include <orbis/libkernel.h>

extern "C" void diagStep(const char* text) {
    OrbisNotificationRequest req;
    memset(&req, 0, sizeof(req));
    req.type = NotificationRequest;
    req.targetId = -1;
    req.useIconImageUri = 1;
    strcpy(req.iconUri, "cxml://psnotification/tex_icon_system");
    strncpy(req.message, text, sizeof(req.message) - 1);
    sceKernelSendNotificationRequest(0, &req, sizeof(req), 0);
    sceKernelUsleep(1500000);
}

__attribute__((constructor)) static void constructorsDone() { diagStep("LIME 1A: constructors done"); }
