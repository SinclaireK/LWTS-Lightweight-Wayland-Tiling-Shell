// lwts-autosort: files that land in the ROOT of a watched folder (Downloads, Pictures, Documents) go to the right
// subfolder by rules. Event driven (inotify, no polling), no crates (libc symbols are declared by hand, std already links libc).
//   stdout: one JSON object per line (events). stdin: one command per line. stdin closing = quit (parent died).
//   config: ~/.config/lwts/autosort.toml (a small TOML subset: [[root]] and [[rule]] tables, see DEFAULT_CONFIG).
//   safety: never deletes, never overwrites (name clash -> "name (2).ext"), identical copy in the target folder ->
//   moved to ~/.Backups/duplicates/<date>/, never touches directories, dotfiles and unfinished downloads.
// Written by Claude, 2026-12-09.
use std::collections::HashMap;
use std::ffi::CString;
use std::fs;
use std::io::{self, Read, Write};
use std::os::raw::{c_char, c_void};
use std::os::unix::ffi::OsStrExt;
use std::path::{Path, PathBuf};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

extern "C" {
    fn inotify_init1(flags: i32) -> i32;
    fn inotify_add_watch(fd: i32, path: *const c_char, mask: u32) -> i32;
    fn poll(fds: *mut PollFd, n: u64, timeout: i32) -> i32;
    fn read(fd: i32, buf: *mut c_void, n: usize) -> isize;
    fn renameat2(od: i32, old: *const c_char, nd: i32, new: *const c_char, flags: u32) -> i32;
}
#[repr(C)]
struct PollFd {
    fd: i32,
    events: i16,
    revents: i16,
}
const AT_FDCWD: i32 = -100;
const RENAME_NOREPLACE: u32 = 1;
const IN_CLOSE_WRITE: u32 = 0x8;
const IN_MOVED_TO: u32 = 0x80;
const IN_ONLYDIR: u32 = 0x0100_0000;
const IN_NONBLOCK: i32 = 0o4000;
const IN_CLOEXEC: i32 = 0o2000000;
const POLLIN: i16 = 1;
const EEXIST: i32 = 17;

const DEFAULT_CONFIG: &str = r#"# LWTS auto-sort. Files in the ROOT of a watched folder go to a subfolder by the first matching rule.
# No match = the file stays. Edit here or in Settings > Auto-sort.
# Rule fields (all that are given must match): name = globs (* ?), ext = extensions, min_mb / max_mb, nexus = true (Nexus Mods archive names).
enabled = true
settle_ms = 3000

[[root]]
path = "~/Downloads"
on = true

[[root]]
path = "~/Pictures"
on = true

[[root]]
path = "~/Documents"
on = true

[[rule]]
root = "Downloads"
to = "3D Print"
ext = ["gcode"]

[[rule]]
root = "Downloads"
to = "FO4"
ext = ["zip", "7z", "rar"]
nexus = true

[[rule]]
root = "Downloads"
to = "Software"
ext = ["exe", "msi", "deb", "appimage", "apk", "rpm", "flatpakref"]

[[rule]]
root = "Downloads"
to = "Study"
name = ["лб*", "пз*", "лр*", "мк*", "кр*"]
ext = ["pdf", "docx", "doc"]

[[rule]]
root = "Downloads"
to = "Videos"
ext = ["mp4", "mov", "mkv", "webm", "avi"]

[[rule]]
root = "Downloads"
to = "Images"
ext = ["png", "jpg", "jpeg", "gif", "webp", "bmp"]

[[rule]]
root = "Pictures"
to = "Photos"
name = ["photo_*"]
ext = ["jpg", "jpeg"]
"#;

// ---------- config ----------
#[derive(Clone, Debug, PartialEq)]
enum Val {
    Str(String),
    Num(i64),
    Bool(bool),
    List(Vec<String>),
}
#[derive(Clone, Debug, Default, PartialEq)]
struct Rule {
    root: String,
    to: String,
    name: Vec<String>,
    ext: Vec<String>,
    min_mb: u64,
    max_mb: u64,
    nexus: bool,
}
#[derive(Clone, Debug, PartialEq)]
struct Root {
    path: String, // as written, "~/Downloads"
    on: bool,
}
#[derive(Clone, Debug, PartialEq)]
struct Config {
    enabled: bool,
    settle_ms: u64,
    roots: Vec<Root>,
    rules: Vec<Rule>,
}

fn home() -> PathBuf {
    PathBuf::from(std::env::var_os("HOME").unwrap_or_else(|| "/".into()))
}
fn expand(p: &str) -> PathBuf {
    if p == "~" {
        home()
    } else if let Some(r) = p.strip_prefix("~/") {
        home().join(r)
    } else {
        PathBuf::from(p)
    }
}
fn base_of(p: &str) -> String {
    expand(p).file_name().map(|s| s.to_string_lossy().into_owned()).unwrap_or_default()
}
fn cfg_path() -> PathBuf {
    home().join(".config/lwts/autosort.toml")
}

