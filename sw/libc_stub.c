int putchar(int c);
#include <stdio.h>
#include <stddef.h>
#include <stdint.h>
#include <stdarg.h>

#define UART_TX ((volatile uint8_t *)0x10000000)

extern uint8_t __bss_end;
extern unsigned char doom1_wad[];
extern unsigned int doom1_wad_len;

static uint8_t *heap_ptr = 0;

void *malloc(size_t size) {
    if (!heap_ptr) heap_ptr = &__bss_end;
    size = (size + 7) & ~7U;
    if ((uintptr_t)(heap_ptr + size) >= 0x00F00000U) return NULL;
    void *p = heap_ptr;
    heap_ptr += size;
    return p;
}

void free(void *ptr) { (void)ptr; }

void *calloc(size_t nmemb, size_t size) {
    size_t total = nmemb * size;
    uint8_t *p = (uint8_t *)malloc(total);
    if (p) {
        for (size_t i = 0; i < total; i++) p[i] = 0;
    }
    return p;
}

void *realloc(void *ptr, size_t size) {
    if (!ptr) return malloc(size);
    uint8_t *new_p = (uint8_t *)malloc(size);
    if (new_p) {
        uint8_t *old_p = (uint8_t *)ptr;
        for (size_t i = 0; i < size; i++) new_p[i] = old_p[i];
    }
    return new_p;
}

void *memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    while (n--) *d++ = *s++;
    return dst;
}

void *memmove(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    if (d < s) {
        while (n--) *d++ = *s++;
    } else if (d > s) {
        d += n; s += n;
        while (n--) *--d = *--s;
    }
    return dst;
}

void *memset(void *s, int c, size_t n) {
    uint8_t *p = (uint8_t *)s;
    while (n--) *p++ = (uint8_t)c;
    return s;
}

int memcmp(const void *s1, const void *s2, size_t n) {
    const uint8_t *a = (const uint8_t *)s1, *b = (const uint8_t *)s2;
    while (n--) {
        if (*a != *b) return *a - *b;
        a++; b++;
    }
    return 0;
}

size_t strlen(const char *s) {
    size_t len = 0;
    while (s[len]) len++;
    return len;
}

char *strcpy(char *dst, const char *src) {
    char *r = dst;
    while ((*dst++ = *src++));
    return r;
}

char *strncpy(char *dst, const char *src, size_t n) {
    size_t i = 0;
    for (; i < n && src[i]; i++) dst[i] = src[i];
    for (; i < n; i++) dst[i] = '\0';
    return dst;
}

int strcmp(const char *s1, const char *s2) {
    while (*s1 && (*s1 == *s2)) { s1++; s2++; }
    return *(const uint8_t *)s1 - *(const uint8_t *)s2;
}

int strncmp(const char *s1, const char *s2, size_t n) {
    while (n && *s1 && (*s1 == *s2)) { s1++; s2++; n--; }
    return n ? (*(const uint8_t *)s1 - *(const uint8_t *)s2) : 0;
}

char *strchr(const char *s, int c) {
    while (*s) {
        if (*s == (char)c) return (char *)s;
        s++;
    }
    return (c == 0) ? (char *)s : NULL;
}

char *strrchr(const char *s, int c) {
    const char *last = NULL;
    do {
        if (*s == (char)c) last = s;
    } while (*s++);
    return (char *)last;
}

char *strstr(const char *hay, const char *needle) {
    if (!*needle) return (char *)hay;
    for (; *hay; hay++) {
        const char *h = hay, *n = needle;
        while (*h && *n && (*h == *n)) { h++; n++; }
        if (!*n) return (char *)hay;
    }
    return NULL;
}

char *strdup(const char *s) {
    size_t len = strlen(s) + 1;
    char *p = (char *)malloc(len);
    if (p) memcpy(p, s, len);
    return p;
}

