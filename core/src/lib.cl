// Good Night's deterministic calculation layer. The shell supplies the clock,
// persists settings, and owns all display buffers. No process-global app state.

#[axiom]
extern "C" {
    fn pow(x: f64, y: f64) -> f64;
    fn round(x: f64) -> f64;
    fn floor(x: f64) -> f64;
    fn fabs(x: f64) -> f64;
    fn sin(x: f64) -> f64;
    fn cos(x: f64) -> f64;
    fn asin(x: f64) -> f64;
    fn acos(x: f64) -> f64;
}

const MAX_K: f64 = 6500.0;
const MIN_K: f64 = 1200.0;
const BLUE_FLOOR: f64 = 0.15;
const LAUNCH_BRIGHTNESS: f64 = 0.3;

#[repr(C)]
pub struct GnRgb {
    pub r: f64,
    pub g: f64,
    pub b: f64,
}

#[repr(C)]
pub struct GnWarmth {
    pub kelvin: f64,
    pub kelvin_label: u32,
    pub dim: f64,
    pub gains: GnRgb,
    pub tint: GnRgb,
}

fn clamp(x: f64, lo: f64, hi: f64) -> f64
    requires { lo <= hi }
    ensures { result >= lo && result <= hi }
{
    // Like Rust x.max(lo).min(hi), NaN maps to the lower bound.
    if !(x >= lo) {
        lo
    } else if x > hi {
        hi
    } else {
        x
    }
}

fn unit(x: f64) -> f64
    ensures { result >= 0.0 && result <= 1.0 }
{
    clamp(x, 0.0, 1.0)
}

fn smoothstep(a: f64, b: f64, x: f64) -> f64
    requires { a < b }
    ensures { result >= 0.0 && result <= 1.0 }
{
    let t = unit((x - a) / (b - a));
    t * t * (3.0 - 2.0 * t)
}

fn kelvin(level: f64) -> f64
    requires { level >= 0.0 && level <= 1.0 }
    ensures { result >= MIN_K && result <= MAX_K }
{
    let k = unsafe {
        pow(MIN_K / MAX_K, level)
    };
    clamp(MAX_K * k, MIN_K, MAX_K)
}

fn label(k: f64) -> u32 {
    let steps = unsafe {
        round(k / 50.0)
    };
    (steps * 50.0) as u32
}

fn dim(level: f64) -> f64
    requires { level >= 0.0 && level <= 1.0 }
    ensures { result >= 0.58 && result <= 1.0 }
{
    1.0 - 0.42 * smoothstep(0.7, 1.0, level)
}

fn max(a: f64, b: f64) -> f64 {
    if a > b {
        a
    } else {
        b
    }
}

// Krystek (1985), CIE 1960 uv -> linear sRGB.
fn white_point(t: f64) -> GnRgb {
    let u = (0.860117757 + 0.000154118254 * t + 0.000000128641212 * t * t)
    / (1.0 + 0.000842420235 * t + 0.000000708145163 * t * t);
    let v = (0.317398726 + 0.0000422806245 * t + 0.0000000420481691 * t * t)
    / (1.0 - 0.0000289741816 * t + 0.000000161456053 * t * t);
    let d = 2.0 * u - 8.0 * v + 4.0;
    let x = 3.0 * u / d;
    let y = 2.0 * v / d;
    let cx = x / y;
    let cz = (1.0 - x - y) / y;
    GnRgb {
        r: max(3.2406 * cx - 1.5372 - 0.4986 * cz, 0.0),
        g: max(-0.9689 * cx + 1.8758 + 0.0415 * cz, 0.0),
        b: max(0.0557 * cx - 0.2040 + 1.0570 * cz, 0.0),
    }
}

fn gains(k: f64) -> GnRgb {
    let c = white_point(k);
    let w = white_point(MAX_K);
    let r = c.r / w.r;
    let g = c.g / w.g;
    let b = c.b / w.b;
    let m = max(max(r, g), b);
    unsafe {
        GnRgb {
            r: pow(r / m, 1.0 / 2.2),
            g: pow(g / m, 1.0 / 2.2),
            b: max(pow(b / m, 1.0 / 2.2), BLUE_FLOOR),
        }
    }
}

