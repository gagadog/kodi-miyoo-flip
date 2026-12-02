/* gbm-buffers-test —— 复刻 Kodi 的 GBM 缓冲队列，验证 Mali 上会不会 EGL_BAD_ALLOC
 * 用法: ./gbm-buffers-test [cap] [render秒] [idle秒]
 *   cap=1/2/3 表示最多同时 lock 几个 front buffer
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <time.h>
#include <errno.h>

#include <gbm.h>
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>

#ifndef EGL_PLATFORM_GBM_KHR
#define EGL_PLATFORM_GBM_KHR 0x31D7
#endif

static double now_s(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return ts.tv_sec + ts.tv_nsec / 1e9;
}

int main(int argc, char **argv)
{
    int cap = argc > 1 ? atoi(argv[1]) : 2;
    int render_s = argc > 2 ? atoi(argv[2]) : 10;
    int idle_s = argc > 3 ? atoi(argv[3]) : 5;
    if (cap < 1) cap = 1;

    int fd = open("/dev/dri/card0", O_RDWR | O_CLOEXEC);
    if (fd < 0) { perror("open card0"); return 2; }
    struct gbm_device *gbm = gbm_create_device(fd);
    if (!gbm) { fprintf(stderr, "gbm_create_device failed\n"); return 3; }

    PFNEGLGETPLATFORMDISPLAYEXTPROC getPlatformDisplay =
        (PFNEGLGETPLATFORMDISPLAYEXTPROC)eglGetProcAddress("eglGetPlatformDisplayEXT");
    EGLDisplay dpy = getPlatformDisplay ? getPlatformDisplay(EGL_PLATFORM_GBM_KHR, gbm, NULL)
                                        : eglGetDisplay((EGLNativeDisplayType)gbm);
    EGLint major, minor;
    if (dpy == EGL_NO_DISPLAY || !eglInitialize(dpy, &major, &minor)) {
        fprintf(stderr, "eglInitialize failed 0x%x\n", eglGetError()); return 4;
    }
    eglBindAPI(EGL_OPENGL_ES_API);
    EGLint cfg_attr[] = {
        EGL_SURFACE_TYPE, EGL_WINDOW_BIT,
        EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT,
        EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 0,
        EGL_DEPTH_SIZE, 16, EGL_NONE
    };
    EGLConfig cfg; EGLint n = 0;
    if (!eglChooseConfig(dpy, cfg_attr, &cfg, 1, &n) || n < 1) {
        fprintf(stderr, "eglChooseConfig failed 0x%x\n", eglGetError()); return 5;
    }
    EGLint visual = 0;
    eglGetConfigAttrib(dpy, cfg, EGL_NATIVE_VISUAL_ID, &visual);

    struct gbm_surface *gs = gbm_surface_create(gbm, 640, 480, visual,
                                               GBM_BO_USE_SCANOUT | GBM_BO_USE_RENDERING);
    if (!gs) { fprintf(stderr, "gbm_surface_create failed\n"); return 6; }

    PFNEGLCREATEPLATFORMWINDOWSURFACEEXTPROC createPlatformSurface =
        (PFNEGLCREATEPLATFORMWINDOWSURFACEEXTPROC)eglGetProcAddress("eglCreatePlatformWindowSurfaceEXT");
    EGLSurface surf = createPlatformSurface ? createPlatformSurface(dpy, cfg, gs, NULL) : EGL_NO_SURFACE;
    if (surf == EGL_NO_SURFACE) surf = eglCreateWindowSurface(dpy, cfg, gs, NULL);
    if (surf == EGL_NO_SURFACE) { fprintf(stderr, "surface failed\n"); return 7; }

    EGLint ctx_attr[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
    EGLContext ctx = eglCreateContext(dpy, cfg, EGL_NO_CONTEXT, ctx_attr);
    if (!ctx || !eglMakeCurrent(dpy, surf, surf, ctx)) { fprintf(stderr, "ctx failed\n"); return 8; }

    printf("cap=%d render=%ds idle=%ds renderer=%s\n", cap, render_s, idle_s, glGetString(GL_RENDERER));

    struct gbm_bo *q[16]; int nq = 0, frames = 0;
    double t0 = now_s();
    int failed = 0;
    while (now_s() - t0 < render_s) {
        glClearColor(0.1f, 0.2f, 0.3f, 1.0f);
        glClear(GL_COLOR_BUFFER_BIT);
        if (!eglSwapBuffers(dpy, surf)) {
            fprintf(stderr, "swap failed at frame %d: 0x%x\n", frames, eglGetError()); failed = 1; break;
        }
        struct gbm_bo *bo = gbm_surface_lock_front_buffer(gs);
        if (bo && cap > 0) {
            if (nq >= cap) {
                gbm_surface_release_buffer(gs, q[0]);
                memmove(q, q + 1, sizeof(q[0]) * (nq - 1));
                nq--;
            }
            q[nq++] = bo;
        }
        frames++;
        usleep(16000);
    }
    printf("rendered %d frames, locked=%d\n", frames, nq);

    printf("idle %ds ...\n", idle_s);
    sleep(idle_s);

    glClearColor(0.8f, 0.1f, 0.1f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);
    if (!eglSwapBuffers(dpy, surf)) {
        fprintf(stderr, "swap after idle FAILED: 0x%x\n", eglGetError()); failed = 1;
    } else {
        struct gbm_bo *bo = gbm_surface_lock_front_buffer(gs);
        if (bo && cap > 0) {
            if (nq >= cap) { gbm_surface_release_buffer(gs, q[0]); memmove(q, q+1, sizeof(q[0])*(nq-1)); nq--; }
            q[nq++] = bo;
        }
        printf("swap after idle OK\n");
    }
    while (nq > 0) gbm_surface_release_buffer(gs, q[--nq]);
    eglMakeCurrent(dpy, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroyContext(dpy, ctx); eglDestroySurface(dpy, surf); eglTerminate(dpy);
    gbm_surface_destroy(gs); gbm_device_destroy(gbm); close(fd);
    return failed ? 1 : 0;
}
