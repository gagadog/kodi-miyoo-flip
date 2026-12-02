/*
 * uinput-key —— 往 /dev/uinput 注入按键，用于远程测试/兜底映射
 *
 * 用法:
 *   ./uinput-key enter
 *   ./uinput-key ctrl+s
 *   ./uinput-key down down enter
 *
 * 设备名固定为 "miyoo-kodi-kbd"，Kodi 的 libinput 会当成普通键盘。
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>
#include <unistd.h>
#include <linux/uinput.h>
#include <linux/input.h>

static int keycode(const char *n)
{
    struct { const char *n; int c; } map[] = {
        {"enter", KEY_ENTER}, {"esc", KEY_ESC}, {"escape", KEY_ESC},
        {"up", KEY_UP}, {"down", KEY_DOWN}, {"left", KEY_LEFT}, {"right", KEY_RIGHT},
        {"backspace", KEY_BACKSPACE}, {"tab", KEY_TAB}, {"space", KEY_SPACE},
        {"ctrl", KEY_LEFTCTRL}, {"alt", KEY_LEFTALT}, {"shift", KEY_LEFTSHIFT},
        {"s", KEY_S}, {"c", KEY_C}, {"i", KEY_I}, {"x", KEY_X}, {"o", KEY_O},
        {"p", KEY_P}, {"a", KEY_A}, {"b", KEY_B}, {"y", KEY_Y},
        {"pageup", KEY_PAGEUP}, {"pagedown", KEY_PAGEDOWN}, {"home", KEY_HOME},
        {"end", KEY_END}, {"f1", KEY_F1}, {"f2", KEY_F2}, {"f3", KEY_F3},
        {"f4", KEY_F4}, {"f5", KEY_F5}, {"f11", KEY_F11}, {"f12", KEY_F12},
        {"printscreen", KEY_SYSRQ}, {"m", KEY_M}, {"k", KEY_K},
        {NULL, 0}
    };
    for (int i = 0; map[i].n; i++)
        if (!strcmp(map[i].n, n)) return map[i].c;
    return -1;
}

static void emit(int fd, int type, int code, int val)
{
    struct input_event ev = {0};
    ev.type = type; ev.code = code; ev.value = val;
    if (write(fd, &ev, sizeof(ev)) != sizeof(ev)) perror("write");
}

int main(int argc, char **argv)
{
    if (argc < 2) { fprintf(stderr, "usage: %s key [key...]\n", argv[0]); return 2; }

    int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
    if (fd < 0) { perror("/dev/uinput"); return 3; }

    ioctl(fd, UI_SET_EVBIT, EV_KEY);
    ioctl(fd, UI_SET_EVBIT, EV_SYN);
    for (int i = 0; i < 256; i++) ioctl(fd, UI_SET_KEYBIT, i);

    struct uinput_setup usetup;
    memset(&usetup, 0, sizeof(usetup));
    snprintf(usetup.name, UINPUT_MAX_NAME_SIZE, "miyoo-kodi-kbd");
    usetup.id.bustype = BUS_USB;
    usetup.id.vendor = 0x1234;
    usetup.id.product = 0x5678;
    usetup.id.version = 1;
    if (ioctl(fd, UI_DEV_SETUP, &usetup) < 0) { perror("UI_DEV_SETUP"); return 4; }
    if (ioctl(fd, UI_DEV_CREATE) < 0) { perror("UI_DEV_CREATE"); return 5; }
    usleep(300000);

    for (int i = 1; i < argc; i++) {
        char buf[64];
        strncpy(buf, argv[i], sizeof(buf) - 1);
        buf[sizeof(buf) - 1] = 0;
        int codes[4], n = 0;
        for (char *p = strtok(buf, "+"); p && n < 4; p = strtok(NULL, "+")) {
            int c = keycode(p);
            if (c < 0) { fprintf(stderr, "unknown key: %s\n", p); return 6; }
            codes[n++] = c;
        }
        for (int k = 0; k < n; k++) emit(fd, EV_KEY, codes[k], 1);
        emit(fd, EV_SYN, SYN_REPORT, 0);
        usleep(60000);
        for (int k = n - 1; k >= 0; k--) emit(fd, EV_KEY, codes[k], 0);
        emit(fd, EV_SYN, SYN_REPORT, 0);
        usleep(120000);
    }

    usleep(200000);
    ioctl(fd, UI_DEV_DESTROY);
    close(fd);
    return 0;
}
