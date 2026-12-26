// Not provided by the PS4 libc. Thread-local destructors are simply skipped.
int __cxa_thread_atexit_impl(void (*dtor)(void*), void* obj, void* dso) {
    (void)dtor; (void)obj; (void)dso;
    return 0;
}
