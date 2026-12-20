#include "bezel_platform.h"
#include <CoreGraphics/CoreGraphics.h>
#include <math.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <xlocale.h>

typedef struct {
    CGDirectDisplayID id;
    uint32_t count;
    size_t stride;
    CGGammaValue *base;
} Calibration;

typedef struct {
    double kelvin, brightness;
    bool dry_run;
} Request;

/* Bezel dispatches IPC on the main thread. Only real applies own tables. */
static Calibration *tables;
static uint32_t table_count;
static Request current = {6500, 1, false};

static void reset(void) {
    CGDisplayRestoreColorSyncSettings();
    for (uint32_t i = 0; i < table_count; ++i) free(tables[i].base);
    free(tables);
    tables = NULL;
    table_count = 0;
    current = (Request){6500, 1, false};
}

void bezel_app_shutdown(void) {
    if (table_count) reset();
}

static const char *skip_space(const char *p) {
    return p + strspn(p, " \t\r\n");
}

/* Bezel validates JSON syntax. Accept just this flat object, in any order,
 * requiring an explicit boolean so a malformed dry run can never tint. */
static bool parse_request(const char *p, Request *req) {
    p = skip_space(p);
    if (*p++ != '{') return false;
    unsigned seen = 0;
    for (;;) {
        p = skip_space(p);
        unsigned field;
        if (!strncmp(p, "\"kelvin\"", 8)) { field = 1; p += 8; }
        else if (!strncmp(p, "\"brightness\"", 12)) { field = 2; p += 12; }
        else if (!strncmp(p, "\"dry_run\"", 9)) { field = 4; p += 9; }
        else return false;
        if (seen & field) return false;
        seen |= field;
        p = skip_space(p);
        if (*p++ != ':') return false;
        p = skip_space(p);
        if (field == 4) {
            if (!strncmp(p, "true", 4)) { req->dry_run = true; p += 4; }
            else if (!strncmp(p, "false", 5)) { req->dry_run = false; p += 5; }
            else return false;
        } else {
            char *end;
            double n = strtod_l(p, &end, NULL);
            if (end == p || !isfinite(n)) return false;
            if (field == 1) req->kelvin = n;
            else req->brightness = n;
            p = end;
        }
        p = skip_space(p);
        if (*p == '}') break;
        if (*p++ != ',') return false;
    }
    return seen == 7 && !*skip_space(p + 1) &&
           req->kelvin >= 1900 && req->kelvin <= 6500 &&
           req->brightness >= 0.2 && req->brightness <= 1;
}

/* Tanner Helland's black-body approximation for 1900–6500 K. Normalize
 * against 6500 K so daylight at full brightness preserves every sample. */
static void multipliers(Request req, double rgb[3]) {
    double t = req.kelvin / 100;
    rgb[0] = req.brightness;
    rgb[1] = req.brightness * (99.4708025861 * log(t) - 161.1195681661) /
                             (99.4708025861 * log(65) - 161.1195681661);
    double blue = fmax(0, 138.5177312231 * log(t - 10) - 305.0447927307);
    rgb[2] = req.brightness * blue / (138.5177312231 * log(55) - 305.0447927307);
}

static CGDirectDisplayID *active_displays(uint32_t *count) {
    uint32_t capacity = 0;
    if (CGGetOnlineDisplayList(0, NULL, &capacity) != kCGErrorSuccess) return NULL;
    CGDirectDisplayID *ids = calloc(capacity + 1, sizeof(*ids));
    if (!ids) return NULL;
    uint32_t online = 0;
    if (CGGetOnlineDisplayList(capacity + 1, ids, &online) != kCGErrorSuccess) {
        free(ids);
        return NULL;
    }
    *count = 0;
    for (uint32_t i = 0; i < online; ++i) {
        if (CGDisplayIsActive(ids[i])) ids[(*count)++] = ids[i];
    }
    return ids;
}