fn warmth(value: f64) -> GnWarmth {
    let level = unit(value);
    let k = kelvin(level);
    let d = dim(level);
    let g = gains(k);
    GnWarmth {
        kelvin: k, kelvin_label: label(k), dim: d,
        tint: GnRgb {
            r: g.r * d, g: g.g * d, b: g.b * d
        },
        gains: g,
    }
}

#[no_mangle]
pub extern "C" fn gn_warmth(level: f64) -> GnWarmth {
    warmth(level)
}

// Sample i of an evenly spaced UI curve, including both endpoints.
#[no_mangle]
pub extern "C" fn gn_curve_sample(i: usize, count: usize) -> GnWarmth {
    if count < 2 {
        warmth(0.0)
    } else {
        warmth((i as f64) / ((count - 1) as f64))
    }
}

fn knee(e: f64, d: f64) -> f64 {
    let scale = unsafe {
        pow(d, e)
    };
    e * scale
}

// Compute warmth once per display; apply to each sample of its calibration.
#[no_mangle]
pub extern "C" fn gn_ramp_sample(w: GnWarmth, brightness: f64, base: GnRgb) -> GnRgb {
    let k = unit(brightness);
    GnRgb {
        r: knee(base.r, w.dim) * w.gains.r * k,
        g: knee(base.g, w.dim) * w.gains.g * k,
        b: knee(base.b, w.dim) * w.gains.b * k,
    }
}

// Stable indices for shell-localized names: Day, Golden, Sunset, Candle, Night, Midnight.
fn preset(i: u32) -> f64 {
    match i {
        0 => 0.0,
        1 => 0.25,
        2 => 0.45,
        3 => 0.68,
        4 => 0.85,
        _ => 1.0,
    }
}

#[no_mangle]
pub extern "C" fn gn_preset_level(index: u32) -> f64 {
    preset(index)
}

fn nearest(level: f64) -> u32 {
    let mut best: u32 = 0;
    let mut i: u32 = 1;
    while i < 6 {
        let closer = unsafe {
            fabs(preset(i) - level) < fabs(preset(best) - level)
        };
        if closer {
            best = i;
        }
        i += 1;
    }
    best
}

// Solar engine. Latitudes north and longitudes east are positive. All input
// times and engine events are Unix seconds, including before 1970. Offset is
// seconds east of UTC. Elevation is geometric, in degrees above the horizon.
const DAY: f64 = 86400.0;
const RAD: f64 = 0.017453292519943295;
const UNIX_JD: f64 = 2440587.5;

#[repr(C)]
pub struct GnPlace {
    pub lat: f64,
    pub lon: f64,
    pub estimated: bool,
}

fn digits(s: &str, start: usize, count: usize) -> f64 {
    let mut i = start;
    let mut n = 0.0;
    while i < start + count {
        n = 10.0 * n + ((s[i] - 48) as f64);
        i += 1;
    }
    n
}

// zone.tab stores ±DDMM[SS]±DDDMM[SS]. Only parse the embedded IANA data.
fn degrees(s: &str, start: usize, width: usize, end: usize) -> f64 {
    let sign = if s[start] == 45 {
        -1.0
    } else {
        1.0
    };
    let minutes = start + 1 + width;
    let seconds = if end == minutes + 4 {
        digits(s, minutes + 2, 2)
    } else {
        0.0
    };
    sign * (digits(s, start + 1, width) + digits(s, minutes, 2) / 60.0 + seconds / 3600.0)
}

fn coordinates(s: &str) -> GnPlace {
    let split: usize = if s[5] == 43 || s[5] == 45 {
        5
    } else {
        7
    };
    GnPlace {
        lat: degrees(s, 0, 2, split),
        lon: degrees(s, split, 3, s.len()),
        estimated: false,
    }
}

