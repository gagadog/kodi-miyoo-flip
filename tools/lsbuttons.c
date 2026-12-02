#include <stdio.h>
#include <fcntl.h>
#include <unistd.h>
#include <string.h>
#include <sys/ioctl.h>
#include <linux/input.h>

static int bit_set(const unsigned long *b, int i) {
    return (b[i / (8 * sizeof(long))] >> (i % (8 * sizeof(long)))) & 1UL;
}

int main(int argc, char **argv) {
    const char *dev = argc > 1 ? argv[1] : "/dev/input/event5";
    int fd = open(dev, O_RDONLY);
    if (fd < 0) { perror(dev); return 1; }
    unsigned long keybit[(KEY_MAX + 8 * sizeof(long)) / (8 * sizeof(long))];
    memset(keybit, 0, sizeof(keybit));
    if (ioctl(fd, EVIOCGBIT(EV_KEY, sizeof(keybit)), keybit) < 0) {
        perror("EVIOCGBIT"); return 2;
    }
    int idx = 0;
    for (int i = 0; i <= KEY_MAX; i++) {
        if (!bit_set(keybit, i)) continue;
        if (i >= BTN_MISC)
            printf("joy index %2d  code 0x%03x  %s\n", idx, i,
                   i == BTN_SOUTH ? "BTN_SOUTH/A" :
                   i == BTN_EAST ? "BTN_EAST/B" :
                   i == BTN_NORTH ? "BTN_NORTH/Y" :
                   i == BTN_WEST ? "BTN_WEST/X" :
                   i == BTN_TL ? "BTN_TL/L1" :
                   i == BTN_TR ? "BTN_TR/R1" :
                   i == BTN_TL2 ? "BTN_TL2/L2" :
                   i == BTN_TR2 ? "BTN_TR2/R2" :
                   i == BTN_SELECT ? "BTN_SELECT" :
                   i == BTN_START ? "BTN_START" :
                   i == BTN_MODE ? "BTN_MODE" :
                   i == BTN_THUMBL ? "BTN_THUMBL/L3" :
                   i == BTN_THUMBR ? "BTN_THUMBR/R3" : "other");
        idx++;
    }
    close(fd);
    return 0;
}
