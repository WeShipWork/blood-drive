// COSMIC in a window of another compositor loses that window for good when a program takes a picture of its display: it draws the
// picture between a frame and the end of the frame, and EGL ends a frame only on the surface that is current. A real display has no such
// surface. This library stands before the real one for COSMIC alone (cosmic.py) and makes the surface current again.
#include <dlfcn.h>
#include <string.h>

typedef void *Any;

static Any real(const char *name) {
    static Any lib;
    if (!lib) lib = dlopen("/usr/lib64/libEGL.so.1", RTLD_NOW);
    return dlsym(lib, name);
}

// The context that drew on a surface last. COSMIC has let go of it when the frame ends.
static Any pen;

static unsigned make(Any display, Any draw, Any read, Any context) {
    if (draw) pen = context;
    return ((unsigned (*)(Any, Any, Any, Any))real("eglMakeCurrent"))(display, draw, read, context);
}

static void hold(Any display, Any surface) {
    if (((Any (*)(int))real("eglGetCurrentSurface"))(0x3059) != surface) make(display, surface, surface, pen);
}

static unsigned swap(Any display, Any surface) {
    hold(display, surface);
    return ((unsigned (*)(Any, Any))real("eglSwapBuffers"))(display, surface);
}

static unsigned swap_part(Any display, Any surface, const int *parts, int count) {
    static unsigned (*with)(Any, Any, const int *, int);
    if (!with) with = ((Any (*)(const char *))real("eglGetProcAddress"))("eglSwapBuffersWithDamageKHR");
    hold(display, surface);
    return with(display, surface, parts, count);
}

Any eglGetProcAddress(const char *name) {
    // COSMIC asks for this one too and then uses the answer for all that follow.
    if (!strcmp(name, "eglGetProcAddress")) return eglGetProcAddress;
    if (!strcmp(name, "eglMakeCurrent")) return make;
    if (!strcmp(name, "eglSwapBuffers")) return swap;
    if (!strncmp(name, "eglSwapBuffersWithDamage", 24)) return swap_part;
    return ((Any (*)(const char *))real("eglGetProcAddress"))(name);
}