// Resolve once when the time zone changes. For UI text the shell can use the
// final zone component (underscores replaced by spaces) unless estimated is set.
fn place(zone: &str, offset: i32) -> GnPlace {
    let table = include_str!("zone.tab");
    let lines = table.lines();
    let mut i: usize = 0;
    while i < lines.len() {
        if !lines[i].starts_with("#") {
            let fields = lines[i].split("\t");
            if fields.len() >= 3 && fields[2] == zone {
                return coordinates(fields[1]);
            }
        }
        i += 1;
    }
    GnPlace {
        lat: 35.0, lon: (offset as f64) / 240.0, estimated: true
    }
}

#[no_mangle]
pub extern "C" fn gn_place(zone: &str, offset: i32) -> GnPlace {
    place(zone, offset)
}

#[repr(C)]
pub struct GnEvents {
    pub sunrise: f64,
    pub sunset: f64,
    pub elevation: f64,
}

fn wrap(angle: f64) -> f64 {
    let turns = unsafe {
        floor(angle / 360.0)
    };
    angle - turns * 360.0
}

fn events(p: GnPlace, now: f64, offset: i32) -> GnEvents {
    let off = offset as f64;
    let day = unsafe {
        floor((now + off) / DAY)
    };
    let start = day * DAY - off;
    let jd = (start + 43200.0) / DAY + UNIX_JD;
    unsafe {
        let n = round(jd - 2451545.0 + 0.0008);
        let j_star = n - p.lon / 360.0;
        let m = wrap(357.5291 + 0.98560028 * j_star);
        let c = 1.9148 * sin(m * RAD) + 0.02 * sin(2.0 * m * RAD) + 0.0003 * sin(3.0 * m * RAD);
        let lambda = wrap(m + c + 180.0 + 102.9372);
        let transit = 2451545.0 + j_star + 0.0053 * sin(m * RAD) - 0.0069 * sin(2.0 * lambda * RAD);
        let dec = asin(sin(lambda * RAD) * sin(23.44 * RAD));
        let a = sin(p.lat * RAD) * sin(dec);
        let b = cos(p.lat * RAD) * cos(dec);
        let hour = (now - (transit - UNIX_JD) * DAY) * 360.0 / DAY;
        let elevation = asin(clamp(a + b * cos(hour * RAD), -1.0, 1.0)) / RAD;
        let cos_w = (sin(-0.833 * RAD) - a) / b;
        if fabs(cos_w) > 1.0 {
            // Polar day/night: still provide a usable 07:00–19:00 schedule.
            GnEvents {
                sunrise: start + 25200.0, sunset: start + 68400.0, elevation: elevation
            }
        } else {
            let w = acos(cos_w) / RAD;
            GnEvents {
                sunrise: (transit - w / 360.0 - UNIX_JD) * DAY,
                sunset: (transit + w / 360.0 - UNIX_JD) * DAY,
                elevation: elevation,
            }
        }
    }
}

#[no_mangle]
pub extern "C" fn gn_events(p: GnPlace, now: f64, offset: i32) -> GnEvents {
    events(p, now, offset)
}

fn nightness(e: GnEvents, now: f64) -> f64 {
    if now < (e.sunrise + e.sunset) / 2.0 {
        1.0 - smoothstep(e.sunrise - 1800.0, e.sunrise + 900.0, now)
    } else {
        smoothstep(e.sunset - 1200.0, e.sunset + 2400.0, now)
    }
}

#[repr(C)]
pub struct GnSchedule {
    pub sun: GnEvents,
    pub nightness: f64,
    pub next_warms: bool,
    pub next_at: f64,
}

fn schedule(p: GnPlace, now: f64, offset: i32) -> GnSchedule {
    let e = events(p.clone(), now, offset);
    let next = if now < e.sunrise {
        e.sunrise
    } else if now < e.sunset {
        e.sunset
    } else {
        events(p, now + DAY, offset).sunrise
    };
    GnSchedule {
        nightness: nightness(e.clone(), now), next_at: next,
        next_warms: now >= e.sunrise && now < e.sunset, sun: e,
    }
}

