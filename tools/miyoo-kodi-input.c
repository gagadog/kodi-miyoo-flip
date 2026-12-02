/*
 * miyoo-kodi-input —— 把 MIYOO Player1 手柄映射成 Kodi 能识别的键盘
 *
 * 背景：miyoo_inputd 创建的是一个 0000:0000 / 11键8轴的 Xbox 布局手柄，
 * Kodi 的 peripheral.joystick 没有对应 button map，界面无法导航。
 * 这里直接读 /dev/input/js0，再用 uinput 创建一个普通键盘。
 *
 * 映射:
 *   D-pad / 左摇杆  -> 方向键
 *   A(东) -> Enter   B(南) -> Esc    X(北) -> C(菜单)   Y(西) -> I(信息)
 *   LB -> PageUp    RB -> PageDown  Select -> Backspace
 *   Start -> Space  Guide -> Esc    L3/R3 -> PageUp/PageDown
 *
 * 机器是任天堂布局（A 在右、B 在下、X 在上、Y 在左），而 miyoo_inputd 用
 * BTN_SOUTH/EAST/NORTH/WEST，js 索引按位置排：0=南(B) 1=东(A) 2=北(X) 3=西(Y)，
 * 所以 0/1、2/3 都按 A/B、X/Y 对调。
 *
 * 长按 Start+Select 1.5 秒 = 强制关闭 Kodi（SIGTERM，2 秒后 SIGKILL），
 * 用于 Kodi 卡住、手柄还能动但退不出去的情况。
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include <errno.h>
#include <poll.h>
#include <signal.h>
#include <time.h>
#include <linux/uinput.h>
#include <linux/input.h>
#include <linux/joystick.h>

static volatile sig_atomic_t running = 1;
static int ufd = -1;

static const int btn_keys[16] = {
    KEY_ESC,        /* 0  BTN_SOUTH = B（任天堂布局 B 在下） */
    KEY_ENTER,      /* 1  BTN_EAST  = A（A 在右） */
    KEY_C,          /* 2  BTN_NORTH = X（X 在上）-> 菜单 */
    KEY_I,          /* 3  BTN_WEST  = Y（Y 在左）-> 信息 */
    KEY_PAGEUP,     /* 4  LB */
    KEY_PAGEDOWN,   /* 5  RB */
    KEY_BACKSPACE,  /* 6  Select */
    KEY_SPACE,      /* 7  Start */
    KEY_ESC,        /* 8  Guide */
    KEY_PAGEUP,     /* 9  L3 */
    KEY_PAGEDOWN,   /* 10 R3 */
};

static void emit(int type, int code, int val)
{
    struct input_event ev;
    memset(&ev, 0, sizeof(ev));
    ev.type = type;
    ev.code = code;
    ev.value = val;
    if (write(ufd, &ev, sizeof(ev)) != sizeof(ev))
        perror("write uinput");
}

static void key(int code, int down)
{
    emit(EV_KEY, code, down ? 1 : 0);
    emit(EV_SYN, SYN_REPORT, 0);
}

static void on_signal(int sig)
{
    (void)sig;
    running = 0;
}

#define COMBO_HOLD_MS 1500

static long long now_ms(void)
{
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (long long)ts.tv_sec * 1000 + ts.tv_nsec / 1000000;
}

/* 长按 Start+Select：先 SIGTERM 让 Kodi 保存退出，2 秒后还在就 SIGKILL。
 * Kodi 退出后 launch.sh 的 cleanup 会恢复原版 UI。 */
static void force_quit_kodi(void)
{
    fprintf(stderr, "[combo] force quit kodi\n");
    system("killall -TERM kodi.bin 2>/dev/null");
    usleep(2000000);
    system("killall -KILL kodi.bin 2>/dev/null");
    running = 0;
}

