// SPDX-License-Identifier: AGPL-3.0-or-later
#include "Serial.h"
#include <sys/ioctl.h>
#include <fcntl.h>
#include <unistd.h>
#include <poll.h>
#include <termios.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

int kvm_open(const char *path) {
    int fd = open(path, O_RDWR | O_NOCTTY | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return -1;
    struct termios t;
    if (ioctl(fd, TIOCEXCL) || tcgetattr(fd, &t)) goto fail;
    cfmakeraw(&t);
    t.c_cflag |= CLOCAL | CREAD;
    t.c_cflag &= ~CRTSCTS;
    if (cfsetspeed(&t, B115200) || tcsetattr(fd, TCSANOW, &t)) goto fail;
    return fd;
fail:
    close(fd);
    return -1;
}

static long long now_ms(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (long long)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

// Single serial worker. Ignore unrelated BLE diagnostics and late replies.
int kvm_send(int fd, const char *command) {
    if (!*command || strlen(command) > 256 || strpbrk(command, "\r\n\x18")) return -1;
    char tag[36], out[320], line[512];
    snprintf(tag, sizeof tag, "@%08x%08x%08x%08x ", arc4random(), arc4random(), arc4random(), arc4random());
    int len = snprintf(out, sizeof out, "\x18%s%s\n", tag, command);
    if (write(fd, out, len) != len) return -1;
    long long deadline = now_ms() + (!strncmp(command,"w:",2) ? 5000 : 700);
    size_t n = 0;
    while (now_ms() < deadline) {
        struct pollfd p = {fd, POLLIN, 0};
        int rc = poll(&p, 1, 40);
        if (rc < 0 || (p.revents & (POLLERR|POLLHUP|POLLNVAL))) return -1;
        if (!rc) continue;
        char buf[256];
        ssize_t bytes = read(fd, buf, sizeof buf);
        if (bytes <= 0) return -1;
        for (ssize_t i = 0; i < bytes; ++i) {
            if (buf[i] != '\n') {
                if (n < sizeof line - 1) line[n++] = buf[i];
                continue;
            }
            line[n] = 0;
            if (!strncmp(line, tag, 34)) return !strncmp(line + 34, "[OK]", 4) ? 0 : -2;
            n = 0;
        }
    }
    return -1;
}
