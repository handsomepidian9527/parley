use parley_wire::{check, R};
use std::{
    io::{BufRead, BufReader, Read, Write},
    path::Path,
    process::{Child, Command, Stdio},
    sync::{
        atomic::{AtomicBool, Ordering},
        mpsc::{sync_channel, Receiver, RecvTimeoutError},
    },
    time::{Duration, Instant},
};
pub const CODEX_ENABLED: bool = false;
pub trait Adapter: Sync {
    fn review(&self, job: &Job<'_>) -> R<String>;
}
pub struct Job<'a> {
    pub binary: &'a Path,
    pub config: &'a Path,
    pub cwd: &'a Path,
    pub input: &'a str,
    pub cancel: &'a AtomicBool,
    pub timeout: Duration,
}
pub struct Session<'a> {
    child: Child,
    lines: Receiver<R<String>>,
    deadline: Instant,
    cancel: &'a AtomicBool,
}
impl<'a> Job<'a> {
    pub fn start(&self, args: &[&str], claude: bool) -> R<Session<'a>> {
        check(self.input.len() <= 4096 && !self.cancel.load(Ordering::Relaxed), "blocked")?;
        let mut c = Command::new(self.binary);
        c.env_clear()
            .env("PATH", "/usr/bin:/bin:/usr/local/bin:/opt/homebrew/bin")
            .env("HOME", self.config)
            .args(args)
            .current_dir(self.cwd)
            .stdin(Stdio::piped())
            .stdout(Stdio::piped())
            .stderr(Stdio::null());
        if claude {
            c.env("CLAUDE_CONFIG_DIR", self.config);
        }
        let mut child = c.spawn().map_err(|_| "launch")?;
        let out = child.stdout.take().unwrap();
        let (tx, lines) = sync_channel(16);
        std::thread::spawn(move || {
            let mut remain = 65536;
            for line in BufReader::new(out.take(65537)).lines() {
                let Ok(text) = line else {
                    let _ = tx.send(Err("bad_output"));
                    return;
                };
                if text.len() + 1 > remain {
                    let _ = tx.send(Err("too_large"));
                    return;
                }
                remain -= text.len() + 1;
                if tx.send(Ok(text)).is_err() {
                    return;
                }
            }
        });
        Ok(Session { child, lines, deadline: Instant::now() + self.timeout, cancel: self.cancel })
    }
}
impl Session<'_> {
    pub fn write(&mut self, text: &str, last: bool) -> R<()> {
        check(text.len() <= 8192, "too_large")?;
        writeln!(self.child.stdin.as_mut().ok_or("closed")?, "{text}").map_err(|_| "broken_pipe")?;
        if last {
            self.child.stdin.take();
        }
        Ok(())
    }
    pub fn read(&mut self) -> R<Option<String>> {
        loop {
            check(Instant::now() < self.deadline && !self.cancel.load(Ordering::Relaxed), "cancel_or_timeout")?;
            match self.lines.recv_timeout(Duration::from_millis(20)) {
                Ok(line) => return line.map(Some),
                Err(RecvTimeoutError::Disconnected) => {
                    if let Some(code) = self.child.try_wait().map_err(|_| "child_error")? {
                        check(code.success(), "child_error")?;
                        return Ok(None);
                    }
                    std::thread::sleep(Duration::from_millis(10));
                }
                _ => (),
            }
        }
    }
}
impl Drop for Session<'_> {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}