static bool capture(Calibration *table, CGDirectDisplayID id) {
    size_t size = CGDisplayGammaTableCapacity(id);
    if (size < 2) size = 256;
    /* Three baseline channels plus three scratch channels for live updates. */
    CGGammaValue *base = calloc(size, 6 * sizeof(*base));
    if (!base) return false;
    table->stride = size;
    table->base = base;
    table->id = id;
    uint32_t n = 0;
    CGError err = CGGetDisplayTransferByTable(id, (uint32_t)size, base, base + size, base + 2*size, &n);
    if (err != kCGErrorSuccess || n < 2 || n > size) {
        /* Match Display.swift's linear fallback for unreadable LUTs. */
        fprintf(stderr, "Good Night: using linear calibration for display %u (CGError %d)\n", id, err);
        n = (uint32_t)size;
        for (size_t i = 0; i < size; ++i)
            base[i] = base[size+i] = base[2*size+i] = (CGGammaValue)i / (n - 1);
    }
    table->count = n;
    return true;
}

static const char *apply(const CGDirectDisplayID *ids, uint32_t count, const double rgb[3]) {
    /* Rebuild on topology changes, never sampling a previously tinted LUT. */
    bool changed = count != table_count;
    for (uint32_t i = 0; !changed && i < count; ++i) changed = ids[i] != tables[i].id;
    if (changed) reset();
    if (!count) return "No active displays";
    if (!tables) {
        tables = calloc(count, sizeof(*tables));
        if (!tables) return "Out of memory";
        table_count = count;
        for (uint32_t i = 0; i < count; ++i) {
            if (!capture(&tables[i], ids[i])) {
                reset();
                return "Could not capture display calibration";
            }
        }
    }
    for (uint32_t i = 0; i < count; ++i) {
        size_t stride = tables[i].stride;
        uint32_t n = tables[i].count;
        CGGammaValue *base = tables[i].base, *out = base + 3*stride;
        for (unsigned c = 0; c < 3; ++c)
            for (uint32_t j = 0; j < n; ++j)
                out[c*stride+j] = base[c*stride+j] * rgb[c];
        CGError err = CGSetDisplayTransferByTable(ids[i], n, out, out + stride, out + 2*stride);
        if (err != kCGErrorSuccess) {
            fprintf(stderr, "Good Night: display %u rejected gamma (CGError %d)\n", ids[i], err);
            reset(); /* Don't leave only some displays tinted. */
            return "Could not set display gamma; restored ColorSync";
        }
    }
    return NULL;
}

char *bezel_app_ipc(const char *cmd, const char *payload_json) {
    bool status = !strcmp(cmd, "native.gamma_status");
    bool restore = !strcmp(cmd, "native.gamma_reset");
    Request req = {0};
    if (!status && !restore) {
        if (strcmp(cmd, "native.gamma_apply")) return bezel_ipc_error("Unknown display command");
        if (!parse_request(payload_json, &req))
            return bezel_ipc_error("Expected kelvin (1900–6500), brightness (0.2–1) and boolean dry_run");
    }
    enum { capacity = 256 };
    char *out = bezel_alloc(capacity);
    if (restore) {
        reset();
        if (out) strcpy(out, "{\"ok\":true}");
        return out;
    }
    if (!out) return bezel_ipc_error("Out of memory");
    uint32_t count;
    CGDirectDisplayID *ids = active_displays(&count);
    if (!ids) {
        bezel_free(out);
        return bezel_ipc_error("Could not enumerate displays");
    }
    if (status) {
        snprintf_l(out, capacity, NULL,
                   "{\"displays\":%u,\"active\":%s,\"kelvin\":%.12g,\"brightness\":%.12g}",
                   count, table_count ? "true" : "false", current.kelvin, current.brightness);
    } else {
        double rgb[3];
        multipliers(req, rgb);
        if (!req.dry_run) {
            const char *error = apply(ids, count, rgb);
            if (error) {
                free(ids);
                bezel_free(out);
                return bezel_ipc_error(error);
            }
            current = req;
        }
        snprintf_l(out, capacity, NULL,
                   "{\"ok\":true,\"displays\":%u,\"r\":%.12g,\"g\":%.12g,\"b\":%.12g}",
                   count, rgb[0], rgb[1], rgb[2]);
    }
    free(ids);
    return out;
}
