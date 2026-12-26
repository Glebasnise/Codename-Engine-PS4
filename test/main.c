#include <stdio.h>
#include <string.h>
#include <orbis/libkernel.h>

// Test: shows a system notification on the PS4.
int main(void)
{
    OrbisNotificationRequest req;
    memset(&req, 0, sizeof(req));
    req.type = NotificationRequest;
    req.targetId = -1;
    req.useIconImageUri = 1;
    strcpy(req.iconUri, "cxml://psnotification/tex_icon_system");
    strcpy(req.message, "Codename PS4: test OK!");

    sceKernelSendNotificationRequest(0, &req, sizeof(req), 0);

    for (;;) sceKernelUsleep(1000000); // close it from the PS4 menu
}
