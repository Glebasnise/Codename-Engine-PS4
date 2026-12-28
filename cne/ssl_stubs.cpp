// PS4 has no mbedTLS build yet: HTTPS is unavailable and says so.
#include <hxcpp.h>
#include <hx/StdLibs.h>

Dynamic _hx_ssl_cert_load_defaults() { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); return Dynamic(); }
Dynamic _hx_ssl_cert_load_file(String file) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); return Dynamic(); }
Dynamic _hx_ssl_cert_load_path(String path) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); return Dynamic(); }
void _hx_ssl_close(Dynamic hssl) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
void _hx_ssl_conf_close(Dynamic hconf) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
Dynamic _hx_ssl_conf_new(bool server) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); return Dynamic(); }
void _hx_ssl_conf_set_ca(Dynamic hconf, Dynamic hcert) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
void _hx_ssl_conf_set_cert(Dynamic hconf, Dynamic hcert, Dynamic hpkey) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
void _hx_ssl_conf_set_servername_callback(Dynamic hconf, Dynamic obj) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
void _hx_ssl_conf_set_verify(Dynamic hconf, int mode) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
void _hx_ssl_handshake(Dynamic handle) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
// called by static initializers while the program starts, so it must not throw
void _hx_ssl_init() { }
Dynamic _hx_ssl_new(Dynamic hconf) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); return Dynamic(); }
int _hx_ssl_recv(Dynamic hssl, Array<unsigned char> buf, int p, int l) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); return int(); }
int _hx_ssl_recv_char(Dynamic hssl) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); return int(); }
int _hx_ssl_send(Dynamic hssl, Array<unsigned char> buf, int p, int l) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); return int(); }
void _hx_ssl_send_char(Dynamic hssl, int v) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
void _hx_ssl_set_hostname(Dynamic hssl, String hostname) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
void _hx_ssl_set_socket(Dynamic hssl, Dynamic hsocket) { hx::Throw(HX_CSTRING("HTTPS is not supported on PS4 yet")); }
