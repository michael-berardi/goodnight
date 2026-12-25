#!/usr/bin/env bash
# From any directory: core/tests/clack_parity.sh
# Needs Clack and a C11 compiler.
set -euo pipefail
cd "$(dirname "$0")/.."
clack=${CLACK:-"$HOME/.local/bin/clack"}
work=$(mktemp -d "${TMPDIR:-/tmp}/goodnight-parity.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
header=/tmp/goodnight_core.h
archive=/tmp/libgoodnight_core.a

# Use an empty build directory, not a user's warm cache. Measure allocated KiB
# after the release build.
export CLACK_CACHE_DIR="$work/cas"
report() {
    local name=$1 lib=$2
    shift 2
    local disk size
    disk=$(du -sk "$@" | awk '{s += $1} END {print s}')
    size=$(wc -c < "$lib" | tr -d ' ')
    printf '%s: build footprint %s KiB, staticlib %s bytes\n' "$name" "$disk" "$size"
}
TIMEFORMAT='Clack release build: %3R seconds'
time "$clack" build --release --crate-type staticlib --emit-header "$header" -o "$archive" .
report Clack "$archive" "$CLACK_CACHE_DIR" "$archive" "$header"
# Clack's generated header imports clack_rt.h. Take it from this exact build.
rt=$(find "$CLACK_CACHE_DIR" -name clack_rt.h -print -quit)
test -n "$rt"

# tests/reference.txt holds the answers of the Rust program this replaced, for the same 45 cases.
cat >"$work/parity.c" <<'C'
#include "goodnight_core.h"
#include <assert.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Borrowed UTF-8 for the duration of a call, not an owned Clack allocation.
static ClackString str(char *s) { return (ClackString){s, strlen(s), 0}; }
static int row;
static void check(const char *field, double actual, double expected, double tolerance) {
    if (!(fabs(actual - expected) <= tolerance)) {
        fprintf(stderr, "row %d %s: got %.17g, expected %.17g\n", row, field, actual, expected);
        exit(1);
    }
}
#define EQ(a, b) check(#a, (a), (b), 1e-10)
#define TIME(a, b) check(#a, (a), (b), 0.001)

int main(void) {
    char tag, zone[128];
    int curves = 0, schedules = 0;
    while (scanf(" %c", &tag) == 1) {
        ++row;
        if (tag == 'W') {
            double x, k, label, dim, r, g, b, tr, tg, tb, rr, rg, rb, preset;
            assert(scanf("%lf%lf%lf%lf%lf%lf%lf%lf%lf%lf%lf%lf%lf%lf",
                &x,&k,&label,&dim,&r,&g,&b,&tr,&tg,&tb,&rr,&rg,&rb,&preset) == 14);
            GnWarmth w = gn_warmth(x);
            EQ(w.kelvin,k); EQ(w.kelvin_label,label); EQ(w.dim,dim);
            EQ(w.gains.r,r); EQ(w.gains.g,g); EQ(w.gains.b,b);
            EQ(w.tint.r,tr); EQ(w.tint.g,tg); EQ(w.tint.b,tb);
            GnRgb base = {0.15, 0.5, 0.9};
            GnRgb ramp = gn_ramp_sample(w, 0.73, base);
            EQ(ramp.r,rr); EQ(ramp.g,rg); EQ(ramp.b,rb);
            GnEngine manual = gn_set_follow_sun(gn_launch(gn_defaults(), 0), false, 0);
            GnState state = gn_state(gn_set_level(manual, x, 0), (GnSchedule){0});
            EQ(gn_preset_level(state.preset),preset);
            ++curves;
        } else {
            assert(tag == 'S');
            int offset, warms;
            double t, lat, lon, rise, set, night, next, level;
            assert(scanf("%127s%d%lf%lf%lf%lf%lf%lf%d%lf%lf",zone,&offset,&t,&lat,&lon,
                &rise,&set,&night,&warms,&next,&level) == 11);
            GnPlace p = gn_place(str(zone), offset);
            EQ(p.lat,lat); EQ(p.lon,lon);
            GnSchedule s = gn_schedule(p, t, offset);
            TIME(s.sun.sunrise,rise); TIME(s.sun.sunset,set); TIME(s.next_at,next);
            assert(s.sun.elevation >= -90 && s.sun.elevation <= 90);
            check("nightness",s.nightness,night,1e-7); EQ(s.next_warms,warms);
            GnState state = gn_state(gn_launch(gn_defaults(), s.nightness), s);
            check("target_level",state.target_level,level,1e-7);
            EQ(state.target_brightness,1); TIME(state.next_at_ms/1000,next);
            ++schedules;
        }
    }
    assert(curves == 9 && schedules == 36);
    EQ(gn_warmth(NAN).kelvin,6500);
    EQ(gn_warmth(-INFINITY).kelvin,6500);
    EQ(gn_warmth(INFINITY).kelvin,1200);
    assert(gn_should_remove(str("updates.json.tmp"), 0, 3600));
    assert(!gn_should_remove(str("settings.json"), 0, 2592000));
    assert(gn_is_updater_staging_dir(str("Good Night-0.5.2-updater-Ab12cd")));
    assert(gn_is_updater_installer(str("Good Night-0.5.2-installer.exe")));
    printf("C ABI parity: %d warmth/ramp and %d solar/schedule cases passed\n",curves,schedules);
}
C
"${CC:-cc}" -std=c11 -Wall -Wextra -I/tmp -I"$(dirname "$rt")" "$work/parity.c" "$archive" -lm -o "$work/parity"
"$work/parity" <tests/reference.txt
