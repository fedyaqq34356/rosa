use crate::util::{emit, monotonic};
use serde_json::json;
use std::collections::HashMap;
use std::ffi::OsString;
use std::fs;
use std::os::unix::ffi::OsStringExt;
use std::os::unix::fs::MetadataExt;
use std::path::{Path, PathBuf};
use std::sync::mpsc::{channel, Receiver};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

const TOOLS: [&str; 3] = ["cp", "mv", "rsync"];
const WORTH: u64 = 48 << 20;
/// Options of rsync and cp that take the next word.
const TAKES: [&str; 32] = [
    "--rsh", "--exclude", "--include", "--filter", "--files-from", "--exclude-from", "--include-from", "--max-size", "--min-size",
    "--bwlimit", "--log-file", "--backup-dir", "--suffix", "--temp-dir", "--partial-dir", "--compare-dest", "--copy-dest", "--link-dest",
    "--port", "--password-file", "--timeout", "--contimeout", "--chmod", "--chown", "--block-size", "--modify-window", "--max-delete",
    "--compress-level", "--out-format", "--log-file-format", "--rsync-path", "--sockopts",
];

/// What a finished copy must have left behind: path and size.
type Load = (u64, Vec<(PathBuf, u64)>);

struct Job {
    key: Vec<u8>,
    pids: Vec<u32>,
    list: Vec<(PathBuf, u64)>,
    since: Option<i64>,
    from: String,
    to: String,
    n: usize,
    total: Receiver<Load>,
    size: u64,
    last: u64,
    at: f64,
    rate: f64,
    seen: u32,
    told: bool,
}

/// False when the tree is too big to be walked in time.
fn weigh(p: &Path, to: &Path, until: Instant, load: &mut Load) -> bool {
    let Ok(m) = fs::symlink_metadata(p) else { return true };
    if m.is_file() {
        load.0 += m.len();
        if load.1.len() < 100_000 {
            load.1.push((to.to_path_buf(), m.len()));
        }
        return true;
    }
    if !m.is_dir() {
        return true;
    }
    if Instant::now() > until {
        return false;
    }
    fs::read_dir(p).map(|rd| rd.flatten().all(|e| weigh(&e.path(), &to.join(e.file_name()), until, load))).unwrap_or(true)
}

/// Everything arrived whole. A file that lay there before the copy does not count.
fn arrived(list: &[(PathBuf, u64)], since: Option<i64>) -> bool {
    !list.is_empty()
        && list.iter().all(|(p, n)| fs::symlink_metadata(p).is_ok_and(|m| m.len() == *n && since.is_none_or(|t| m.ctime() >= t)))
}

fn wrote(pid: u32) -> Option<u64> {
    let io = fs::read_to_string(format!("/proc/{pid}/io")).ok()?;
    io.lines().find_map(|l| l.strip_prefix("wchar: "))?.trim().parse().ok()
}

fn over(pid: u32) -> bool {
    fs::read_to_string(format!("/proc/{pid}/stat"))
        .map(|s| s.rsplit(')').next().is_some_and(|r| r.trim_start().starts_with('Z')))
        .unwrap_or(true)
}

fn name(p: &Path) -> String {
    p.file_name().unwrap_or(p.as_os_str()).to_string_lossy().into_owned()
}

/// Sources and destination out of a copy command line.
fn split(tool: &str, args: Vec<OsString>) -> Option<(Vec<OsString>, OsString)> {
    let (mut plain, mut target, mut raw) = (vec![], None, false);
    let mut it = args.into_iter().skip(1);
    while let Some(a) = it.next() {
        let s = a.to_string_lossy().into_owned();
        if raw || !s.starts_with('-') || s == "-" {
            plain.push(a);
        } else if s == "--" {
            raw = true;
        } else if tool == "rsync" {
            // Short options come in a bunch, the last one may want a word.
            let short = !s.starts_with("--") && s.ends_with(['e', 'f', 'B', 'T', 'M']);
            if short || TAKES.contains(&s.as_str()) {
                it.next();
            }
        } else if s == "-S" || s == "--suffix" {
            it.next();
        } else if s == "-t" || s == "--target-directory" {
            target = it.next();
        } else if let Some(d) = s.strip_prefix("--target-directory=") {
            target = Some(d.into());
        }
    }
    let to = match target {
        Some(t) => t,
        None => plain.pop()?,
    };
    if plain.is_empty() { None } else { Some((plain, to)) }
}

/// host:path or rsync://host/path
fn remote(a: &OsString) -> bool {
    let s = a.to_string_lossy();
    s.find(':').is_some_and(|c| !s[..c].contains('/'))
}