fn parse_str(s: &str) -> Option<(String, &str)> {
    let mut chars = s.char_indices();
    if chars.next()?.1 != '"' {
        return None;
    }
    let mut out = String::new();
    let mut esc = false;
    for (i, c) in chars {
        if esc {
            out.push(match c { 'n' => '\n', 't' => '\t', o => o });
            esc = false;
        } else if c == '\\' {
            esc = true;
        } else if c == '"' {
            return Some((out, &s[i + 1..]));
        } else {
            out.push(c);
        }
    }
    None
}
fn parse_val(s: &str) -> Option<Val> {
    let s = s.trim();
    if s.starts_with('"') {
        let (v, rest) = parse_str(s)?;
        let rest = rest.trim();
        if !rest.is_empty() && !rest.starts_with('#') {
            return None;
        }
        Some(Val::Str(v))
    } else if let Some(mut rest) = s.strip_prefix('[') {
        let mut items = Vec::new();
        loop {
            rest = rest.trim_start();
            if rest.starts_with(']') {
                return Some(Val::List(items));
            }
            let (v, r) = parse_str(rest)?;
            items.push(v);
            rest = r.trim_start();
            if let Some(r) = rest.strip_prefix(',') {
                rest = r;
            } else if !rest.starts_with(']') {
                return None;
            }
        }
    } else {
        let tok = s.split('#').next()?.trim();
        match tok {
            "true" => Some(Val::Bool(true)),
            "false" => Some(Val::Bool(false)),
            _ => tok.parse::<i64>().ok().map(Val::Num),
        }
    }
}
type Table = (String, Vec<(String, Val)>);
fn parse_tables(text: &str) -> Result<Vec<Table>, String> {
    let mut out: Vec<Table> = vec![(String::new(), Vec::new())];
    for (n, line) in text.lines().enumerate() {
        let l = line.trim();
        if l.is_empty() || l.starts_with('#') {
            continue;
        }
        if let Some(h) = l.strip_prefix("[[").and_then(|x| x.strip_suffix("]]")) {
            out.push((h.trim().to_string(), Vec::new()));
        } else if let Some((k, v)) = l.split_once('=') {
            let val = parse_val(v).ok_or_else(|| format!("line {}: bad value", n + 1))?;
            out.last_mut().unwrap().1.push((k.trim().to_string(), val));
        } else {
            return Err(format!("line {}: not key = value", n + 1));
        }
    }
    Ok(out)
}
fn parse_config(text: &str) -> Result<Config, String> {
    let mut c = Config { enabled: true, settle_ms: 3000, roots: vec![], rules: vec![] };
    for (name, kv) in parse_tables(text)? {
        match name.as_str() {
            "" => {
                for (k, v) in kv {
                    match (k.as_str(), v) {
                        ("enabled", Val::Bool(b)) => c.enabled = b,
                        ("settle_ms", Val::Num(n)) => c.settle_ms = n.clamp(500, 60000) as u64,
                        _ => {}
                    }
                }
            }
            "root" => {
                let mut r = Root { path: String::new(), on: true };
                for (k, v) in kv {
                    match (k.as_str(), v) {
                        ("path", Val::Str(s)) => r.path = s,
                        ("on", Val::Bool(b)) => r.on = b,
                        _ => {}
                    }
                }
                if !r.path.is_empty() {
                    c.roots.push(r);
                }
            }
            "rule" => {
                let mut r = Rule::default();
                for (k, v) in kv {
                    match (k.as_str(), v) {
                        ("root", Val::Str(s)) => r.root = s,
                        ("to", Val::Str(s)) => r.to = s,
                        ("name", Val::Str(s)) => r.name = vec![s],
                        ("name", Val::List(l)) => r.name = l,
                        ("ext", Val::Str(s)) => r.ext = vec![s],
                        ("ext", Val::List(l)) => r.ext = l,
                        ("min_mb", Val::Num(n)) => r.min_mb = n.max(0) as u64,
                        ("max_mb", Val::Num(n)) => r.max_mb = n.max(0) as u64,
                        ("nexus", Val::Bool(b)) => r.nexus = b,
                        _ => {}
                    }
                }
                if !r.root.is_empty() && safe_sub(&r.to) {
                    c.rules.push(r);
                }
            }
            _ => {}
        }
    }
    Ok(c)
}
fn q(s: &str) -> String {
    format!("\"{}\"", s.replace('\\', "\\\\").replace('"', "\\\""))
}
fn ql(l: &[String]) -> String {
    format!("[{}]", l.iter().map(|s| q(s)).collect::<Vec<_>>().join(", "))
}
fn serialize(c: &Config) -> String {
    let mut s = String::from("# LWTS auto-sort (written by lwts-autosort / Settings). First matching rule wins; no match = file stays.\n");
    s += &format!("enabled = {}\nsettle_ms = {}\n", c.enabled, c.settle_ms);
    for r in &c.roots {
        s += &format!("\n[[root]]\npath = {}\non = {}\n", q(&r.path), r.on);
    }
    for r in &c.rules {
        s += &format!("\n[[rule]]\nroot = {}\nto = {}\n", q(&r.root), q(&r.to));
        if !r.name.is_empty() { s += &format!("name = {}\n", ql(&r.name)); }
        if !r.ext.is_empty() { s += &format!("ext = {}\n", ql(&r.ext)); }
        if r.min_mb > 0 { s += &format!("min_mb = {}\n", r.min_mb); }
        if r.max_mb > 0 { s += &format!("max_mb = {}\n", r.max_mb); }
        if r.nexus { s += "nexus = true\n"; }
    }
    s
}
/// target subfolder must stay inside the root: relative, no "..", not empty
fn safe_sub(to: &str) -> bool {
    !to.is_empty() && !to.starts_with('/') && !to.split('/').any(|p| p == ".." || p.is_empty() || p == ".")
}

