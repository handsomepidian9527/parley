use parley_adapter_kit::{Adapter, Job};
use parley_wire::{check, R};
pub struct Claude;
impl Adapter for Claude {
    fn review(&self, job: &Job<'_>) -> R<String> {
        let mut child =
            job.start(&["-p", "--tools", "", "--no-session-persistence", "--output-format", "text"], true)?;
        child.write(job.input, true)?;
        let mut out = String::new();
        while let Some(row) = child.read()? {
            out.push_str(&row);
            out.push('\n');
        }
        check(!out.trim().is_empty(), "empty")?;
        Ok(out)
    }
}
