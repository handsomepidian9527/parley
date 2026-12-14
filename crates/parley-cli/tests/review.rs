use parley_wire::*;
use std::{
    fs,
    io::Write,
    process::{Command, Stdio},
};
#[cfg(unix)]
#[test]
fn review() {
    use std::os::unix::fs::symlink;
    let nonce = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos();
    let root = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join(format!("../../.build/review-{nonce}"));
    let ws = root.join("repo");
    let store = root.join("store");
    let cfg = root.join("config.json");
    for d in ["repo/build", "store", "A", "B", "G", "other"] {
        fs::create_dir_all(root.join(d)).unwrap();
    }
    let git = |a: &[&str]| {
        assert!(Command::new("/usr/bin/git")
            .env_clear()
            .env("GIT_CONFIG_NOSYSTEM", "1")
            .env("GIT_CONFIG_GLOBAL", "/dev/null")
            .current_dir(&ws)
            .args(["-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid", "-c", "commit.gpgsign=false"])
            .args(a)
            .output()
            .unwrap()
            .status
            .success())
    };
    git(&["init", "-q"]);
    let files = ["clean.rs", ".env", "private.pem", "build/output.rs", "binary.swift", "config.py", "escape.rs"];
    for file in files {
        fs::write(ws.join(file), "before\n").unwrap();
    }
    git(&["add", "-f", "."]);
    git(&["commit", "-qm", "offline fixture"]);
    for file in files {
        fs::write(ws.join(file), "DO_NOT_SEND\n").unwrap();
    }
    fs::write(ws.join("clean.rs"), "after\n").unwrap();
    fs::write(ws.join("binary.swift"), b"\x00DO_NOT_SEND").unwrap();
    fs::write(ws.join("config.py"), "password = DO_NOT_SEND").unwrap();
    fs::rename(ws.join("escape.rs"), root.join("outside.rs")).unwrap();
    symlink(root.join("outside.rs"), ws.join("escape.rs")).unwrap();
    let config = json!({"workspace":ws,"store":store,"A":root.join("A"),"B":root.join("B"),"G":root.join("G"),"draft":"still here",
        "claude":env!("CARGO_BIN_EXE_fake-claude"),"agy":env!("CARGO_BIN_EXE_fake-agy")});
    fs::write(&cfg, config.to_string()).unwrap();
    let denied = Command::new(env!("CARGO_BIN_EXE_parley")).env_clear().arg("review").arg(&cfg).output().unwrap();
    assert!(!denied.status.success() && String::from_utf8_lossy(&denied.stderr).contains("agy_disabled"));
    let cli = |op: &str, input: &str, ok: bool| {
        let mut child = Command::new(env!("CARGO_BIN_EXE_fixture-review"))
            .env_clear()
            .arg(op)
            .arg(&cfg)
            .stdout(Stdio::piped())
            .stderr(Stdio::piped())
            .stdin(Stdio::piped())
            .spawn()
            .unwrap();
        child.stdin.take().unwrap().write_all(input.as_bytes()).unwrap();
        let out = child.wait_with_output().unwrap();
        assert_eq!(out.status.success(), ok, "{}", String::from_utf8_lossy(&out.stderr));
        let text = String::from_utf8(out.stdout).unwrap();
        assert!(!text.contains("DO_NOT_SEND"));
        text
    };
    assert!(cli("preview", "", true).contains("after"));
    cli("review", "SEND A\ncancel\n", false);
    assert!(!store.join("A").exists());
    assert!(cli("review", "SEND A\nSEND B\nSEND G\nKEEP\n", true).contains("3 reviews saved"));
    let report = parse(&cli("resume", "", true)).unwrap();
    assert_eq!(report["draft"], "still here");
    let state = || parse(&fs::read_to_string(store.join("parley-review-v1.json")).unwrap()).unwrap();
    let db = state();
    let answers: Vec<_> = list(&db["vault"]["events"])
        .unwrap()
        .iter()
        .filter(|e| e["kind"] == "review")
        .map(|e| s(e, "body").trim().split_once(':').unwrap())
        .collect();
    assert_eq!(answers.len(), 3);
    assert!(answers.iter().all(|r| r.1 == answers[0].1));
    fs::rename(root.join("A"), root.join("saved")).unwrap();
    cli("resume", "", false);
    assert_eq!(state()["bindings"]["A"]["identityGeneration"], "changed");
    symlink(root.join("other"), root.join("A")).unwrap();
    cli("review", "", false);
    assert_eq!(state()["vault"], db["vault"]);
    println!(
        "Synthetic git → 3 concurrent fake CLIs → 3 matching receipts; resume, missing and redirected profile checked"
    )
}
