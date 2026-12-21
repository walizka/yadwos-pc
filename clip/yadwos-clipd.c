/* yadwos-clipd: shares the X clipboard of yadwOS with the computer QEMU runs on.
 * Talks over the virtio-serial port "yadwos.clipboard" (/dev/vtcon/yadwos.clipboard).
 * Protocol, both directions: one line per clipboard change, "C <base64 text>\n".
 * Uses xclip(1) to read and set the clipboard. */
#include <fcntl.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <termios.h>
#include <unistd.h>

#define PORT "/dev/vtcon/yadwos.clipboard"
#define MAX (1 << 20)

static const char b64[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

static size_t enc(const unsigned char *in, size_t n, char *out) {
    size_t o = 0;
    for (size_t i = 0; i < n; i += 3) {
        unsigned v = in[i] << 16 | (i + 1 < n ? in[i + 1] << 8 : 0) | (i + 2 < n ? in[i + 2] : 0);
        out[o++] = b64[v >> 18 & 63];
        out[o++] = b64[v >> 12 & 63];
        out[o++] = i + 1 < n ? b64[v >> 6 & 63] : '=';
        out[o++] = i + 2 < n ? b64[v & 63] : '=';
    }
    return o;
}

static size_t dec(const char *in, size_t n, unsigned char *out) {
    size_t o = 0;
    unsigned v = 0;
    int bits = 0;
    for (size_t i = 0; i < n; i++) {
        const char *p = strchr(b64, in[i]);
        if (!p || !in[i]) continue;                   /* skips '=' and junk */
        v = v << 6 | (unsigned)(p - b64);
        bits += 6;
        if (bits >= 8) { bits -= 8; out[o++] = v >> bits & 0xFF; }
    }
    return o;
}

static char *cur;            /* last clipboard text we know about */
static size_t curlen;

static void remember(const char *s, size_t n) {
    free(cur);
    cur = malloc(n + 1);
    memcpy(cur, s, n);
    cur[n] = 0;
    curlen = n;
}

static size_t read_clip(char *buf) {
    FILE *p = popen("xclip -selection clipboard -o 2>/dev/null", "r");
    if (!p) return 0;
    size_t n = fread(buf, 1, MAX, p);
    pclose(p);
    return n;
}

static void set_clip(const char *s, size_t n) {
    FILE *p = popen("xclip -selection clipboard -i 2>/dev/null", "w");
    if (!p) return;
    fwrite(s, 1, n, p);
    pclose(p);
}

int main(void) {
    int fd;
    /* the port is a tty: open without waiting for a modem carrier, then make it a raw 8-bit line */
    while ((fd = open(PORT, O_RDWR | O_NONBLOCK | O_NOCTTY)) < 0) sleep(5);   /* not under QEMU: wait */
    struct termios t;
    if (tcgetattr(fd, &t) == 0) {
        cfmakeraw(&t);
        t.c_cflag |= CLOCAL | CREAD;
        tcsetattr(fd, TCSANOW, &t);
    }
    fcntl(fd, F_SETFL, fcntl(fd, F_GETFL) & ~O_NONBLOCK);
    char *buf = malloc(MAX + 1), *line = malloc(MAX * 2), *out = malloc(MAX * 2);
    unsigned char *txt = malloc(MAX + 1);
    size_t llen = 0;
    remember("", 0);
    for (;;) {
        struct pollfd pf = { fd, POLLIN, 0 };
        if (poll(&pf, 1, 700) > 0) {
            char tmp[65536];
            ssize_t r = read(fd, tmp, sizeof tmp);
            if (r <= 0) { sleep(1); continue; }
            for (ssize_t i = 0; i < r; i++) {
                if (tmp[i] != '\n') { if (llen < MAX * 2 - 1) line[llen++] = tmp[i]; continue; }
                if (llen > 2 && line[0] == 'C') {         /* the computer copied something */
                    size_t n = dec(line + 2, llen - 2, txt);
                    remember((char *)txt, n);
                    set_clip((char *)txt, n);
                }
                llen = 0;
            }
        }
        size_t n = read_clip(buf);                       /* something copied in yadwOS? */
        if (n && (n != curlen || memcmp(buf, cur, n))) {
            remember(buf, n);
            out[0] = 'C'; out[1] = ' ';
            size_t o = enc((unsigned char *)buf, n, out + 2) + 2;
            out[o++] = '\n';
            if (write(fd, out, o) < 0) sleep(1);
        }
    }
}