fn open(pid: u32, tool: &str) -> Option<Job> {
    let raw = fs::read(format!("/proc/{pid}/cmdline")).ok()?;
    let args = raw.split(|b| *b == 0).filter(|a| !a.is_empty()).map(|a| OsString::from_vec(a.to_vec())).collect();
    let args: Vec<OsString> = args;
    // Copies that may skip what is already there leave old files behind.
    let skips = tool == "rsync"
        || args.iter().skip(1).any(|a| {
            let s = a.to_string_lossy();
            s.starts_with("--update") || s == "--no-clobber" || (s.starts_with('-') && !s.starts_with("--") && s.contains(['u', 'n']))
        });
    let (src, to) = split(tool, args)?;
    if tool == "rsync" && (remote(&to) || src.iter().any(remote)) {
        return None;
    }
    // "dir/." for cp and "dir/" for rsync mean the contents.
    let bare: Vec<bool> = src
        .iter()
        .map(|s| {
            let s = s.to_string_lossy();
            s == "." || s.ends_with("/.") || (tool == "rsync" && s.ends_with('/'))
        })
        .collect();
    let cwd = fs::read_link(format!("/proc/{pid}/cwd")).unwrap_or_else(|_| PathBuf::from("/"));
    let src: Vec<PathBuf> = src.into_iter().map(|s| cwd.join(s)).collect();
    let (tx, total) = channel();
    let (from, n) = (name(&src[0]), src.len());
    let to = cwd.join(to);
    // The copy may have made the folder itself a moment ago.
    let into = to.is_dir() && (n > 1 || tool == "rsync" || to.join(&from).exists());
    let out: Vec<PathBuf> = src.iter().zip(&bare).map(|(s, b)| if into && !b { to.join(name(s)) } else { to.clone() }).collect();
    let now = SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs() as i64).unwrap_or(0);
    std::thread::spawn(move || {
        let until = Instant::now() + Duration::from_secs(60);
        let mut load: Load = (0, vec![]);
        // Half a sum would be a lie, so then nothing is shown.
        if src.iter().zip(&out).all(|(s, o)| weigh(s, o, until, &mut load)) {
            let _ = tx.send(load);
        }
    });
    Some(Job { key: raw, pids: vec![pid], list: vec![], since: if skips { None } else { Some(now - 6) }, from, to: name(&to), n, total, size: 0, last: 0, at: monotonic(), rate: 0.0, seen: 0, told: false })
}

/// Reports big copies made by cp, mv and rsync. One at a time, the first one wins.
pub fn run() {
    let mut known: HashMap<u32, u8> = HashMap::new();
    let mut jobs: HashMap<u32, Job> = HashMap::new();
    let mut shown: Option<u32> = None;
    loop {
        std::thread::sleep(Duration::from_millis(if jobs.is_empty() { 1000 } else { 400 }));
        let pids: Vec<u32> = fs::read_dir("/proc")
            .map(|rd| rd.flatten().filter_map(|e| e.file_name().to_str()?.parse().ok()).collect())
            .unwrap_or_default();
        known.retain(|p, _| pids.contains(p));
        for &p in &pids {
            // A fresh pid may still be the shell that is about to become cp.
            let looks = known.entry(p).or_insert(0);
            if *looks >= 3 {
                continue;
            }
            *looks += 1;
            let comm = fs::read_to_string(format!("/proc/{p}/comm")).unwrap_or_default();
            if TOOLS.contains(&comm.trim()) {
                *looks = 3;
                let key = fs::read(format!("/proc/{p}/cmdline")).unwrap_or_default();
                // rsync works as three processes, only two of them move the bytes.
                if comm.trim() == "rsync" {
                    if let Some(j) = jobs.values_mut().find(|j| j.key == key) {
                        j.pids.push(p);
                        continue;
                    }
                }
                if let Some(j) = open(p, comm.trim()) {
                    jobs.insert(p, j);
                }
            }
        }
        let mut gone = vec![];
        for (&p, j) in jobs.iter_mut() {
            if let Ok(n) = j.total.try_recv() {
                (j.size, j.list) = n;
            }
            let Some(done) = j.pids.iter().filter(|p| !over(**p)).filter_map(|p| wrote(*p)).max() else {
                gone.push(p);
                continue;
            };
            let done = done.max(j.last);
            let now = monotonic();
            let r = done.saturating_sub(j.last) as f64 / (now - j.at).max(0.05);
            if j.seen > 0 {
                j.rate = if j.rate <= 0.0 { r } else { j.rate * 0.7 + r * 0.3 };
            }
            (j.last, j.at, j.seen) = (done, now, j.seen + 1);
            if j.size < WORTH || j.seen < 3 || shown.is_some_and(|s| s != p) {
                continue;
            }
            // Almost over: nothing worth showing.
            if !j.told && (j.size.saturating_sub(done) as f64) < j.rate * 1.5 {
                continue;
            }
            j.told = true;
            shown = Some(p);
            emit(&json!({"t": "flow", "name": j.from, "to": j.to, "n": j.n, "total": j.size, "done": done.min(j.size), "rate": j.rate as u64}));
        }
        for p in gone {
            if let Some(j) = jobs.remove(&p) {
                if j.told {
                    shown = None;
                    // The last look may be far from the end, so ask the copy itself.
                    let ok = j.last >= j.size || arrived(&j.list, j.since);
                    emit(&json!({"t": "flow", "end": true, "ok": ok}));
                }
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn s(v: &[&str]) -> Option<(Vec<OsString>, OsString)> {
        split(v[0], v.iter().map(OsString::from).collect())
    }
    #[test]
    fn args() {
        assert_eq!(s(&["cp", "-a", "--", "-x", "/d"]), Some((vec!["-x".into()], "/d".into())));
        assert_eq!(s(&["cp", "-t", "/d", "a", "b"]), Some((vec!["a".into(), "b".into()], "/d".into())));
        assert_eq!(s(&["mv", "a"]), None);
        assert_eq!(s(&["rsync", "-rt", "-e", "ssh", "a", "h:"]), Some((vec!["a".into()], "h:".into())));
        assert_eq!(s(&["rsync", "-t", "a", "b"]), Some((vec!["a".into()], "b".into())));
        assert_eq!(s(&["rsync", "-a", "--exclude", "x", "a", "b"]), Some((vec!["a".into()], "b".into())));
        assert!(remote(&"h:".into()) && remote(&"rsync://h/x".into()) && !remote(&"./a:b".into()));
    }
}