static int create_keyboard(void)
{
    int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
    if (fd < 0) { perror("/dev/uinput"); return -1; }

    ioctl(fd, UI_SET_EVBIT, EV_KEY);
    ioctl(fd, UI_SET_EVBIT, EV_SYN);
    ioctl(fd, UI_SET_EVBIT, EV_REP);

    /* 必须让 udev 把设备识别为 keyboard（ID_INPUT_KEYBOARD=1）。
     * 只注册少数几个键时 udev 只给 ID_INPUT_KEY，libinput 不会当键盘用。 */
    for (int k = 0; k < 256; k++)
        ioctl(fd, UI_SET_KEYBIT, k);

    struct uinput_setup usetup;
    memset(&usetup, 0, sizeof(usetup));
    snprintf(usetup.name, UINPUT_MAX_NAME_SIZE, "miyoo-kodi-input");
    usetup.id.bustype = BUS_USB;
    usetup.id.vendor = 0x1234;
    usetup.id.product = 0x5678;
    usetup.id.version = 1;

    if (ioctl(fd, UI_DEV_SETUP, &usetup) < 0) { perror("UI_DEV_SETUP"); close(fd); return -1; }
    if (ioctl(fd, UI_DEV_CREATE) < 0) { perror("UI_DEV_CREATE"); close(fd); return -1; }
    return fd;
}

int main(void)
{
    signal(SIGTERM, on_signal);
    signal(SIGINT, on_signal);

    ufd = create_keyboard();
    if (ufd < 0) return 1;

    int js = -1;
    const char *jspath = getenv("MIYOO_JS_DEV");
    if (!jspath || !*jspath) jspath = "/dev/input/js0";
    for (int i = 0; i < 50 && js < 0; i++) {
        js = open(jspath, O_RDONLY | O_NONBLOCK);
        if (js < 0) usleep(100000);
    }
    if (js < 0) { perror(jspath); ioctl(ufd, UI_DEV_DESTROY); close(ufd); return 2; }

    int axis_key[8];
    for (int i = 0; i < 8; i++) axis_key[i] = -1;

    int btn_down[16];
    for (int i = 0; i < 16; i++) btn_down[i] = 0;
    long long combo_start = 0;

    struct pollfd pfd = { .fd = js, .events = POLLIN };

    while (running) {
        int pr = poll(&pfd, 1, 200);
        if (pr < 0 && errno != EINTR) break;

        if (pr > 0) {
            struct js_event e;
            while (read(js, &e, sizeof(e)) == sizeof(e)) {
                unsigned char type = e.type & ~JS_EVENT_INIT;
                if (type == JS_EVENT_BUTTON) {
                    if (e.number < 16) btn_down[e.number] = e.value ? 1 : 0;
                    if (e.number < 11) {
                        int k = btn_keys[e.number];
                        if (getenv("MIYOO_INPUT_DEBUG"))
                            fprintf(stderr, "btn %d -> key %d val %d\n", e.number, k, e.value);
                        key(k, e.value ? 1 : 0);
                    }
                } else if (type == JS_EVENT_AXIS && e.number < 8) {
                    int n = e.number;
                    int k = -1;
                    if (getenv("MIYOO_INPUT_DEBUG"))
                        fprintf(stderr, "axis %d val %d\n", n, e.value);
                    if (n == 6 || n == 0)       /* d-pad X / left stick X */
                        k = e.value < -8000 ? KEY_LEFT : (e.value > 8000 ? KEY_RIGHT : -1);
                    else if (n == 7 || n == 1)  /* d-pad Y / left stick Y */
                        k = e.value < -8000 ? KEY_UP : (e.value > 8000 ? KEY_DOWN : -1);
                    else
                        continue;
                    if (axis_key[n] != k) {
                        if (axis_key[n] >= 0) key(axis_key[n], 0);
                        if (k >= 0) key(k, 1);
                        axis_key[n] = k;
                    }
                }
            }
        }

        /* Start(7) + Select(6) 同时按住 */
        if (btn_down[6] && btn_down[7]) {
            if (combo_start == 0)
                combo_start = now_ms();
            else if (now_ms() - combo_start >= COMBO_HOLD_MS)
                force_quit_kodi();
        } else {
            combo_start = 0;
        }
    }

    for (int i = 0; i < 8; i++)
        if (axis_key[i] >= 0) key(axis_key[i], 0);
    close(js);
    ioctl(ufd, UI_DEV_DESTROY);
    close(ufd);
    return 0;
}