// ---------- matching ----------
fn glob(pat: &[char], s: &[char]) -> bool {
    let (mut p, mut i, mut star, mut mark) = (0, 0, None, 0);
    while i < s.len() {
        if p < pat.len() && (pat[p] == '?' || pat[p] == s[i]) {
            p += 1;
            i += 1;
        } else if p < pat.len() && pat[p] == '*' {
            star = Some(p);
            mark = i;
            p += 1;
        } else if let Some(st) = star {
            p = st + 1;
            mark += 1;
            i = mark;
        } else {
            return false;
        }
    }
    while p < pat.len() && pat[p] == '*' {
        p += 1;
    }
    p == pat.len()
}
fn glob_ci(pat: &str, name: &str) -> bool {
    let p: Vec<char> = pat.to_lowercase().chars().collect();
    let s: Vec<char> = name.to_lowercase().chars().collect();
    glob(&p, &s)
}
/// Nexus Mods archive names: "Name-3281-1-7-1700000000.zip" or "Name 84214 1.8.0 2026-11-02T05-44Z id.zip"
fn is_nexus(name: &str) -> bool {
    let b: Vec<char> = name.chars().collect();
    let digits = |i: usize| -> usize { b[i..].iter().take_while(|c| c.is_ascii_digit()).count() };
    for i in 0..b.len() {
        if b[i] == '-' && i + 1 < b.len() {
            let d = digits(i + 1);
            if d >= 2 && i + 1 + d < b.len() && b[i + 1 + d] == '-' && i + 2 + d < b.len() && b[i + 2 + d].is_ascii_digit() {
                return true;
            }
        }
    }
    let toks: Vec<&str> = name.split(' ').collect();
    for (i, t) in toks.iter().enumerate() {
        if (4..=7).contains(&t.len()) && t.chars().all(|c| c.is_ascii_digit()) {
            let stamp = toks[i + 1..].iter().any(|u| {
                let c: Vec<char> = u.chars().collect();
                c.len() >= 11 && c[4] == '-' && c[7] == '-' && c[10] == 'T' && c[..4].iter().all(|x| x.is_ascii_digit())
            });
            if stamp {
                return true;
            }
        }
    }
    false
}
fn rule_matches(r: &Rule, name: &str, size: u64) -> bool {
    if r.name.is_empty() && r.ext.is_empty() && !r.nexus && r.min_mb == 0 && r.max_mb == 0 {
        return false; // a rule without any condition matches nothing (never guess)
    }
    let low = name.to_lowercase();
    if !r.ext.is_empty() && !r.ext.iter().any(|e| low.ends_with(&format!(".{}", e.trim_start_matches('.').to_lowercase()))) {
        return false;
    }
    if !r.name.is_empty() && !r.name.iter().any(|g| glob_ci(g, name)) {
        return false;
    }
    if r.nexus && !is_nexus(name) {
        return false;
    }
    if r.min_mb > 0 && size < r.min_mb * 1_048_576 {
        return false;
    }
    if r.max_mb > 0 && size > r.max_mb * 1_048_576 {
        return false;
    }
    true
}
fn is_temp(name: &str) -> bool {
    const T: [&str; 9] = [".part", ".crdownload", ".tmp", ".aria2", ".download", ".opdownload", ".partial", ".lock", "~"];
    let l = name.to_lowercase();
    name.starts_with('.') || T.iter().any(|t| l.ends_with(t))
}
/// first matching rule index for a file in root `root_base`
fn pick_rule<'a>(c: &'a Config, root_base: &str, name: &str, size: u64) -> Option<(usize, &'a Rule)> {
    c.rules.iter().enumerate().find(|(_, r)| r.root == root_base && rule_matches(r, name, size))
}

