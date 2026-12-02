#include <stdio.h>
#include <EGL/egl.h>
int main(void) {
    const char *s = eglQueryString(EGL_NO_DISPLAY, EGL_EXTENSIONS);
    printf("client extensions: %s\n", s ? s : "(null)");
    return 0;
}
