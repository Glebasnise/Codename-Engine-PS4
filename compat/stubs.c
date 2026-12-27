// Not provided by the PS4 libc. Thread-local destructors are simply skipped.
int __cxa_thread_atexit_impl(void (*dtor)(void*), void* obj, void* dso) {
    (void)dtor; (void)obj; (void)dso;
    return 0;
}

// Weak "initialise thread_local" hook referenced by OpenAL. The variable needs no
// initialisation, but create-fself rejects the symbol if it stays undefined.
void _ZTHN10ALCcontext13sLocalContextE(void) {}