#[no_mangle]
pub extern "C" fn gn_schedule(p: GnPlace, now: f64, offset: i32) -> GnSchedule {
    schedule(p, now, offset)
}

// The shell owns these values. Refresh once per minute, on wake, or after
// replacing the place/offset. The edited level is distinct from the automatic
// blend until refresh; disabling changes the target, not the user's choices.
// Set enabled and the update flags directly in settings. Pass GnSchedule.nightness
// as `night` to the functions that need the current day/night blend.
#[repr(C)]
pub struct GnSettings {
    pub enabled: bool,
    pub follow_sun: bool,
    pub manual_level: f64,
    pub day_level: f64,
    pub night_level: f64,
    pub brightness: f64,
    pub auto_update: bool,
    pub install_updates_automatically: bool,
}

#[repr(C)]
pub struct GnEngine {
    pub settings: GnSettings,
    pub level: f64,
}

#[repr(C)]
pub struct GnState {
    pub engine: GnEngine,
    pub target_level: f64,
    pub target_brightness: f64,
    pub kelvin: u32,
    pub preset: u32,
    pub sunrise_ms: f64,
    pub sunset_ms: f64,
    pub next_warms: bool,
    pub next_at_ms: f64,
}

#[no_mangle]
pub extern "C" fn gn_defaults() -> GnSettings {
    GnSettings {
        enabled: true, follow_sun: true, manual_level: 0.45,
        day_level: 0.0, night_level: 0.68, brightness: 1.0,
        auto_update: true, install_updates_automatically: false,
    }
}

fn selected(s: GnSettings, night: f64) -> f64 {
    if s.follow_sun {
        s.day_level + (s.night_level - s.day_level) * unit(night)
    } else {
        s.manual_level
    }
}

#[no_mangle]
pub extern "C" fn gn_launch(settings: GnSettings, night: f64) -> GnEngine {
    let mut s = settings;
    s.brightness = max(s.brightness, LAUNCH_BRIGHTNESS);
    GnEngine {
        level: selected(s.clone(), night), settings: s
    }
}

#[no_mangle]
pub extern "C" fn gn_set_follow_sun(engine: GnEngine, on: bool, night: f64) -> GnEngine {
    let mut a = engine;
    a.settings.follow_sun = on;
    a.level = selected(a.settings.clone(), night);
    a
}

fn set_level(engine: GnEngine, value: f64, night: f64) -> GnEngine {
    let mut a = engine;
    a.level = unit(value);
    if !a.settings.follow_sun {
        a.settings.manual_level = a.level;
    } else if night >= 0.5 {
        a.settings.night_level = a.level;
    } else {
        a.settings.day_level = a.level;
    }
    a.settings.enabled = true;
    a
}

#[no_mangle]
pub extern "C" fn gn_set_level(engine: GnEngine, value: f64, night: f64) -> GnEngine {
    set_level(engine, value, night)
}

fn set_brightness(engine: GnEngine, value: f64) -> GnEngine {
    let mut a = engine;
    a.settings.brightness = unit(value);
    a.settings.enabled = true;
    a
}

#[no_mangle]
pub extern "C" fn gn_set_brightness(engine: GnEngine, value: f64) -> GnEngine {
    set_brightness(engine, value)
}

#[no_mangle]
pub extern "C" fn gn_nudge(engine: GnEngine, level: f64, brightness: f64, night: f64) -> GnEngine {
    let mut a = engine;
    if level != 0.0 {
        let value = a.level + level;
        a = set_level(a, value, night);
    }
    if brightness != 0.0 {
        let value = a.settings.brightness + brightness;
        a = set_brightness(a, value);
    }
    a
}

#[no_mangle]
pub extern "C" fn gn_refresh(engine: GnEngine, night: f64) -> GnEngine {
    let mut a = engine;
    if a.settings.follow_sun {
        let target = selected(a.settings.clone(), night);
        let change = unsafe {
            fabs(target - a.level)
        };
        if change > 0.0005 {
            a.level = target;
        }
    }
    a
}

