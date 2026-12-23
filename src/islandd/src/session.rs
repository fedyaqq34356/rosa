use crate::util::{home, hypr_request, notify, read_str};
use std::fs::{self, OpenOptions};
use std::os::fd::AsRawFd;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::{Duration, Instant};

fn runtime() -> PathBuf {
    PathBuf::from(std::env::var("XDG_RUNTIME_DIR").unwrap_or_else(|_| "/tmp".into()))
}

const TRACE_CAP: u64 = 1 << 20;

fn one_line(s: &str, max: usize) -> String {
    s.chars().take(max).map(|c| if c.is_control() { ' ' } else { c }).collect()
}

fn trace(path: &Path, msg: &dbus::Message) {
    use std::io::Write;
    if std::env::var_os("ISLANDD_NO_TRACE").is_some() {
        return;
    }
    if fs::metadata(path).is_ok_and(|m| m.len() > TRACE_CAP) {
        let _ = fs::rename(path, path.with_extension("log.old"));
    }
    let (app, _, _, summary, body) = msg.get5::<String, u32, String, String, String>();
    let line = format!(
        "{}\t{}\t{}\t{}\n",
        crate::util::local_time("%F %T"),
        one_line(&app.unwrap_or_default(), 60),
        one_line(&summary.unwrap_or_default(), 200),
        one_line(&body.unwrap_or_default(), 400)
    );
    if let Ok(mut f) = OpenOptions::new().create(true).append(true).open(path) {
        let _ = f.write_all(line.as_bytes());
    }
}

pub fn notif_missed() {
    use dbus::blocking::Connection;
    let trace_log = home().join(".cache/notify-trace.log");
    let flag = runtime().join("session-locked");
    let count = runtime().join("missed-notifications");
    if !count.exists() {
        let _ = fs::write(&count, "0\n");
    }
    let Ok(conn) = Connection::new_session() else { std::process::exit(1) };
    let rules = vec!["type='method_call',interface='org.freedesktop.Notifications',member='Notify'"];
    let proxy = conn.with_proxy("org.freedesktop.DBus", "/org/freedesktop/DBus", Duration::from_secs(5));
    let r: Result<(), dbus::Error> = proxy.method_call("org.freedesktop.DBus.Monitoring", "BecomeMonitor", (rules, 0u32));
    if r.is_err() {
        std::process::exit(1);
    }
    loop {
        let msg = match conn.channel().blocking_pop_message(Duration::from_secs(3600)) {
            Ok(Some(m)) => m,
            Ok(None) => continue,
            Err(_) => std::process::exit(1),
        };
        if msg.member().as_deref() != Some("Notify") {
            continue;
        }
        trace(&trace_log, &msg);
        if read_str(&flag).as_deref() != Some("1") {
            continue;
        }
        let n: u64 = read_str(&count).and_then(|s| s.parse().ok()).unwrap_or(0);
        let _ = fs::write(&count, format!("{}\n", n + 1));
    }
}

fn class_is_game(class: &str) -> bool {
    let c = class.to_lowercase();
    if let Some(n) = c.strip_prefix("steam_app_") {
        if !n.is_empty() && n.bytes().all(|b| b.is_ascii_digit()) {
            return true;
        }
    }
    if c.len() > 4 && c.ends_with(".exe") {
        return true;
    }
    matches!(c.as_str(), "arma3" | "arma3_x64" | "gamescope" | "hoi4" | "cities2")
}

pub fn is_gaming() -> bool {
    let Some(text) = hypr_request("j/clients") else { return false };
    let Ok(serde_json::Value::Array(list)) = serde_json::from_str::<serde_json::Value>(&text) else { return false };
    list.iter().any(|c| {
        let full = c.get("fullscreen").and_then(|v| v.as_i64()).unwrap_or(0) != 0;
        let hidden = c.get("hidden").and_then(|v| v.as_bool()).unwrap_or(false);
        let game = c.get("contentType").and_then(|v| v.as_str()) == Some("game");
        let class = c.get("class").and_then(|v| v.as_str()).unwrap_or("");
        full && !hidden && (game || class_is_game(class))
    })
}

fn random_index(n: usize) -> usize {
    let mut b = [0u8; 8];
    if fs::File::open("/dev/urandom").and_then(|mut f| std::io::Read::read_exact(&mut f, &mut b)).is_err() {
        b = (Instant::now().elapsed().as_nanos() as u64 ^ std::process::id() as u64).to_ne_bytes();
    }
    (u64::from_ne_bytes(b) % n as u64) as usize
}

