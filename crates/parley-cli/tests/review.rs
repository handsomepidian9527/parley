use parley_wire::*;
use std::process::{Command, Stdio};
use std::{fs, io::Write};
#[cfg(unix)]
#[test]
fn review() {
    use std::os::unix::fs::symlink;
    let nonce = std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).unwrap().as_nanos();
    let root = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join(format!("../../.build/review-{nonce}"));
    let [ws, store, cfg] = ["repo", "store", "config.json"].map(|name| root.join(name));
    for d in ["repo/build", "store", "A", "B", "G", "other"] {
        fs::create_dir_all(root.join(d)).unwrap();
    }
    let git = |a: &[&str]| {
        let mut cmd = Command::new("/usr/bin/git");
        cmd.env_clear().env("GIT_CONFIG_NOSYSTEM", "1").env("GIT_CONFIG_GLOBAL", "/dev/null").current_dir(&ws);
        cmd.args(["-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid", "-c", "commit.gpgsign=false"]);
        assert!(cmd.args(["-c", "core.hooksPath=/dev/null"]).args(a).output().unwrap().status.success());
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
        let mut cmd = Command::new(env!("CARGO_BIN_EXE_fixture-review"));
        cmd.env_clear().arg(op).arg(&cfg).stdout(Stdio::piped()).stderr(Stdio::piped()).stdin(Stdio::piped());
        let mut child = cmd.env("GEMINI_API_KEY", "DO_NOT_SEND").spawn().unwrap();
        child.stdin.take().unwrap().write_all(input.as_bytes()).unwrap();
        let out = child.wait_with_output().unwrap();
        assert_eq!(out.status.success(), ok, "{}", String::from_utf8_lossy(&out.stderr));
        let text = std::str::from_utf8(&out.stdout).unwrap();
        assert!(!text.contains("DO_NOT_SEND") && (ok || !text.contains("mock-")));
        String::from_utf8(if ok { out.stdout } else { out.stderr }).unwrap()
    };
    assert!(cli("preview", "", true).contains("after"));
    cli("review", "SEND A\ncancel\n", false);
    assert!(!store.join("A").exists());
    let accepted = "SEND A\nSEND B\nSEND G\nKEEP\n";
    assert!(cli("review", accepted, true).contains("3 reviews saved"));
    assert_eq!(parse(&cli("resume", "", true)).unwrap()["draft"], "still here");
    let state = || fs::read_to_string(store.join("parley-review-v1.json")).unwrap();
    let saved = state();
    let db = parse(&saved).unwrap();
    let reviews = list(&db["vault"]["events"]).unwrap().iter().filter(|e| e["kind"] == "review");
    let answers: Vec<_> = reviews.map(|e| s(e, "body").trim().split_once(':').unwrap()).collect();
    assert_eq!(answers.len(), 3);
    assert!(answers.iter().all(|r| r.1 == answers[0].1));
    let bad = "unsupported_update";
    for (probe, error) in [("ACP_ASK", "unapproved_action"), ("ACP_BAD_IMAGE", bad), ("ACP_BAD_TEXT", bad)] {
        fs::write(ws.join("clean.rs"), format!("{probe}\n")).unwrap();
        assert_eq!(cli("review", accepted, false).trim(), error);
        assert_eq!(state(), saved);
    }
    fs::rename(root.join("A"), root.join("saved")).unwrap();
    cli("resume", "", false);
    assert_eq!(parse(&state()).unwrap()["bindings"]["A"]["identityGeneration"], "changed");
    symlink(root.join("other"), root.join("A")).unwrap();
    cli("review", "", false);
    assert_eq!(parse(&state()).unwrap()["vault"], db["vault"]);
    println!("Three concurrent fake reviews, ACP refusal, resume and profile isolation checked");
}
