mod diff;
use parley_adapter_agy::Agy;
use parley_adapter_claude::Claude;
use parley_adapter_kit::{Adapter, Job};
use parley_core::{accepts, bind, Vault};
use parley_wire::*;
use std::{
    fs,
    io::{self, Write},
    path::{Path, PathBuf},
    sync::atomic::AtomicBool,
    time::{Duration, Instant, SystemTime, UNIX_EPOCH},
};
const ROUTES: [&str; 3] = ["A", "B", "G"];
fn directory(p: &str) -> R<PathBuf> {
    let path = Path::new(p);
    check(path.is_absolute() && path.is_dir(), "missing_directory")?;
    path.canonicalize().map_err(|_| "missing_directory")
}
fn target(c: &V, key: &str) -> V {
    let name = s(c, key);
    let path = directory(name).ok();
    #[cfg(unix)]
    let stamp = path.as_ref().and_then(|p| p.metadata().ok()).map(|m| {
        use std::os::unix::fs::MetadataExt;
        format!("{}:{}", m.dev(), m.ino())
    });
    #[cfg(not(unix))]
    let stamp: Option<String> = None;
    json!({"adapterId":if key=="G"{"agy"}else{"claude"},"profileId":key,"configDir":path,"directoryId":stamp,"identityGeneration":"unverified"})
}
fn save(file: &Path, data: &V) -> R<()> {
    let temp = file.with_extension(format!("{}.tmp", std::process::id()));
    let mut out = fs::File::create_new(&temp).map_err(|_| "state_busy")?;
    out.write_all(data.to_string().as_bytes())
        .and_then(|_| out.sync_all())
        .and_then(|_| fs::rename(temp, file))
        .map_err(|_| "state_io")
}
fn read(file: &Path) -> R<V> {
    parse(&fs::read_to_string(file).map_err(|_| "read")?)
}
fn bind_all(cfg: &V, db: &mut V, file: &Path) -> R<()> {
    let mut seen = std::collections::HashSet::new();
    let mut frozen = false;
    for name in ROUTES {
        let mut next = bind(&db["bindings"][name], &target(cfg, name), false)?;
        if !seen.insert(s(&next, "directoryId").to_owned()) {
            next["identityGeneration"] = json!("changed");
        }
        frozen |= next["identityGeneration"] == "changed";
        db["bindings"][name] = next;
    }
    save(file, db)?;
    check(!frozen, "frozen")
}
fn confirm(text: &str) -> R<()> {
    println!("Type {text} to confirm, or return to cancel.");
    let mut input = String::new();
    io::stdin().read_line(&mut input).map_err(|_| "cancelled")?;
    check(input.trim() == text, "cancelled")
}
fn run() -> R<()> {
    let args: Vec<_> = std::env::args().collect();
    if args.get(1).is_some_and(|x| x == "--version") {
        println!("parley {}", env!("CARGO_PKG_VERSION"));
        return Ok(());
    }
    check(
        args.len() == 3 && matches!(args[1].as_str(), "review" | "resume" | "preview"),
        "usage: parley preview|review|resume config.json",
    )?;
    check(args[1] != "review" || FIXTURE_ONLY, "agy_disabled")?;
    let cfg = read(Path::new(&args[2]))?;
    if args[1] == "review" {
        for (key, tool) in [("claude", "fake-claude"), ("agy", "fake-agy")] {
            check(
                std::env::current_exe().map_err(|_| "fixture")?.with_file_name(tool) == Path::new(s(&cfg, key)),
                "fixture",
            )?;
        }
    }
    if args[1] == "preview" {
        println!("{}", diff::diff(&directory(s(&cfg, "workspace"))?)?);
        return Ok(());
    }
    let store = directory(s(&cfg, "store"))?;
    let file = store.join("parley-review-v1.json");
    check(!file.is_symlink(), "unsafe_store")?;
    let mut db = if file.exists() {
        read(&file)?
    } else {
        json!({"bindings":{},"vault":Vault::default().state(),"draft":cfg["draft"]})
    };
    let mut vault = Vault::load(&db["vault"])?;
    bind_all(&cfg, &mut db, &file)?;
    if args[1] == "resume" {
        println!(
            "{}",
            json!({"bindings":db["bindings"],"draft":db["draft"],"rooms":vault.documents(),"readOnly":true})
        );
        return Ok(());
    }
    let root = directory(s(&cfg, "workspace"))?;
    check(!store.starts_with(&root) && !root.starts_with(&store), "isolation")?;
    let preview = diff::diff(&root)?;
    let content = preview.to_string();
    let started = Instant::now();
    let mut paths = Vec::new();
    for key in ROUTES {
        let binding = &db["bindings"][key];
        let binary = Path::new(s(&cfg, s(binding, "adapterId"))).canonicalize().map_err(|_| "missing_binary")?;
        let home = directory(s(binding, "configDir"))?;
        check(
            binary.is_file() && !binary.starts_with(&root) && !home.starts_with(&root) && !root.starts_with(&home),
            "isolation",
        )?;
        let proof = hash(&(&content, binding, &binary));
        println!(
            "{} {key} / unverified / local CLI account may incur charges / {:?} / {:?}\n{content}",
            s(binding, "adapterId"),
            binary,
            home
        );
        confirm(&format!("SEND {key}"))?;
        paths.push((binary, home, proof));
    }
    let original = db["bindings"].clone();
    bind_all(&cfg, &mut db, &file)?;
    check(diff::diff(&root)? == preview && started.elapsed() < Duration::from_secs(300), "stale")?;
    let run = SystemTime::now().duration_since(UNIX_EPOCH).unwrap().as_millis() as u64;
    let cancel = AtomicBool::new(false);
    let mut jobs = Vec::new();
    for (i, key) in ROUTES.iter().enumerate() {
        let (bin, home, proof) = &paths[i];
        let current = &db["bindings"][key];
        check(accepts(current, &original[key]) && *proof == hash(&(&content, &original[key], bin)), "changed")?;
        let cwd = store.join(format!("isolated-{run}-{key}"));
        fs::create_dir(&cwd).map_err(|_| "isolation")?;
        jobs.push((bin, home, cwd));
    }
    let results = std::thread::scope(|scope| {
        let mut handles = Vec::new();
        for (i, (binary, config, cwd)) in jobs.iter().enumerate() {
            let adapter: &dyn Adapter = if i == 2 { &Agy } else { &Claude };
            let job = Job { binary, config, cwd, input: &content, cancel: &cancel, timeout: Duration::from_secs(90) };
            handles.push(scope.spawn(move || adapter.review(&job)));
        }
        handles.into_iter().map(|h| h.join().unwrap_or(Err("worker"))).collect::<R<Vec<_>>>()
    })?;
    for (key, result) in ROUTES.iter().zip(&results) {
        println!("{}: {:?}", key, result);
    }
    confirm("KEEP")?;
    check(read(&file)? == db, "stale")?;
    bind_all(&cfg, &mut db, &file)?;
    check(diff::diff(&root)? == preview, "stale")?;
    let mut events = Vec::new();
    for (i, body) in std::iter::once(&content).chain(&results).enumerate() {
        let name = ["diff", "A", "B", "G"][i];
        if i > 0 {
            check(accepts(&db["bindings"][name], &original[name]), "changed")?;
        }
        events.push(seal(json!({"id":format!("{name}-{run}"),"device":"mac","project":"review","room":"desk","topic":"main",
            "author":name,"kind":if i==0{"work"}else{"review"},"source":"tool","body":body,"visibility":"local","at":run,"parent":"",
            "supersedes":[],"refs":if i==0{json!([])}else{json!([format!("diff-{run}")])}})));
    }
    vault.apply(&events, false)?;
    db["vault"] = vault.state();
    save(&file, &db)?;
    println!("3 reviews saved against {}", preview["baseline"]);
    Ok(())
}
fn main() {
    if let Err(e) = run() {
        eprintln!("{e}");
        std::process::exit(1)
    }
}