// ---------- file ops ----------
fn cstr(p: &Path) -> CString {
    CString::new(p.as_os_str().as_bytes()).unwrap_or_default()
}
/// rename without overwriting; Err(errno)
fn rename_new(from: &Path, to: &Path) -> Result<(), i32> {
    let (a, b) = (cstr(from), cstr(to));
    let r = unsafe { renameat2(AT_FDCWD, a.as_ptr(), AT_FDCWD, b.as_ptr(), RENAME_NOREPLACE) };
    if r == 0 { Ok(()) } else { Err(io::Error::last_os_error().raw_os_error().unwrap_or(5)) }
}
/// "name (2).ext", ".tar.gz" style double extensions kept together
fn numbered(name: &str, n: u32) -> String {
    let low = name.to_lowercase();
    let cut = ["tar.gz", "tar.xz", "tar.bz2", "tar.zst"].iter().find(|e| low.ends_with(&format!(".{}", e))).map(|e| name.len() - e.len() - 1)
        .or_else(|| name.rfind('.').filter(|&i| i > 0));
    match cut {
        Some(i) => format!("{} ({}){}", &name[..i], n, &name[i..]),
        None => format!("{} ({})", name, n),
    }
}
/// moves src to dir/name, never overwriting; returns the final path
fn move_unique(src: &Path, dir: &Path, name: &str) -> Result<PathBuf, String> {
    fs::create_dir_all(dir).map_err(|e| format!("mkdir {}: {}", dir.display(), e))?;
    for n in 1..100 {
        let cand = dir.join(if n == 1 { name.to_string() } else { numbered(name, n) });
        match rename_new(src, &cand) {
            Ok(()) => return Ok(cand),
            Err(EEXIST) => continue,
            Err(e) => return Err(format!("rename {} -> {}: errno {}", src.display(), cand.display(), e)),
        }
    }
    Err("too many name clashes".into())
}
fn same_content(a: &Path, b: &Path) -> bool {
    let (Ok(mut fa), Ok(mut fb)) = (fs::File::open(a), fs::File::open(b)) else { return false };
    let (mut ba, mut bb) = (vec![0u8; 65536], vec![0u8; 65536]);
    loop {
        let na = read_full(&mut fa, &mut ba);
        let nb = read_full(&mut fb, &mut bb);
        if na != nb || ba[..na] != bb[..nb] {
            return false;
        }
        if na == 0 {
            return true;
        }
    }
}
fn read_full(f: &mut fs::File, buf: &mut [u8]) -> usize {
    let mut n = 0;
    while n < buf.len() {
        match f.read(&mut buf[n..]) {
            Ok(0) | Err(_) => break,
            Ok(k) => n += k,
        }
    }
    n
}
/// an identical file already in `dir` (same size, same bytes)? (looks at <= 400 entries)
fn find_dup(src: &Path, size: u64, dir: &Path) -> Option<PathBuf> {
    for e in fs::read_dir(dir).ok()?.flatten().take(400) {
        let Ok(m) = e.metadata() else { continue };
        if m.is_file() && m.len() == size && same_content(src, &e.path()) {
            return Some(e.path());
        }
    }
    None
}

// ---------- time / json ----------
fn now_s() -> u64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0)
}
fn civil(t: u64) -> (i64, u32, u32, u64) {
    let z = (t / 86400) as i64 + 719468;
    let era = z.div_euclid(146097);
    let doe = z.rem_euclid(146097);
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = (doy - (153 * mp + 2) / 5 + 1) as u32;
    let m = if mp < 10 { mp + 3 } else { mp - 9 } as u32;
    let y = yoe + era * 400 + if m <= 2 { 1 } else { 0 };
    (y, m, d, t % 86400)
}
fn date_str(t: u64) -> String {
    let (y, m, d, _) = civil(t);
    format!("{:04}-{:02}-{:02}", y, m, d)
}
fn iso(t: u64) -> String {
    let (y, m, d, s) = civil(t);
    format!("{:04}-{:02}-{:02}T{:02}:{:02}:{:02}Z", y, m, d, s / 3600, s % 3600 / 60, s % 60)
}
fn js(s: &str) -> String {
    let mut o = String::from("\"");
    for c in s.chars() {
        match c {
            '"' => o += "\\\"",
            '\\' => o += "\\\\",
            '\n' => o += "\\n",
            '\t' => o += "\\t",
            c if (c as u32) < 0x20 => o += &format!("\\u{:04x}", c as u32),
            c => o.push(c),
        }
    }
    o.push('"');
    o
}
fn jl(l: &[String]) -> String {
    format!("[{}]", l.iter().map(|s| js(s)).collect::<Vec<_>>().join(","))
}
fn emit(line: String) {
    let mut o = io::stdout().lock();
    let _ = writeln!(o, "{}", line);
    let _ = o.flush();
}

// ---------- daemon ----------
struct Done {
    id: u64,
    from: PathBuf,
    to: PathBuf,
}
struct Pending {
    size: u64,
    mtime: SystemTime,
    due: Instant,
}
struct Daemon {
    cfg: Config,
    next_id: u64,
    undo: Vec<Done>,
    pending: HashMap<PathBuf, Pending>,
    ino: i32,
    wd: HashMap<i32, usize>, // watch descriptor -> root index (config order)
}

