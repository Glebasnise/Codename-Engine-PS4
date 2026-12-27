"""Diagnostics: make hxcpp's main() report its startup stages and any uncaught error.
usage: patch-main-diag.py HXCPP_DIR GENERATED_MAIN_CPP
Only programs that define PS4_DIAG are affected."""
import sys

header = sys.argv[1] + "/include/hx/HxcppMain.h"
text = open(header).read()

# The header holds several entry points; patch only the standard main() at the end
start = text.index("int main(int argc,char **argv)")
head, text = text[:start], text[start:]

def add_after(anchor, code):
    global text
    assert anchor in text, anchor
    text = text.replace(anchor, anchor + "\n#ifdef PS4_DIAG\n" + code + "\n#endif", 1)

add_after("      _hxcpp_argv = argv;\n   #endif", '      diagStep("LIME 1B: main entered");')
add_after("hx::Boot();", '      diagStep("LIME 1C: runtime ready");')
add_after("__boot_all();", '         diagStep("LIME 1D: classes ready");')
add_after("catch (Dynamic e)\n      {", '          diagStep(e == null() ? "LIME error: null" : e->toString().__CStr());')
open(header, "w").write(head + text)

main = sys.argv[2]
source = open(main).read()
open(main, "w").write('#define PS4_DIAG\nextern "C" void diagStep(const char*);\n' + source)