#[no_mangle]
pub extern "C" fn gn_state(engine: GnEngine, times: GnSchedule) -> GnState {
    GnState {
        target_level: if engine.settings.enabled {
            engine.level
        } else {
            0.0
        },
        target_brightness: if engine.settings.enabled {
            engine.settings.brightness
        } else {
            1.0
        },
        kelvin: label(kelvin(unit(engine.level))), preset: nearest(engine.level),
        sunrise_ms: times.sun.sunrise * 1000.0, sunset_ms: times.sun.sunset * 1000.0,
        next_warms: times.next_warms, next_at_ms: times.next_at * 1000.0,
        engine: engine,
    }
}

// Retention is a pure decision, never a filesystem operation. Only two exact
// names expire. Future timestamps, settings and unknown files always survive.
const TEMP_LIFETIME_SECS: u64 = 3600;
const CHECK_RECORD_LIFETIME_SECS: u64 = 2592000;

fn expired(name: &str, modified: u64, now: u64) -> bool {
    if modified > now {
        return false;
    }
    let age = now - modified;
    if name == "updates.json.tmp" {
        return age >= TEMP_LIFETIME_SECS;
    }
    name == "updates.json" && age >= CHECK_RECORD_LIFETIME_SECS
}

#[no_mangle]
pub extern "C" fn gn_should_remove(name: &str, modified: u64, now: u64) -> bool {
    expired(name, modified, now)
}

fn digit(c: u8) -> bool {
    c >= 48 && c <= 57
}

fn alphanumeric(c: u8) -> bool {
    digit(c) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122)
}

// After a nonempty numeric major and '.', allow the same ASCII version
// characters as the Rust updater: alphanumerics and '.', '-' or '+'.
fn version(s: &str, start: usize, end: usize) -> bool {
    let mut dot = false;
    let mut i = start;
    while i < end {
        let c = s[i];
        if c == 46 && i > start {
            dot = true;
        } else if !dot {
            if !digit(c) {
                return false;
            }
        } else if !alphanumeric(c) && c != 45 && c != 43 {
            return false;
        }
        i += 1;
    }
    dot
}

fn staging(s: &str) -> bool {
    let prefix = "Good Night-";
    if !s.starts_with(prefix) {
        return false;
    }
    let parts = s.split("-updater-");
    if parts.len() != 2 {
        return false;
    }
    if !version(s, prefix.len(), parts[0].len()) {
        return false;
    }
    let suffix = parts[1];
    let mut i: usize = 0;
    while i < suffix.len() {
        if !alphanumeric(suffix[i]) {
            return false;
        }
        i += 1;
    }
    i > 0
}

fn installer(s: &str) -> bool {
    let prefix = "Good Night-";
    let suffix = "-installer.exe";
    if !s.starts_with(prefix) || !s.ends_with(suffix) {
        return false;
    }
    version(s, prefix.len(), s.len() - suffix.len())
}

#[no_mangle]
pub extern "C" fn gn_is_updater_staging_dir(name: &str) -> bool {
    staging(name)
}

#[no_mangle]
pub extern "C" fn gn_is_updater_installer(name: &str) -> bool {
    installer(name)
}

#[test]
fn level_zero_is_identity() {
    let w = warmth(0.0);
    assert!(w.kelvin_label == 6500 && w.dim == 1.0);
    assert!(w.gains.r == 1.0 && w.gains.g == 1.0 && w.gains.b == 1.0);
}

#[test]
fn zone_table() {
    let p = place("America/New_York", -14400);
    assert!(!p.estimated && p.lat > 40.7 && p.lat < 40.8 && p.lon <= -74.0 && p.lon > -74.1);
    let fallback = place("Unknown/Zone", 19800);
    assert!(fallback.estimated && fallback.lat == 35.0 && fallback.lon == 82.5);
}

