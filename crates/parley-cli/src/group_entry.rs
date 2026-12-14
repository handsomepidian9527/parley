// Separate local preview mode never starts an adapter. Dispatch accepts only one approved lane.
#[path = "diff.rs"]
mod diff;
use parley_adapter_agy::Agy;
use parley_adapter_claude::Claude;
use parley_adapter_kit::{Adapter, Job};
use parley_wire::*;
use std::{
    io::{self, Read},
    os::unix::fs::MetadataExt,
    path::{Path, PathBuf},
    sync::atomic::AtomicBool,
    time::Duration,
};
fn checked(v: &V, key: &str, folder: bool) -> R<PathBuf> {
    let p = Path::new(s(v, key));
    check(p.is_absolute() && p.canonicalize().ok().as_deref() == Some(p), "binding")?;
    let m = p.metadata().map_err(|_| "binding")?;
    let stamp = format!("{}:{}", m.dev(), m.ino());
    check((if folder { m.is_dir() } else { m.is_file() }) && v[format!("{key}Id")] == stamp, "changed")?;
    Ok(p.into())
}
fn main() -> R<()> {
    let mut buf = String::new();
    io::stdin().take(32769).read_to_string(&mut buf).map_err(|_| "input")?;
    check(buf.len() <= 32768, "input")?;
    let v = parse(&buf)?;
    if std::env::args().nth(1).as_deref() == Some("--preview-local") {
        exact(&v, "root rootId")?;
        let root = checked(&v, "root", true)?;
        let package = diff::diff(&root)?;
        checked(&v, "root", true)?;
        print!("{package}");
        return Ok(());
    }
    check(std::env::args_os().len() == 1, "arguments")?;
    check(s(&v, "profile") != "agy" || FIXTURE_ONLY, "agy_disabled")?;
    let binary = checked(&v, "binary", false)?;
    if FIXTURE_ONLY {
        let name = if s(&v, "profile") == "agy" { "fake-agy" } else { "fake-claude" };
        check(binary == std::env::current_exe().map_err(|_| "fixture")?.with_file_name(name), "fixture")?;
    }
    let config = checked(&v, "home", true)?;
    let cwd = std::env::current_dir().map_err(|_| "cwd")?;
    check(!cwd.starts_with(&config) && !config.starts_with(&cwd) && !binary.starts_with(&config), "isolation")?;
    let proof = &v["proof"];
    let now = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map_err(|_| "time")?.as_secs();
    verify(proof, "local", now)?;
    let binding = &v["binding"];
    let target = json!({
        "profile":v["profile"], "binary":v["binary"], "binaryId":v["binaryId"],
        "home":v["home"], "homeId":v["homeId"]
    });
    check(
        binding["target"] == target.to_string()
            && binding["engine"] == v["profile"]
            && binding["key"].as_str() == cwd.file_name().and_then(|x| x.to_str())
            && proof["payload"]["endpoint"] == hash(&hash(binding)),
        "binding",
    )?;
    let input = proof["payload"].to_string();
    check(fits(&proof["payload"]) && proof["payload"]["missing"] == json!([]) && input.len() <= 4096, "input")?;
    let adapter: &dyn Adapter = match s(&v, "profile") {
        "claudeA" | "claudeB" => &Claude,
        "agy" => &Agy,
        _ => return Err("disabled"),
    };
    let answer = adapter.review(&Job {
        binary: &binary,
        config: &config,
        cwd: &cwd,
        input: &input,
        cancel: &AtomicBool::new(false),
        timeout: Duration::from_secs(75),
    })?;
    checked(&v, "home", true)?;
    checked(&v, "binary", false)?;
    print!("{answer}");
    Ok(())
}
