#define _GNU_SOURCE
#include <linux/uinput.h>
#include <linux/input.h>
#include <fcntl.h>
#include <unistd.h>
#include <string.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/ioctl.h>
#include <errno.h>

static void emit(int fd, int type, int code, int val)
{
    struct input_event ie;
    memset(&ie, 0, sizeof(ie));
    ie.type = type;
    ie.code = code;
    ie.value = val;
    if (write(fd, &ie, sizeof(ie)) < 0)
        perror("write");
}

int main(int argc, char **argv)
{
    int target_x = argc > 1 ? atoi(argv[1]) : 300;
    int target_y = argc > 2 ? atoi(argv[2]) : 400;
    int hold = argc > 3 ? atoi(argv[3]) : 60;
    int do_click = argc > 4 ? atoi(argv[4]) : 1;
    int which_btn = argc > 5 ? atoi(argv[5]) : 1; /* 1 = right, 2 = left */

    int fd = open("/dev/uinput", O_WRONLY | O_NONBLOCK);
    if (fd < 0) { perror("open /dev/uinput"); return 1; }

    ioctl(fd, UI_SET_EVBIT, EV_KEY);
    ioctl(fd, UI_SET_EVBIT, EV_REL);
    ioctl(fd, UI_SET_EVBIT, EV_SYN);
    ioctl(fd, UI_SET_KEYBIT, BTN_LEFT);
    ioctl(fd, UI_SET_KEYBIT, BTN_RIGHT);
    ioctl(fd, UI_SET_KEYBIT, BTN_MIDDLE);
    ioctl(fd, UI_SET_RELBIT, REL_X);
    ioctl(fd, UI_SET_RELBIT, REL_Y);
    ioctl(fd, UI_SET_RELBIT, REL_WHEEL);

    struct uinput_setup usetup;
    memset(&usetup, 0, sizeof(usetup));
    usetup.id.bustype = BUS_USB;
    usetup.id.vendor = 0x1234;
    usetup.id.product = 0x5678;
    usetup.id.version = 1;
    strncpy(usetup.name, "Anland Test Mouse", UINPUT_MAX_NAME_SIZE - 1);
    if (ioctl(fd, UI_DEV_SETUP, &usetup) < 0) perror("UI_DEV_SETUP");
    if (ioctl(fd, UI_DEV_CREATE) < 0) perror("UI_DEV_CREATE");

    fprintf(stderr, "virtual mouse created; waiting for Android/Anland to pick it up\n");
    sleep(3);

    /* Park the pointer at the top-left corner via clamping, then move to target. */
    emit(fd, EV_REL, REL_X, -30000);
    emit(fd, EV_REL, REL_Y, -30000);
    emit(fd, EV_SYN, SYN_REPORT, 0);
    usleep(300 * 1000);
    emit(fd, EV_REL, REL_X, target_x);
    emit(fd, EV_REL, REL_Y, target_y);
    emit(fd, EV_SYN, SYN_REPORT, 0);
    usleep(400 * 1000);

    if (do_click) {
        int btn = (which_btn == 2) ? BTN_LEFT : BTN_RIGHT;
        emit(fd, EV_KEY, btn, 1);
        emit(fd, EV_SYN, SYN_REPORT, 0);
        usleep(80 * 1000);
        emit(fd, EV_KEY, btn, 0);
        emit(fd, EV_SYN, SYN_REPORT, 0);
        fprintf(stderr, "%s click sent at target (%d,%d)\n",
                which_btn == 2 ? "BTN_LEFT" : "BTN_RIGHT", target_x, target_y);
    }

    sleep(hold);
    ioctl(fd, UI_DEV_DESTROY);
    close(fd);
    return 0;
}
