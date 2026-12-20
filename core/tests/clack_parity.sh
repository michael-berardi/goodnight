#!/usr/bin/env bash
# From any directory: core/tests/clack_parity.sh
# Needs Clack, Cargo (including the Rust crate's git dependencies), and a C11 compiler.
set -euo pipefail
cd "$(dirname "$0")/.."
clack=${CLACK:-"$HOME/.local/bin/clack"}
work=$(mktemp -d "${TMPDIR:-/tmp}/goodnight-parity.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
header=/tmp/goodnight_core.h
archive=/tmp/libgoodnight_core.a

# Use empty build directories, not a user's warm CAS or Cargo target/. Measure
# allocated KiB after the release build, excluding toolchains and source caches.
# Both builds include their respective runtimes and embedded time-zone data.
export CLACK_CACHE_DIR="$work/cas"
export CARGO_TARGET_DIR="$work/target"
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

# Use the original Rust crate via an absolute source path. Keep the extra
# reference test, lockfile and every Cargo build artifact outside the checkout.
awk -v src="$PWD/src/lib.rs" '{ print } /^\[lib\]$/ { print "path = \"" src "\"" }' Cargo.toml >"$work/Cargo.toml"
mkdir "$work/tests"
cat >"$work/tests/reference.rs" <<'RS'
use goodnight_core::{sun, warmth, Settings};
use std::{fs::File, io::Write};

#[test]
fn write_reference() {
    let mut out = File::create(std::env::var("REFERENCE").unwrap()).unwrap();
    for level in [0.0, 0.125, 0.25, 0.45, 0.68, 0.7, 0.85, 0.9375, 1.0] {
        let [r, g, b] = warmth::gains(level);
        let [tr, tg, tb] = warmth::tint(level);
        let ramp = warmth::ramp(level, 0.73, [&[0.15], &[0.5], &[0.9]]);
        writeln!(out, "W {level} {} {} {} {r} {g} {b} {tr} {tg} {tb} {} {} {} {}",
            warmth::kelvin(level), warmth::kelvin_label(level), warmth::dim(level),
            ramp[0][0], ramp[1][0], ramp[2][0], warmth::nearest(level).level).unwrap();
    }
    let settings = Settings::default();
    for (zone, offset, now) in [
        ("America/New_York", -14400, 1718992800.),
        ("Europe/London", 0, 1734782400.),
        ("Asia/Kolkata", 19800, 1704096000.),
        ("Australia/Sydney", 39600, 1734782400.),
        ("Arctic/Longyearbyen", 7200, 1718992800.),
        ("Unknown/Zone", -12600, -3601.),
    ] {
        let p = sun::place(zone, offset);
        let (rise, set) = sun::events(&p, now, offset);
        for t in [now, rise - 450., rise + 60., set - 600., set + 600., set + 3000.] {
            let (r, s) = sun::events(&p, t, offset);
            let n = sun::nightness(&p, t, offset);
            let (warms, next) = sun::next_change(&p, t, offset);
            let level = settings.day_level + (settings.night_level - settings.day_level) * n;
            writeln!(out, "S {zone} {offset} {t} {} {} {r} {s} {n} {} {next} {level}",
                p.lat, p.lon, warms as u8).unwrap();
        }
    }
}
RS
# Resolve/fetch sources outside the timer, then compile only the staticlib.
manifest="$work/Cargo.toml"
cargo fetch --offline --quiet --manifest-path "$manifest" 2>/dev/null || cargo fetch --manifest-path "$manifest"
TIMEFORMAT='Rust release build: %3R seconds'
time cargo rustc --quiet --locked --manifest-path "$manifest" --release --lib --crate-type staticlib
report Rust "$CARGO_TARGET_DIR/release/libgoodnight_core.a" "$CARGO_TARGET_DIR"
export REFERENCE="$work/reference.txt"
cargo test --quiet --locked --manifest-path "$manifest" --lib --test reference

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
        fprintf(stderr, "row %d %s: Clack %.17g, Rust %.17g\n", row, field, actual, expected);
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
"$work/parity" <"$REFERENCE"