pub fn wallpaper_rotate() {
    let dir = home().join("Pictures/Wallpapers");
    let setter = home().join(".config/hypr/scripts/wallpaper/set-wallpaper.sh");
    let interval: u64 = std::env::var("WALLPAPER_INTERVAL").ok().and_then(|v| v.parse().ok()).unwrap_or(10800);
    loop {
        std::thread::sleep(Duration::from_secs(interval));
        while is_gaming() {
            std::thread::sleep(Duration::from_secs(60));
        }
        let files: Vec<PathBuf> = fs::read_dir(&dir)
            .into_iter()
            .flatten()
            .flatten()
            .filter(|e| e.file_type().is_ok_and(|t| t.is_file()))
            .map(|e| e.path())
            .filter(|p| {
                p.extension()
                    .map(|x| x.to_string_lossy().to_lowercase())
                    .is_some_and(|x| matches!(x.as_str(), "jpg" | "jpeg" | "png" | "webp"))
            })
            .collect();
        if files.is_empty() {
            continue;
        }
        let pick = &files[random_index(files.len())];
        let _ = Command::new(&setter).arg(pick).stdin(Stdio::null()).status();
    }
}

fn shell_pids() -> Vec<i32> {
    let names = std::env::var("ISLANDD_WATCHDOG_COMM").unwrap_or_else(|_| "quickshell qs".into());
    let names: Vec<&str> = names.split_whitespace().collect();
    let mut out = vec![];
    for e in fs::read_dir("/proc").into_iter().flatten().flatten() {
        let name = e.file_name();
        let Some(pid) = name.to_str().and_then(|s| s.parse::<i32>().ok()) else { continue };
        if read_str(&e.path().join("comm")).is_some_and(|c| names.contains(&c.as_str())) {
            out.push(pid);
        }
    }
    out
}

fn wait_pid(pid: i32) -> bool {
    let fd = unsafe { libc::syscall(libc::SYS_pidfd_open, pid, 0) } as i32;
    if fd < 0 {
        return false;
    }
    loop {
        let mut p = libc::pollfd { fd, events: libc::POLLIN, revents: 0 };
        let r = unsafe { libc::poll(&mut p, 1, -1) };
        if r > 0 || (r < 0 && std::io::Error::last_os_error().raw_os_error() != Some(libc::EINTR)) {
            break;
        }
    }
    unsafe { libc::close(fd) };
    true
}

const QS_MALLOC: &str = "narenas:2,background_thread:true,dirty_decay_ms:2000,muzzy_decay_ms:0";

fn start_qs() {
    let _ = Command::new("setsid")
        .args(["-f", "quickshell", "-n", "-c", "f"])
        .env("QS_NO_RELOAD_POPUP", "1")
        .env("MALLOC_CONF", std::env::var("MALLOC_CONF").unwrap_or_else(|_| QS_MALLOC.into()))
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status();
}

fn raise_nofile() {
    let mut r = libc::rlimit { rlim_cur: 0, rlim_max: 0 };
    unsafe {
        if libc::getrlimit(libc::RLIMIT_NOFILE, &mut r) == 0 {
            r.rlim_cur = r.rlim_max;
            libc::setrlimit(libc::RLIMIT_NOFILE, &r);
        }
    }
}

fn take_lock(p: &Path) -> Option<fs::File> {
    let _ = fs::create_dir_all(p.parent()?);
    let f = OpenOptions::new().create(true).truncate(false).write(true).open(p).ok()?;
    (unsafe { libc::flock(f.as_raw_fd(), libc::LOCK_EX | libc::LOCK_NB) } == 0).then_some(f)
}

const STEADY: Duration = Duration::from_secs(60);
const PROVEN: Duration = Duration::from_secs(600);
const FRESH: Duration = Duration::from_secs(48 * 3600);

fn snapshots() -> PathBuf {
    std::env::var_os("XDG_STATE_HOME")
        .map(PathBuf::from)
        .unwrap_or_else(|| home().join(".local/state"))
        .join("rosa/snapshots")
}

fn last_snapshot(dir: &Path) -> Option<(PathBuf, Duration)> {
    let mut all: Vec<PathBuf> = fs::read_dir(dir).ok()?.flatten().map(|e| e.path()).filter(|p| p.is_dir()).collect();
    all.sort();
    let last = all.pop()?;
    let made = fs::metadata(last.join("rev")).ok()?.modified().ok()?;
    Some((last, made.elapsed().unwrap_or_default()))
}

fn suspect_snapshot(dir: &Path) -> Option<PathBuf> {
    last_snapshot(dir).filter(|(p, age)| *age < FRESH && !p.join("proven").exists()).map(|(p, _)| p)
}

fn prove_later(pid: i32) {
    std::thread::spawn(move || {
        std::thread::sleep(PROVEN);
        if !shell_pids().contains(&pid) {
            return;
        }
        if let Some((p, _)) = last_snapshot(&snapshots()).filter(|(_, age)| *age >= PROVEN) {
            let _ = fs::write(p.join("proven"), "");
        }
    });
}

