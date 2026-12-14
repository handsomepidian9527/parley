use parley_wire::*;
use std::{
    fs,
    io::{BufRead, BufReader, Write},
    os::unix::fs::MetadataExt,
    process::{Command, Stdio},
    time::{Instant, SystemTime, UNIX_EPOCH},
};
#[test]
fn approved_lines_and_stop() {
    let clock = || SystemTime::now().duration_since(UNIX_EPOCH).unwrap();
    let root =
        std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join(format!("../../.build/lanes-{}", clock().as_nanos()));
    let cwd = root.join("test");
    fs::create_dir_all(&cwd).unwrap();
    let cwd = cwd.canonicalize().unwrap();
    for id in ["A", "B", "G"] {
        fs::write(root.join(id), b"ready").unwrap()
    }
    let launch = |fixture: bool, profile: &str, text: &str| {
        let agy = profile == "agy";
        let bin = if agy { env!("CARGO_BIN_EXE_fake-agy") } else { env!("CARGO_BIN_EXE_fake-claude") };
        let home = root.join("profiles").join(if agy { "G" } else { "A" });
        fs::create_dir_all(&home).unwrap();
        let home = home.canonicalize().unwrap();
        let pin = |m: fs::Metadata| format!("{}:{}", m.dev(), m.ino());
        let mut v = json!({"profile":profile,"binary":bin,"binaryId":pin(fs::metadata(bin).unwrap()),"home":home,"homeId":pin(home.metadata().unwrap())});
        let b = json!({"target":v.to_string(),"engine":profile,"key":"test"});
        let p = json!({"destination":"local","endpoint":hash(&hash(&b)),"question":text,"missing":[],"quotes":[]});
        v["binding"] = b;
        v["proof"] = approval(&p, clock().as_secs() + 20);
        let path = if fixture { env!("CARGO_BIN_EXE_fixture-group") } else { env!("CARGO_BIN_EXE_parley-group") };
        let mut proc = Command::new(path)
            .arg("--stream")
            .env_clear()
            .current_dir(&cwd)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null())
            .spawn()
            .unwrap();
        let mut stdin = proc.stdin.take().unwrap();
        writeln!(stdin, "{v}").unwrap();
        let lines = BufReader::new(proc.stdout.take().unwrap()).lines().map(|line| parse(&line.unwrap()).unwrap());
        (proc, stdin, lines)
    };
    for p in ["claudeA", "agy"] {
        let (mut proc, _keep, lines) = launch(true, p, "safe");
        let rows = lines.collect::<Vec<_>>();
        assert!(proc.wait().unwrap().success());
        assert_eq!(rows.len(), 3);
        assert_eq!(s(&rows[0], "delta").to_owned() + s(&rows[1], "delta"), s(&rows[2], "answer"));
    }
    for probe in ["ACP_BAD_TEXT", "ACP_BAD_IMAGE", "ACP_ASK", "live denied", "TEST_WRONG_KIND"] {
        let profile = if probe == "TEST_WRONG_KIND" { "claudeA" } else { "agy" };
        let (mut proc, _keep, lines) = launch(probe != "live denied", profile, probe);
        assert_eq!(lines.count(), 0);
        assert!(!proc.wait().unwrap().success());
    }
    let (mut proc, _keep, lines) = launch(true, "claudeA", "TEST_BAD_STREAM");
    assert!(lines.into_iter().all(|r| r.get("answer").is_none()));
    assert!(!proc.wait().unwrap().success());
    let (mut proc, stdin, mut lines) = launch(true, "claudeA", "TEST_SLOW_STREAM");
    assert!(!s(&lines.next().unwrap(), "delta").is_empty());
    let t = Instant::now();
    drop(stdin);
    assert_eq!(lines.count(), 0);
    assert!(!proc.wait().unwrap().success() && t.elapsed().as_secs() < 2);
}
