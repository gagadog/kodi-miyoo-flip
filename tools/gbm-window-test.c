/*
 * gbm-window-test —— 复刻 Kodi 19.4 GBM 后端的显示路径
 *   libmali EGL + gbm_surface + eglCreatePlatformWindowSurfaceEXT + drmModeSetCrtc
 *
 * 用法: ./gbm-window-test [/dev/dri/card0] [秒]
 * 退出码 0 = 成功（EGL 配置、窗口 surface、扫描输出都成功）
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <time.h>
#include <errno.h>

#include <xf86drm.h>
#include <xf86drmMode.h>
#include <gbm.h>
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>

#ifndef EGL_PLATFORM_GBM_KHR
#define EGL_PLATFORM_GBM_KHR 0x31D7
#endif

static int find_output(int fd, drmModeRes **res_out, drmModeConnector **conn_out,
                       drmModeEncoder **enc_out, drmModeCrtc **crtc_out)
{
    drmModeRes *res = drmModeGetResources(fd);
    if (!res) { perror("drmModeGetResources"); return -1; }

    for (int i = 0; i < res->count_connectors; i++) {
        drmModeConnector *conn = drmModeGetConnector(fd, res->connectors[i]);
        if (!conn) continue;
        if (conn->connection == DRM_MODE_CONNECTED && conn->count_modes > 0) {
            drmModeEncoder *enc = NULL;
            if (conn->encoder_id)
                enc = drmModeGetEncoder(fd, conn->encoder_id);
            if (!enc && conn->count_encoders > 0)
                enc = drmModeGetEncoder(fd, conn->encoders[0]);
            if (!enc) { drmModeFreeConnector(conn); continue; }

            drmModeCrtc *crtc = NULL;
            if (enc->crtc_id)
                crtc = drmModeGetCrtc(fd, enc->crtc_id);
            if (!crtc && res->count_crtcs > 0) {
                for (int c = 0; c < res->count_crtcs; c++) {
                    if (enc->possible_crtcs & (1 << c)) {
                        crtc = drmModeGetCrtc(fd, res->crtcs[c]);
                        if (crtc) { enc->crtc_id = res->crtcs[c]; break; }
                    }
                }
            }
            if (!crtc) { drmModeFreeEncoder(enc); drmModeFreeConnector(conn); continue; }

            printf("connector %u (%s) mode %ux%u@%u\n", conn->connector_id,
                   conn->modes[0].name, conn->modes[0].hdisplay,
                   conn->modes[0].vdisplay, conn->modes[0].vrefresh);
            *res_out = res; *conn_out = conn; *enc_out = enc; *crtc_out = crtc;
            return 0;
        }
        drmModeFreeConnector(conn);
    }
    drmModeFreeResources(res);
    fprintf(stderr, "没有已连接的显示输出\n");
    return -1;
}

int main(int argc, char **argv)
{
    const char *dev = argc > 1 ? argv[1] : "/dev/dri/card0";
    int seconds = argc > 2 ? atoi(argv[2]) : 3;
    if (seconds <= 0) seconds = 3;

    int fd = open(dev, O_RDWR | O_CLOEXEC);
    if (fd < 0) { perror(dev); return 2; }

    drmModeRes *res = NULL; drmModeConnector *conn = NULL;
    drmModeEncoder *enc = NULL; drmModeCrtc *crtc = NULL;
    if (find_output(fd, &res, &conn, &enc, &crtc) < 0) return 3;

    drmModeModeInfo mode = conn->modes[0];
    struct gbm_device *gbm = gbm_create_device(fd);
    if (!gbm) { fprintf(stderr, "gbm_create_device 失败\n"); return 4; }

    PFNEGLGETPLATFORMDISPLAYEXTPROC getPlatformDisplay =
        (PFNEGLGETPLATFORMDISPLAYEXTPROC)eglGetProcAddress("eglGetPlatformDisplayEXT");
    EGLDisplay dpy = EGL_NO_DISPLAY;
    if (getPlatformDisplay)
        dpy = getPlatformDisplay(EGL_PLATFORM_GBM_KHR, gbm, NULL);
    if (dpy == EGL_NO_DISPLAY)
        dpy = eglGetDisplay((EGLNativeDisplayType)gbm);

    EGLint major = 0, minor = 0;
    if (dpy == EGL_NO_DISPLAY || !eglInitialize(dpy, &major, &minor)) {
        fprintf(stderr, "eglInitialize 失败 0x%x\n", eglGetError()); return 5;
    }
    printf("EGL %d.%d vendor=%s\n", major, minor, eglQueryString(dpy, EGL_VENDOR));

    eglBindAPI(EGL_OPENGL_ES_API);
    EGLint cfg_attr[] = {
        EGL_SURFACE_TYPE, EGL_WINDOW_BIT,
        EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT,
        EGL_RED_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_BLUE_SIZE, 8, EGL_ALPHA_SIZE, 0,
        EGL_DEPTH_SIZE, 16, EGL_STENCIL_SIZE, 0,
        EGL_SAMPLE_BUFFERS, 0, EGL_SAMPLES, 0,
        EGL_NONE
    };
    EGLConfig cfg; EGLint n = 0;
    if (!eglChooseConfig(dpy, cfg_attr, &cfg, 1, &n) || n < 1) {
        fprintf(stderr, "eglChooseConfig 失败 0x%x\n", eglGetError()); return 6;
    }
    EGLint visual = 0;
    eglGetConfigAttrib(dpy, cfg, EGL_NATIVE_VISUAL_ID, &visual);
    printf("config visual format = 0x%x\n", visual);

    struct gbm_surface *gs = gbm_surface_create(gbm, mode.hdisplay, mode.vdisplay,
                                               visual,
                                               GBM_BO_USE_SCANOUT | GBM_BO_USE_RENDERING);
    if (!gs) { fprintf(stderr, "gbm_surface_create 失败\n"); return 7; }

    PFNEGLCREATEPLATFORMWINDOWSURFACEEXTPROC createPlatformSurface =
        (PFNEGLCREATEPLATFORMWINDOWSURFACEEXTPROC)eglGetProcAddress("eglCreatePlatformWindowSurfaceEXT");
    EGLSurface surf = EGL_NO_SURFACE;
    if (createPlatformSurface) {
        surf = createPlatformSurface(dpy, cfg, gs, NULL);
        printf("eglCreatePlatformWindowSurfaceEXT -> %p (err 0x%x)\n", (void*)surf, eglGetError());
    }
    if (surf == EGL_NO_SURFACE)
        surf = eglCreateWindowSurface(dpy, cfg, gs, NULL);
    if (surf == EGL_NO_SURFACE) { fprintf(stderr, "窗口 surface 创建失败\n"); return 8; }

    EGLint ctx_attr[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
    EGLContext ctx = eglCreateContext(dpy, cfg, EGL_NO_CONTEXT, ctx_attr);
    if (ctx == EGL_NO_CONTEXT) { fprintf(stderr, "context 失败\n"); return 9; }
    if (!eglMakeCurrent(dpy, surf, surf, ctx)) { fprintf(stderr, "MakeCurrent 失败 0x%x\n", eglGetError()); return 10; }

    printf("GL renderer: %s\n", glGetString(GL_RENDERER));

    uint32_t fb_id = 0;
    struct gbm_bo *bo = NULL;
    int frames = 0;
    struct timespec t0, t1;
    clock_gettime(CLOCK_MONOTONIC, &t0);

    for (;;) {
        struct timespec now;
        clock_gettime(CLOCK_MONOTONIC, &now);
        double el = (now.tv_sec - t0.tv_sec) + (now.tv_nsec - t0.tv_nsec) / 1e9;
        if (el >= seconds) break;

        glClearColor((frames & 1) ? 0.8f : 0.1f, 0.2f, 0.6f, 1.0f);
        glClear(GL_COLOR_BUFFER_BIT);
        glFinish();
        if (!eglSwapBuffers(dpy, surf)) {
            fprintf(stderr, "eglSwapBuffers 失败 0x%x\n", eglGetError()); break;
        }

        struct gbm_bo *next = gbm_surface_lock_front_buffer(gs);
        if (!next) { fprintf(stderr, "lock_front_buffer 失败\n"); break; }

        uint32_t handle = gbm_bo_get_handle(next).u32;
        uint32_t stride = gbm_bo_get_stride(next);
        uint32_t fmt = gbm_bo_get_format(next);
        uint32_t new_fb = 0;
        if (!fb_id) {
            if (drmModeAddFB(fd, mode.hdisplay, mode.vdisplay, 24, 32, stride, handle, &fb_id)) {
                fprintf(stderr, "drmModeAddFB 失败: %s\n", strerror(errno)); break;
            }
        }
        int r = drmModeSetCrtc(fd, crtc->crtc_id, fb_id, 0, 0, &conn->connector_id, 1, &mode);
        if (r) {
            fprintf(stderr, "drmModeSetCrtc 失败: %s\n", strerror(errno)); break;
        }
        if (bo) gbm_surface_release_buffer(gs, bo);
        bo = next;
        frames++;
    }

    clock_gettime(CLOCK_MONOTONIC, &t1);
    double total = (t1.tv_sec - t0.tv_sec) + (t1.tv_nsec - t0.tv_nsec) / 1e9;
    printf("frames=%d time=%.2fs fps=%.1f fb=%u\n", frames, total, frames / total, fb_id);

    if (bo) gbm_surface_release_buffer(gs, bo);
    if (fb_id) drmModeRmFB(fd, fb_id);
    eglMakeCurrent(dpy, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
    eglDestroyContext(dpy, ctx);
    eglDestroySurface(dpy, surf);
    eglTerminate(dpy);
    gbm_surface_destroy(gs);
    gbm_device_destroy(gbm);
    drmModeFreeCrtc(crtc); drmModeFreeEncoder(enc);
    drmModeFreeConnector(conn); drmModeFreeResources(res);
    close(fd);
    return frames > 0 ? 0 : 1;
}