#[derive(PartialEq)]
enum Undo {
    No,
    Busy,
    Done,
}

fn undo_update() -> Undo {
    let quiet = |c: &mut Command| c.stdin(Stdio::null()).stdout(Stdio::null()).stderr(Stdio::null()).status();
    if suspect_snapshot(&snapshots()).is_none() {
        return Undo::No;
    }
    let bin = home().join(".local/bin");
    if quiet(Command::new(bin.join("rosa-shell-doctor")).arg("check")).is_ok_and(|s| !s.success()) {
        return Undo::No;
    }
    match quiet(Command::new(bin.join("rosa-update")).arg("rollback").env("ROSA_AUTO", "1")) {
        Ok(s) if s.success() => Undo::Done,
        Ok(s) if s.code() == Some(3) => Undo::Busy,
        _ => Undo::No,
    }
}

fn say(urgent: bool, ru: &str, en: &str) {
    let text = if std::env::var("LANG").is_ok_and(|l| l.starts_with("ru")) { ru } else { en };
    notify(&["-a", "shell", "-u", if urgent { "critical" } else { "normal" }, "Shell", text]);
}

pub fn watchdog() {
    let Some(_lock) = take_lock(&home().join(".cache/shell-watchdog.lock")) else { return };
    raise_nofile();
    const CHECK: Duration = Duration::from_secs(5);
    const FAIL_LIMIT: u32 = 3;
    const FAIL_WINDOW: Duration = Duration::from_secs(120);
    let (mut fails, mut misses, mut gave_up, mut undone) = (0u32, 0u32, false, false);
    let mut last_fail: Option<Instant> = None;
    let mut seen = 0;
    loop {
        std::thread::sleep(CHECK);
        let pids = shell_pids();
        if !pids.is_empty() {
            misses = 0;
            gave_up = false;
            if !pids.contains(&seen) {
                seen = pids[0];
                prove_later(seen);
            }
            let since = Instant::now();
            for pid in pids {
                if wait_pid(pid) {
                    break;
                }
            }
            if since.elapsed() >= STEADY {
                fails = 0;
            }
            continue;
        }
        if gave_up {
            continue;
        }
        misses += 1;
        if misses < 2 {
            continue;
        }
        misses = 0;
        let now = Instant::now();
        if last_fail.is_none_or(|t| now.duration_since(t) > FAIL_WINDOW) {
            fails = 0;
        }
        last_fail = Some(now);
        fails += 1;
        if fails >= FAIL_LIMIT {
            let undo = if undone { Undo::No } else { undo_update() };
            match undo {
                Undo::Busy => fails = FAIL_LIMIT - 1,
                Undo::Done => {
                    undone = true;
                    fails = 0;
                    say(
                        true,
                        "Обновление не прижилось: оболочка падала. Вернул прошлую версию.",
                        "The update kept crashing the shell. The previous version is back.",
                    );
                }
                Undo::No => {
                    gave_up = true;
                    say(
                        true,
                        &format!("quickshell упал {fails} раза подряд, перезапуск остановлен. Руками: shell-switch qs"),
                        &format!("quickshell crashed {fails} times in a row, restarts are off. By hand: shell-switch qs"),
                    );
                    fails = 0;
                }
            }
            continue;
        }
        say(
            false,
            &format!("quickshell упал, перезапускаю (попытка {fails})"),
            &format!("quickshell crashed, restarting (attempt {fails})"),
        );
        start_qs();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_a_fresh_unproven_snapshot_is_suspect() {
        let d = std::env::temp_dir().join(format!("islandd-snap-{}", std::process::id()));
        let (old, new) = (d.join("20261201-1"), d.join("20261227-2"));
        assert!(suspect_snapshot(&d).is_none());
        fs::create_dir_all(&old).unwrap();
        fs::create_dir_all(&new).unwrap();
        fs::write(old.join("rev"), "a").unwrap();
        assert!(suspect_snapshot(&d).is_none());
        fs::write(new.join("rev"), "b").unwrap();
        assert_eq!(suspect_snapshot(&d), Some(new.clone()));
        let past = std::time::SystemTime::now() - FRESH - Duration::from_secs(5);
        let f = OpenOptions::new().write(true).open(new.join("rev")).unwrap();
        f.set_modified(past).unwrap();
        assert!(suspect_snapshot(&d).is_none());
        f.set_modified(std::time::SystemTime::now()).unwrap();
        fs::write(new.join("proven"), "").unwrap();
        assert!(suspect_snapshot(&d).is_none());
        fs::remove_dir_all(&d).unwrap();
    }
}