impl Daemon {
    fn log(&self, kind: &str, from: &Path, to: &Path, rule: &str) {
        let dir = home().join(".local/state/lwts");
        let _ = fs::create_dir_all(&dir);
        if let Ok(mut f) = fs::OpenOptions::new().create(true).append(true).open(dir.join("autosort.log")) {
            let _ = writeln!(f, "{}\t{}\t{}\t{}\t{}", iso(now_s()), kind, from.display(), to.display(), rule);
        }
    }
    fn watch_all(&mut self) {
        for (i, r) in self.cfg.roots.iter().enumerate() {
            let p = cstr(&expand(&r.path));
            let w = unsafe { inotify_add_watch(self.ino, p.as_ptr(), IN_CLOSE_WRITE | IN_MOVED_TO | IN_ONLYDIR) };
            if w >= 0 {
                self.wd.insert(w, i);
            } else {
                emit(format!("{{\"ev\":\"error\",\"msg\":{}}}", js(&format!("cannot watch {}", r.path))));
            }
        }
    }
    fn status(&self) {
        emit(format!("{{\"ev\":\"ready\",\"enabled\":{},\"roots\":{},\"rules\":{}}}", self.cfg.enabled, self.cfg.roots.len(), self.cfg.rules.len()));
        self.send_config();
    }
    fn send_config(&self) {
        let roots: Vec<String> = self.cfg.roots.iter().map(|r| format!("{{\"path\":{},\"base\":{},\"on\":{}}}", js(&r.path), js(&base_of(&r.path)), r.on)).collect();
        let rules: Vec<String> = self.cfg.rules.iter().map(|r| format!(
            "{{\"root\":{},\"to\":{},\"name\":{},\"ext\":{},\"min_mb\":{},\"max_mb\":{},\"nexus\":{}}}",
            js(&r.root), js(&r.to), jl(&r.name), jl(&r.ext), r.min_mb, r.max_mb, r.nexus)).collect();
        emit(format!("{{\"ev\":\"config\",\"enabled\":{},\"settle_ms\":{},\"roots\":[{}],\"rules\":[{}]}}", self.cfg.enabled, self.cfg.settle_ms, roots.join(","), rules.join(",")));
    }
    fn save(&self) {
        let p = cfg_path();
        let bak = home().join(".Backups/configs/autosort.toml.before-ui");
        if p.exists() && !bak.exists() {
            let _ = fs::create_dir_all(bak.parent().unwrap());
            let _ = fs::copy(&p, &bak);
        }
        if let Some(d) = p.parent() { let _ = fs::create_dir_all(d); }
        let tmp = p.with_extension("toml.tmp");
        if fs::write(&tmp, serialize(&self.cfg)).is_ok() {
            let _ = fs::rename(&tmp, &p);
        }
    }
    fn reload(&mut self) {
        match fs::read_to_string(cfg_path()).map_err(|e| e.to_string()).and_then(|t| parse_config(&t)) {
            Ok(c) => self.cfg = c,
            Err(e) => emit(format!("{{\"ev\":\"error\",\"msg\":{}}}", js(&format!("config: {}", e)))),
        }
        self.watch_all();
        self.status();
    }
    fn root_index(&self, dir: &Path) -> Option<usize> {
        self.cfg.roots.iter().position(|r| expand(&r.path) == dir)
    }
    /// move one finished file out of the root; emits the event
    fn sort_file(&mut self, ri: usize, path: &Path, name: &str, size: u64) {
        let root = &self.cfg.roots[ri];
        let rbase = base_of(&root.path);
        let Some((idx, rule)) = pick_rule(&self.cfg, &rbase, name, size) else { return };
        let dir = expand(&root.path).join(&rule.to);
        let (label, to_rel) = (format!("{}", idx + 1), rule.to.clone());
        let (kind, res) = match find_dup(path, size, &dir) {
            Some(_) => {
                let qd = home().join(".Backups/duplicates").join(date_str(now_s()));
                ("dup", move_unique(path, &qd, name))
            }
            None => ("moved", move_unique(path, &dir, name)),
        };
        match res {
            Ok(to) => {
                let id = self.next_id;
                self.next_id += 1;
                self.log(kind, path, &to, &label);
                emit(format!("{{\"ev\":\"{}\",\"id\":{},\"t\":{},\"root\":{},\"name\":{},\"to_dir\":{},\"from\":{},\"to\":{},\"rule\":{}}}",
                    kind, id, now_s(), js(&rbase), js(name), js(&to_rel), js(&path.to_string_lossy()), js(&to.to_string_lossy()), label));
                self.undo.push(Done { id, from: path.to_path_buf(), to });
                if self.undo.len() > 20 { self.undo.remove(0); }
            }
            Err(e) => emit(format!("{{\"ev\":\"error\",\"msg\":{}}}", js(&e))),
        }
    }
    fn on_event(&mut self, wd: i32, name: &str) {
        let Some(&ri) = self.wd.get(&wd) else { return };
        if !self.cfg.enabled || ri >= self.cfg.roots.len() || !self.cfg.roots[ri].on || is_temp(name) { return }
        let path = expand(&self.cfg.roots[ri].path).join(name);
        self.touch(path);
    }
    fn touch(&mut self, path: PathBuf) {
        let Ok(m) = fs::symlink_metadata(&path) else { self.pending.remove(&path); return };
        if !m.is_file() { return }
        self.pending.insert(path, Pending { size: m.len(), mtime: m.modified().unwrap_or(UNIX_EPOCH), due: Instant::now() + Duration::from_millis(self.cfg.settle_ms) });
    }
    /// settle check: size and mtime unchanged over the settle time = finished
    fn tick(&mut self) {
        let now = Instant::now();
        let due: Vec<PathBuf> = self.pending.iter().filter(|(_, p)| p.due <= now).map(|(k, _)| k.clone()).collect();
        for path in due {
            let Some(p) = self.pending.remove(&path) else { continue };
            let Ok(m) = fs::symlink_metadata(&path) else { continue };
            if !m.is_file() { continue }
            let mt = m.modified().unwrap_or(UNIX_EPOCH);
            if m.len() != p.size || mt != p.mtime {
                self.pending.insert(path, Pending { size: m.len(), mtime: mt, due: now + Duration::from_millis(self.cfg.settle_ms) });
                continue;
            }
            let (Some(dir), Some(name)) = (path.parent(), path.file_name().map(|s| s.to_string_lossy().into_owned())) else { continue };
            if let Some(ri) = self.root_index(dir) {
                if self.cfg.roots[ri].on && self.cfg.enabled { self.sort_file(ri, &path, &name, m.len()) }
            }
        }
    }
    fn next_due(&self) -> i32 {
        match self.pending.values().map(|p| p.due).min() {
            None => -1,
            Some(d) => d.saturating_duration_since(Instant::now()).as_millis().min(60000) as i32 + 20,
        }
    }
    /// existing files in all enabled roots: preview (apply=false) or move (apply=true); only files older than the settle time
    fn sweep(&mut self, apply: bool) {
        let mut n = 0;
        for ri in 0..self.cfg.roots.len() {
            if !self.cfg.roots[ri].on { continue }
            let dir = expand(&self.cfg.roots[ri].path);
            let rbase = base_of(&self.cfg.roots[ri].path);
            let Ok(rd) = fs::read_dir(&dir) else { continue };
            let mut files: Vec<(String, u64, SystemTime)> = rd.flatten().filter_map(|e| {
                let m = e.metadata().ok()?;
                let name = e.file_name().to_string_lossy().into_owned();
                (m.is_file() && !e.file_type().ok()?.is_symlink() && !is_temp(&name)).then(|| (name, m.len(), m.modified().unwrap_or(UNIX_EPOCH)))
            }).collect();
            files.sort();
            for (name, size, mt) in files {
                if SystemTime::now().duration_since(mt).map(|d| d.as_millis() as u64).unwrap_or(0) < self.cfg.settle_ms { continue }
                let Some((idx, rule)) = pick_rule(&self.cfg, &rbase, &name, size) else { continue };
                n += 1;
                if apply {
                    self.sort_file(ri, &dir.join(&name), &name, size);
                } else {
                    emit(format!("{{\"ev\":\"plan\",\"root\":{},\"name\":{},\"to_dir\":{},\"rule\":{},\"size\":{}}}", js(&rbase), js(&name), js(&rule.to), idx + 1, size));
                }
            }
        }
        emit(format!("{{\"ev\":\"{}\",\"n\":{}}}", if apply { "sort_end" } else { "plan_end" }, n));
    }
    fn undo_one(&mut self, id: u64) {
        let Some(pos) = self.undo.iter().position(|d| d.id == id) else {
            return emit(format!("{{\"ev\":\"error\",\"msg\":\"undo: move {} is not in the last 20\"}}", id));
        };
        let d = self.undo.remove(pos);
        match rename_new(&d.to, &d.from) {
            Ok(()) => { self.log("undo", &d.to, &d.from, ""); emit(format!("{{\"ev\":\"undone\",\"id\":{}}}", id)) }
            Err(e) => {
                emit(format!("{{\"ev\":\"error\",\"msg\":{}}}", js(&format!("undo failed (errno {}): the original name is taken or the file moved", e))));
                self.undo.insert(pos, d);
            }
        }
    }
    fn command(&mut self, line: &str) -> bool {
        let mut it = line.trim_end().splitn(2, ' ');
        let (cmd, arg) = (it.next().unwrap_or(""), it.next().unwrap_or(""));
        let f: Vec<&str> = arg.split('\t').collect();
        match cmd {
            "quit" => return false,
            "status" | "config" => self.status(),
            "reload" => self.reload(),
            "plan" => self.sweep(false),
            "sort" => self.sweep(true),
            "undo" => if let Ok(id) = arg.trim().parse() { self.undo_one(id) },
            "enable" => { self.cfg.enabled = arg.trim() == "1"; self.save(); self.send_config() }
            "root_on" => {
                if let (Ok(i), Some(v)) = (f[0].trim().parse::<usize>(), f.get(1)) {
                    if i < self.cfg.roots.len() { self.cfg.roots[i].on = v.trim() == "1"; self.save(); self.send_config() }
                }
            }
            // rule_set <index or -1 = add> \t root \t to \t names | \t exts | \t min_mb \t max_mb \t nexus
            "rule_set" if f.len() >= 8 => {
                let split = |s: &str| -> Vec<String> { s.split('|').map(|x| x.trim().to_string()).filter(|x| !x.is_empty()).collect() };
                let r = Rule { root: f[1].trim().into(), to: f[2].trim().into(), name: split(f[3]), ext: split(f[4]),
                    min_mb: f[5].trim().parse().unwrap_or(0), max_mb: f[6].trim().parse().unwrap_or(0), nexus: f[7].trim() == "1" };
                if r.root.is_empty() || !safe_sub(&r.to) {
                    emit("{\"ev\":\"error\",\"msg\":\"rule: folder must be a relative name inside the root\"}".into());
                } else {
                    match f[0].trim().parse::<i64>() {
                        Ok(i) if i >= 0 && (i as usize) < self.cfg.rules.len() => self.cfg.rules[i as usize] = r,
                        _ => self.cfg.rules.push(r),
                    }
                    self.save();
                    self.send_config();
                }
            }
            "rule_del" => if let Ok(i) = arg.trim().parse::<usize>() { if i < self.cfg.rules.len() { self.cfg.rules.remove(i); self.save(); self.send_config() } },
            "rule_move" => {
                if let (Ok(i), Some(Ok(d))) = (f[0].trim().parse::<usize>(), f.get(1).map(|x| x.trim().parse::<i64>())) {
                    let j = i as i64 + d;
                    if i < self.cfg.rules.len() && j >= 0 && (j as usize) < self.cfg.rules.len() { self.cfg.rules.swap(i, j as usize); self.save(); self.send_config() }
                }
            }
            _ => {}
        }
        true
    }
}