int toupper(int c) { return (c >= 'a' && c <= 'z') ? (c - 32) : c; }
int tolower(int c) { return (c >= 'A' && c <= 'Z') ? (c + 32) : c; }
int isspace(int c) { return c == ' ' || c == '\t' || c == '\n' || c == '\r'; }
int isdigit(int c) { return c >= '0' && c <= '9'; }

int strcasecmp(const char *s1, const char *s2) {
    while (*s1 && (tolower(*s1) == tolower(*s2))) { s1++; s2++; }
    return tolower(*(const uint8_t *)s1) - tolower(*(const uint8_t *)s2);
}

int strncasecmp(const char *s1, const char *s2, size_t n) {
    while (n && *s1 && (tolower(*s1) == tolower(*s2))) { s1++; s2++; n--; }
    return n ? (tolower(*(const uint8_t *)s1) - tolower(*(const uint8_t *)s2)) : 0;
}

int atoi(const char *s) {
    int sign = 1, val = 0;
    while (isspace(*s)) s++;
    if (*s == '-') { sign = -1; s++; }
    else if (*s == '+') s++;
    while (isdigit(*s)) val = val * 10 + (*s++ - '0');
    return sign * val;
}

int abs(int x) { return (x < 0) ? -x : x; }

// Minimal formatted output (vsnprintf / snprintf / printf / fprintf)
static void fmt_put(char *buf, size_t max, size_t *pos, char c) {
    if (buf) {
        if (*pos + 1 < max) buf[*pos] = c;
    } else {
        *UART_TX = (uint8_t)c;
    }
    (*pos)++;
}

int vsnprintf(char *buf, size_t max, const char *fmt, va_list ap) {
    size_t pos = 0;
    #define EMIT(ch) do { if (!buf) putchar(ch); else if (pos + 1 < max) buf[pos] = (ch); pos++; } while (0)

    while (*fmt) {
        if (*fmt != '%') { EMIT(*fmt++); continue; }
        fmt++;

        int zero_pad = 0, width = 0, prec = -1;
        if (*fmt == '-' || *fmt == '+' || *fmt == ' ') fmt++;
        if (*fmt == '0') { zero_pad = 1; fmt++; }
        while (*fmt >= '0' && *fmt <= '9') { width = width * 10 + (*fmt++ - '0'); }
        if (*fmt == '.') {
            fmt++;
            prec = 0;
            while (*fmt >= '0' && *fmt <= '9') { prec = prec * 10 + (*fmt++ - '0'); }
        }
        while (*fmt == 'l' || *fmt == 'h' || *fmt == 'z') fmt++;

        if (*fmt == 's') {
            const char *s = va_arg(ap, const char *);
            if (!s) s = "(null)";
            int len = 0;
            while (s[len] && (prec < 0 || len < prec)) len++;
            for (int i = len; i < width; i++) EMIT(' ');
            for (int i = 0; i < len; i++) EMIT(s[i]);
        } else if (*fmt == 'c') {
            EMIT((char)va_arg(ap, int));
        } else if (*fmt == 'd' || *fmt == 'i' || *fmt == 'u' || *fmt == 'x' || *fmt == 'X' || *fmt == 'p') {
            unsigned int val;
            int neg = 0, base = (*fmt == 'x' || *fmt == 'X' || *fmt == 'p') ? 16 : 10;
            const char *digits = (*fmt == 'X') ? "0123456789ABCDEF" : "0123456789abcdef";
            if (*fmt == 'd' || *fmt == 'i') {
                int sval = va_arg(ap, int);
                if (sval < 0) { neg = 1; val = (unsigned int)(-sval); }
                else val = (unsigned int)sval;
            } else {
                val = va_arg(ap, unsigned int);
            }

            char tmp[32];
            int len = 0;
            if (val == 0) tmp[len++] = '0';
            else while (val) { tmp[len++] = digits[val % base]; val /= base; }

            int min_digits = (prec > len) ? prec : len;
            int total = min_digits + neg;
            if (!zero_pad) for (int i = total; i < width; i++) EMIT(' ');
            if (neg) EMIT('-');
            if (zero_pad) for (int i = total; i < width; i++) EMIT('0');
            for (int i = len; i < min_digits; i++) EMIT('0');
            while (len--) EMIT(tmp[len]);
        } else if (*fmt == '%') {
            EMIT('%');
        }
        if (*fmt) fmt++;
    }

    if (buf && max > 0) buf[pos < max ? pos : max - 1] = '\0';
    return (int)pos;
    #undef EMIT
}