#[test]
fn retention_boundaries() {
    assert!(!expired("updates.json.tmp", 1, 3600));
    assert!(expired("updates.json.tmp", 0, 3600));
    assert!(!expired("updates.json", 1, 2592000));
    assert!(expired("updates.json", 0, 2592000));
    assert!(!expired("updates.json", 20000, 1));
    assert!(!expired("updates.json.tmp", 20000, 1));
    assert!(!expired("settings.json", 0, 1800000000));
    assert!(!expired("updates.log", 0, 1800000000));
    assert!(!expired("update-check.json", 0, 1800000000));
    assert!(!expired("notes.json", 0, 1800000000));
}

#[test]
fn only_our_updater_files() {
    assert!(staging("Good Night-0.5.2-updater-Ab12cd"));
    assert!(staging("Good Night-10.1-rc+3-updater-7"));
    assert!(!staging("Good Night-updater-Ab12cd"));
    assert!(!staging("Good Night-0.5.2-updater-"));
    assert!(!staging("Good Night-x.y-updater-Ab12cd"));
    assert!(!staging("Good Nightly-0.5.2-updater-Ab12cd"));
    assert!(!staging("Good Night-0.5.2-updater-../x"));
    assert!(!staging("Good Night-0.5.2-updater-a-updater-b"));
    assert!(installer("Good Night-0.5.2-installer.exe"));
    assert!(!installer("Good Night-0.5.2-installer.msi"));
    assert!(!installer("Good Night-0-installer.exe"));
    assert!(!installer("Good Night-installer.exe"));
    assert!(!installer("Good Night-1.0/other-installer.exe"));
}

fn close(a: f64, b: f64, tolerance: f64) -> bool {
    unsafe {
        fabs(a - b) < tolerance
    }
}

#[test]
fn kelvin_labels_and_presets() {
    assert!(warmth(-2.0).kelvin == MAX_K);
    assert!(warmth(2.0).kelvin_label == 1200);
    assert!(warmth(0.68).kelvin_label == 2050);
    assert!(nearest(0.125) == 0);
    let mut i: u32 = 0;
    while i < 6 {
        assert!(nearest(preset(i)) == i);
        i += 1;
    }
}

#[test]
fn curve_and_tint_bounds() {
    let mut last = 6501.0;
    let mut i: usize = 0;
    while i < 257 {
        let w = unsafe {
            gn_curve_sample(i, 257)
        };
        assert!(w.kelvin < last && w.kelvin >= MIN_K);
        assert!(w.kelvin_label % 50 == 0);
        assert!(w.dim >= 0.58 && w.dim <= 1.0);
        assert!(w.gains.r <= 1.0 && w.gains.g <= 1.0);
        assert!(w.gains.b >= BLUE_FLOOR && w.gains.b <= 1.0);
        assert!(w.tint.r == w.gains.r * w.dim && w.tint.b == w.gains.b * w.dim);
        last = w.kelvin;
        i += 1;
    }
    assert!(close(warmth(1.0).tint.b, 0.087, 0.000000001));
}

#[test]
fn knee_is_monotonic_and_ramp_preserves_calibration() {
    let mut i = 0;
    let mut last = 0.0;
    while i < 256 {
        let e = (i as f64) / 255.0;
        let v = knee(e, dim(1.0));
        assert!(v >= last);
        last = v;
        let base = GnRgb {
            r: e, g: e * e, b: 1.0 - e
        };
        let rgb = unsafe {
            gn_ramp_sample(warmth(0.0), 1.0, base.clone())
        };
        assert!(rgb.r == base.r && rgb.g == base.g && rgb.b == base.b);
        let black = unsafe {
            gn_ramp_sample(warmth(0.7), -1.0, base)
        };
        assert!(black.r == 0.0 && black.g == 0.0 && black.b == 0.0);
        i += 1;
    }
}

#[test]
fn zone_coordinates_with_and_without_seconds() {
    let a = coordinates("-3436-05827");
    assert!(a.lat == -34.6 && a.lon == -58.45);
    let b = coordinates("+404251-0740023");
    assert!(close(b.lat, 40.714166667, 0.00000001));
    assert!(close(b.lon, -74.006388889, 0.00000001));
}