fn main() {
    let path = cfg_path();
    if !path.exists() {
        let _ = fs::create_dir_all(path.parent().unwrap());
        let _ = fs::write(&path, DEFAULT_CONFIG);
    }
    let cfg = match fs::read_to_string(&path).map_err(|e| e.to_string()).and_then(|t| parse_config(&t)) {
        Ok(c) => c,
        Err(e) => { eprintln!("lwts-autosort: config: {}", e); std::process::exit(2) }
    };
    let ino = unsafe { inotify_init1(IN_NONBLOCK | IN_CLOEXEC) };
    if ino < 0 { eprintln!("lwts-autosort: inotify_init1 failed"); std::process::exit(1) }
    let mut d = Daemon { cfg, next_id: 1, undo: vec![], pending: HashMap::new(), ino, wd: HashMap::new() };
    d.watch_all();
    d.status();
    let (mut ibuf, mut sbuf) = (vec![0u8; 16384], Vec::<u8>::new());
    loop {
        let mut fds = [PollFd { fd: ino, events: POLLIN, revents: 0 }, PollFd { fd: 0, events: POLLIN, revents: 0 }];
        let t = d.next_due();
        let r = unsafe { poll(fds.as_mut_ptr(), 2, t) };
        if r < 0 && io::Error::last_os_error().raw_os_error() != Some(4) { break }
        if fds[0].revents & POLLIN != 0 {
            let n = unsafe { read(ino, ibuf.as_mut_ptr() as *mut c_void, ibuf.len()) };
            let mut off = 0usize;
            while n > 0 && off + 16 <= n as usize {
                let wd = i32::from_ne_bytes(ibuf[off..off + 4].try_into().unwrap());
                let len = u32::from_ne_bytes(ibuf[off + 12..off + 16].try_into().unwrap()) as usize;
                let nb = &ibuf[off + 16..(off + 16 + len).min(n as usize)];
                let nb = &nb[..nb.iter().position(|&c| c == 0).unwrap_or(nb.len())];
                if !nb.is_empty() { d.on_event(wd, &String::from_utf8_lossy(nb)) }
                off += 16 + len;
            }
        }
        if fds[1].revents != 0 {
            let mut tmp = [0u8; 4096];
            let n = unsafe { read(0, tmp.as_mut_ptr() as *mut c_void, tmp.len()) };
            if n == 0 || (fds[1].revents & 0x18 != 0 && n <= 0) { break } // EOF / hangup: parent gone
            if n > 0 { sbuf.extend_from_slice(&tmp[..n as usize]) }
            while let Some(p) = sbuf.iter().position(|&c| c == b'\n') {
                let line = String::from_utf8_lossy(&sbuf[..p]).into_owned();
                sbuf.drain(..=p);
                if !d.command(&line) { return }
            }
        }
        d.tick();
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn rule(root: &str, to: &str) -> Rule { Rule { root: root.into(), to: to.into(), ..Default::default() } }

    #[test]
    fn glob_basic() {
        assert!(glob_ci("photo_*.jpg", "PHOTO_1234.JPG"));
        assert!(glob_ci("лб*", "ЛБ_3_Іванов.pdf"));
        assert!(glob_ci("a?c", "abc"));
        assert!(!glob_ci("a?c", "ac"));
        assert!(glob_ci("*", ""));
        assert!(!glob_ci("x*y", "xz"));
    }
    #[test]
    fn nexus_names() {
        assert!(is_nexus("2K Water-3281-1.7z"));
        assert!(is_nexus("Christmas Workshop 3.0-36553-3-0-1609207260.rar"));
        assert!(is_nexus("Addictol 1.8.0 84214 1.8.0 2026-11-02T05-44Z xiVvchwdB.zip"));
        assert!(!is_nexus("NightCoop-0.2.1-beta-2.5.zip"));
        assert!(!is_nexus("report-1-2.zip"));
        assert!(!is_nexus("FSR4Lite_x64.zip"));
    }
    #[test]
    fn rules_first_match_and_no_guess() {
        let mut c = Config { enabled: true, settle_ms: 3000, roots: vec![], rules: vec![] };
        let mut a = rule("Downloads", "FO4"); a.ext = vec!["zip".into()]; a.nexus = true;
        let mut b = rule("Downloads", "Software"); b.ext = vec!["zip".into(), "exe".into()];
        c.rules = vec![a, b, rule("Downloads", "Nowhere")]; // empty rule must never match
        assert_eq!(pick_rule(&c, "Downloads", "Mod-1234-1.zip", 10).unwrap().1.to, "FO4");
        assert_eq!(pick_rule(&c, "Downloads", "tool.zip", 10).unwrap().1.to, "Software");
        assert!(pick_rule(&c, "Downloads", "notes.txt", 10).is_none());
        assert!(pick_rule(&c, "Pictures", "tool.zip", 10).is_none());
    }
    #[test]
    fn size_limits() {
        let mut r = rule("D", "Big"); r.min_mb = 1;
        assert!(!rule_matches(&r, "a.iso", 1000));
        assert!(rule_matches(&r, "a.iso", 2_000_000));
    }
    #[test]
    fn temp_names() {
        for n in [".hidden", "a.part", "a.crdownload", "A.TMP", "x.aria2", "x~"] { assert!(is_temp(n), "{}", n) }
        assert!(!is_temp("a.zip"));
    }
    #[test]
    fn config_roundtrip_and_default() {
        let c = parse_config(DEFAULT_CONFIG).unwrap();
        assert_eq!(c.roots.len(), 3);
        assert!(c.rules.len() >= 7);
        assert_eq!(parse_config(&serialize(&c)).unwrap(), c);
    }
    #[test]
    fn unsafe_targets_dropped() {
        let c = parse_config("[[rule]]\nroot = \"D\"\nto = \"../x\"\next = [\"a\"]\n[[rule]]\nroot = \"D\"\nto = \"/etc\"\next = [\"a\"]\n[[rule]]\nroot = \"D\"\nto = \"ok/sub\"\next = [\"a\"]\n").unwrap();
        assert_eq!(c.rules.len(), 1);
    }
    #[test]
    fn numbering() {
        assert_eq!(numbered("a.zip", 2), "a (2).zip");
        assert_eq!(numbered("a.tar.gz", 3), "a (3).tar.gz");
        assert_eq!(numbered("noext", 2), "noext (2)");
        assert_eq!(numbered(".bashrc", 2), ".bashrc (2)");
    }
    #[test]
    fn dates() {
        assert_eq!(iso(0), "1970-01-01T00:00:00Z");
        assert_eq!(date_str(1_796_774_400), "2026-12-09");
    }
    #[test]
    fn json_escape() { assert_eq!(js("a\"b\\c\n"), "\"a\\\"b\\\\c\\n\""); }

    /// end to end in a temp HOME: sort, name clash, duplicate, undo, settle check
    #[test]
    fn end_to_end() {
        let tmp = std::env::temp_dir().join(format!("autosort-test-{}", std::process::id()));
        let _ = fs::remove_dir_all(&tmp);
        fs::create_dir_all(tmp.join("Downloads/Software")).unwrap();
        std::env::set_var("HOME", &tmp);
        let cfg = parse_config("settle_ms = 500\n[[root]]\npath = \"~/Downloads\"\n[[rule]]\nroot = \"Downloads\"\nto = \"Software\"\next = [\"exe\"]\n").unwrap();
        let mut d = Daemon { cfg, next_id: 1, undo: vec![], pending: HashMap::new(), ino: -1, wd: HashMap::new() };
        let dl = tmp.join("Downloads");
        fs::write(dl.join("a.exe"), b"one").unwrap();
        d.sort_file(0, &dl.join("a.exe"), "a.exe", 3);
        assert!(dl.join("Software/a.exe").exists() && !dl.join("a.exe").exists());
        // same name, different content: numbered, nothing overwritten
        fs::write(dl.join("a.exe"), b"two!").unwrap();
        d.sort_file(0, &dl.join("a.exe"), "a.exe", 4);
        assert_eq!(fs::read(dl.join("Software/a.exe")).unwrap(), b"one");
        assert_eq!(fs::read(dl.join("Software/a (2).exe")).unwrap(), b"two!");
        // identical content: quarantine
        fs::write(dl.join("b.exe"), b"one").unwrap();
        d.sort_file(0, &dl.join("b.exe"), "b.exe", 3);
        assert!(!dl.join("b.exe").exists() && !dl.join("Software/b.exe").exists());
        assert!(tmp.join(".Backups/duplicates").join(date_str(now_s())).join("b.exe").exists());
        // undo the second move
        let id = d.undo[1].id;
        d.undo_one(id);
        assert_eq!(fs::read(dl.join("a.exe")).unwrap(), b"two!");
        assert!(!dl.join("Software/a (2).exe").exists());
        // no match stays; growing file waits
        fs::write(dl.join("note.txt"), b"x").unwrap();
        d.sort_file(0, &dl.join("note.txt"), "note.txt", 1);
        assert!(dl.join("note.txt").exists());
        d.touch(dl.join("a.exe"));
        assert_eq!(d.pending.len(), 1);
        std::thread::sleep(Duration::from_millis(700));
        fs::write(dl.join("a.exe"), b"growing, size changed").unwrap();
        d.tick();
        assert!(dl.join("a.exe").exists(), "changed during settle: must wait");
        assert_eq!(d.pending.len(), 1);
        let _ = fs::remove_dir_all(&tmp);
    }
}