int snprintf(char *buf, size_t max, const char *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    int r = vsnprintf(buf, max, fmt, ap);
    va_end(ap);
    return r;
}

int sprintf(char *buf, const char *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    int r = vsnprintf(buf, 4096, fmt, ap);
    va_end(ap);
    return r;
}

int printf(const char *fmt, ...) {
    va_list ap; va_start(ap, fmt);
    int r = vsnprintf(NULL, 0, fmt, ap);
    va_end(ap);
    return r;
}

int fprintf(void *stream, const char *fmt, ...) {
    (void)stream;
    va_list ap; va_start(ap, fmt);
    int r = vsnprintf(NULL, 0, fmt, ap);
    va_end(ap);
    return r;
}

int puts(const char *s) {
    while (*s) *UART_TX = (uint8_t)*s++;
    *UART_TX = '\n';
    return 0;
}

int putchar(int c) {
    *UART_TX = (uint8_t)c;
    return c;
}

// Virtual in-memory FILE* serving doom1.wad
typedef struct {
    const uint8_t *data;
    size_t size;
    size_t pos;
} VFILE;

static VFILE wad_file;

void *fopen(const char *path, const char *mode) {
    (void)mode;
    if (strstr(path, "doom1.wad") || strstr(path, "DOOM1.WAD")) {
        wad_file.data = doom1_wad;
        wad_file.size = doom1_wad_len;
        wad_file.pos = 0;
        return &wad_file;
    }
    return NULL;
}

size_t fread(void *ptr, size_t size, size_t nmemb, void *stream) {
    VFILE *f = (VFILE *)stream;
    if (!f || !size || !nmemb) return 0;
    size_t bytes = size * nmemb;
    if (f->pos + bytes > f->size) bytes = f->size - f->pos;
    memcpy(ptr, f->data + f->pos, bytes);
    f->pos += bytes;
    return bytes / size;
}

size_t fwrite(const void *ptr, size_t size, size_t nmemb, void *stream) {
    (void)ptr; (void)stream;
    return nmemb;
}

int fseek(void *stream, long offset, int whence) {
    VFILE *f = (VFILE *)stream;
    if (!f) return -1;
    long new_pos = (whence == 0) ? offset : (whence == 1) ? ((long)f->pos + offset) : ((long)f->size + offset);
    if (new_pos < 0) new_pos = 0;
    if ((size_t)new_pos > f->size) new_pos = (long)f->size;
    f->pos = (size_t)new_pos;
    return 0;
}

long ftell(void *stream) {
    VFILE *f = (VFILE *)stream;
    return f ? (long)f->pos : -1L;
}

int fclose(void *stream) { (void)stream; return 0; }
int fflush(void *stream) { (void)stream; return 0; }
int remove(const char *path) { (void)path; return 0; }
int rename(const char *o, const char *n) { (void)o; (void)n; return 0; }
int mkdir(const char *path, int mode) { (void)path; (void)mode; return 0; }
int system(const char *cmd) { (void)cmd; return 0; }
void exit(int status) { (void)status; while (1); }

int sscanf(const char *str, const char *fmt, ...) { (void)str; (void)fmt; return 0; }
int fscanf(void *stream, const char *fmt, ...) { (void)stream; (void)fmt; return 0; }
int vfprintf(void *stream, const char *fmt, va_list ap) {
    (void)stream;
    return vsnprintf(NULL, 0, fmt, ap);
}

double atof(const char *s) {
    return (double)atoi(s);
}

double fabs(double x) {
    return (x < 0.0) ? -x : x;
}