#[test]
fn solstice_and_horizon() {
    let ny = place("America/New_York", -14400);
    let s = schedule(ny.clone(), 1718992800.0, -14400);
    assert!(close(s.sun.sunrise, 1718961903.3523, 0.001));
    assert!(close(s.sun.sunset, 1719016241.3572, 0.001));
    assert!(s.nightness == 0.0 && s.next_warms && s.next_at == s.sun.sunset);
    assert!(s.sun.elevation > 68.0 && s.sun.elevation < 69.0);
    let dawn = events(ny, s.sun.sunrise, -14400);
    assert!(close(dawn.elevation, -0.833, 0.000001));
}

#[test]
fn local_midnight_and_polar_fallback() {
    let pole = GnPlace {
        lat: 89.0, lon: 0.0, estimated: false
    };
    let summer = events(pole.clone(), 1718992800.0, 0);
    assert!(summer.sunrise == 1718953200.0 && summer.sunset == 1718996400.0);
    assert!(summer.elevation > 0.0);
    let winter = events(pole, -3601.0, 3600);
    assert!(winter.sunrise == -64800.0 && winter.sunset == -21600.0);
    assert!(winter.elevation < 0.0);
}

#[test]
fn transition_windows_and_next_day() {
    let p = place("America/New_York", -14400);
    let e = events(p.clone(), 1718992800.0, -14400);
    let r = e.sunrise;
    let s = e.sunset;
    assert!(nightness(e.clone(), r - 1800.0) == 1.0);
    assert!(nightness(e.clone(), r - 450.0) == 0.5);
    assert!(nightness(e.clone(), r + 900.0) == 0.0);
    assert!(nightness(e.clone(), s - 1200.0) == 0.0);
    assert!(nightness(e.clone(), s + 600.0) == 0.5);
    assert!(nightness(e, s + 2400.0) == 1.0);
    let before = schedule(p.clone(), r - 1.0, -14400);
    assert!(!before.next_warms && before.next_at == r);
    assert!(schedule(p.clone(), r, -14400).next_warms);
    let after = schedule(p.clone(), s, -14400);
    assert!(!after.next_warms && after.next_at == events(p, s + DAY, -14400).sunrise);
}

#[test]
fn launch_and_disabled_target() {
    unsafe {
        let mut settings = gn_defaults();
        assert!(settings.auto_update && !settings.install_updates_automatically);
        settings.enabled = false;
        settings.brightness = 0.1;
        let p = place("America/New_York", -14400);
        let times = schedule(p, 1718961453.3523, -14400);
        let engine = gn_launch(settings, times.nightness);
        assert!(close(engine.level, 0.34, 0.00001));
        assert!(engine.settings.brightness == 0.3);
        let state = gn_state(engine, times.clone());
        assert!(state.target_level == 0.0 && state.target_brightness == 1.0);
        assert!(state.sunrise_ms == times.sun.sunrise * 1000.0);
        assert!(state.next_at_ms == state.sunrise_ms);
    }
}

#[test]
fn edits_nudges_and_refresh() {
    unsafe {
        let a = gn_launch(gn_defaults(), 0.0);
        let b = gn_refresh(a, 0.0001);
        assert!(b.level == 0.0);
        let c = gn_set_level(b, 0.2, 0.49);
        assert!(c.settings.day_level == 0.2 && c.settings.night_level == 0.68);
        let d = gn_set_level(c, 1.1, 0.5);
        assert!(d.settings.night_level == 1.0 && d.level == 1.0);
        let e = gn_refresh(d, 0.5);
        assert!(close(e.level, 0.6, 0.00000001));
        let mut f = gn_set_follow_sun(e, false, 0.5);
        assert!(f.level == 0.45);
        f.settings.enabled = false;
        let g = gn_nudge(f, -0.5, -2.0, 1.0);
        assert!(g.settings.enabled && g.settings.manual_level == 0.0 && g.settings.brightness == 0.0);
        let h = gn_refresh(g, 1.0);
        assert!(h.level == 0.0);
        assert!(gn_set_follow_sun(h, true, 1.0).level == 1.0);
    }
}
