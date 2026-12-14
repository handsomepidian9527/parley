use parley_adapter_kit::{Adapter, Job, Session};
use parley_wire::{check, list, parse, s, R, V};
pub struct Claude;
fn open<'a>(job: &Job<'a>, format: &[&str]) -> R<Session<'a>> {
    let mut args = vec!["-p", "--tools", "", "--no-session-persistence", "--output-format"];
    args.extend_from_slice(format);
    let mut child = job.start(&args, true)?;
    child.write(job.input, true)?;
    Ok(child)
}
impl Adapter for Claude {
    fn review(&self, job: &Job<'_>) -> R<String> {
        let mut child = open(job, &["text"])?;
        let mut out = String::new();
        while let Some(row) = child.read()? {
            out.push_str(&row);
            out.push('\n');
        }
        check(!out.trim().is_empty(), "empty")?;
        Ok(out)
    }
}

impl Claude {
    pub fn stream(&self, job: &Job<'_>, mut emit: impl FnMut(&str) -> R<()>) -> R<String> {
        let mut child = open(job, &["stream-json", "--verbose", "--include-partial-messages"])?;
        let (mut answer, mut result, mut at) = (String::new(), false, None);
        let bad = "unsupported_stream";
        while let Some(row) = child.read()? {
            let v = parse(&row)?;
            check(!result && v["parent_tool_use_id"].is_null(), bad)?;
            match s(&v, "type") {
                "system" | "rate_limit_event" => (),
                "assistant" => check(
                    list(&v["message"]["content"])?
                        .iter()
                        .all(|b| matches!(s(b, "type"), "text" | "thinking" | "redacted_thinking")),
                    bad,
                )?,
                "stream_event" => {
                    check(v.get("parent_tool_use_id").is_some_and(V::is_null), bad)?;
                    let event = &v["event"];
                    let index = event["index"].as_u64();
                    let part = &event["delta"];
                    match s(event, "type") {
                        "message_start" if event["message"]["role"] == "assistant" => (),
                        "message_delta" if part["stop_reason"].is_null() || part["stop_reason"] == "end_turn" => (),
                        "message_stop" if at.is_none() => (),
                        "content_block_start" if at.is_none() => {
                            let kind = s(&event["content_block"], "type");
                            check(matches!(kind, "text" | "thinking" | "redacted_thinking"), bad)?;
                            at = Some((index.ok_or(bad)?, kind == "text"));
                        }
                        "content_block_delta" if at.is_some_and(|(i, _)| Some(i) == index) => {
                            if matches!(at, Some((_, true))) {
                                check(part["type"] == "text_delta", bad)?;
                                let text = part["text"].as_str().ok_or(bad)?;
                                if !text.is_empty() {
                                    emit(text)?;
                                    answer.push_str(text)
                                }
                            } else {
                                check(matches!(s(part, "type"), "thinking_delta" | "signature_delta"), bad)?;
                            }
                        }
                        "content_block_stop" if at.is_some_and(|(i, _)| Some(i) == index) => at = None,
                        _ => return Err(bad),
                    }
                }
                "result" => {
                    check(v["subtype"] == "success" && v["is_error"] == false && at.is_none(), bad)?;
                    check(v["stop_reason"].is_null() || v["stop_reason"] == "end_turn", bad)?;
                    check(v["result"] == answer && !answer.trim().is_empty(), "mismatch")?;
                    result = true;
                }
                _ => return Err(bad),
            }
        }
        check(result, "incomplete")?;
        Ok(answer)
    }
}
