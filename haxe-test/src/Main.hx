@:cppFileCode('
#include <string.h>
#include <orbis/libkernel.h>

static void ps4Notify(const char* text) {
    OrbisNotificationRequest req;
    memset(&req, 0, sizeof(req));
    req.type = NotificationRequest;
    req.targetId = -1;
    req.useIconImageUri = 1;
    strcpy(req.iconUri, "cxml://psnotification/tex_icon_system");
    strncpy(req.message, text, sizeof(req.message) - 1);
    sceKernelSendNotificationRequest(0, &req, sizeof(req), 0);
}
')
class Main {
    static function main() {
        var words = ["Codename", "PS4:", "Haxe", "OK!"];
        var message = words.join(" ");
        untyped __cpp__("ps4Notify({0}.utf8_str())", message);
        while (true) untyped __cpp__("sceKernelUsleep(1000000)");
    }
}
