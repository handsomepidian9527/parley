use parley_adapter_kit::{Adapter, Job};
use parley_wire::*;
pub struct Agy;
impl Adapter for Agy {
    fn review(&self, job: &Job<'_>) -> R<String> {
        Ok(self.quarantine(job)?.concat())
    }
}
impl Agy {
    // A late refusal must not expose even a prefix to the caller.
    pub fn quarantine(&self, job: &Job<'_>) -> R<Vec<String>> {
        let mut child = job.start(&["acp"], false)?;
        let mut session = String::new();
        let mut answer = Vec::new();
        for (index, method) in ["initialize", "session/new", "session/prompt"].iter().enumerate() {
            let id = index + 1;
            let params = match id {
                1 => json!({"protocolVersion":1,"clientCapabilities":{}}),
                2 => json!({"cwd":job.cwd,"mcpServers":[]}),
                _ => json!({"sessionId":session,"prompt":[{"type":"text","text":job.input}]}),
            };
            child.write(&json!({"jsonrpc":"2.0","id":id,"method":method,"params":params}).to_string(), false)?;
            loop {
                let r = parse(&child.read()?.ok_or("missing_response")?)?;
                check(r["jsonrpc"] == "2.0" && r.get("error").is_none(), "acp_error")?;
                if r["method"] == "session/update" && r.get("id").is_none() {
                    let update = &r["params"]["update"];
                    let content = &update["content"];
                    let bad = "unsupported_update";
                    check(id == 3 && r["params"]["sessionId"] == session, bad)?;
                    check(update["sessionUpdate"] == "agent_message_chunk" && content["type"] == "text", bad)?;
                    answer.push(content["text"].as_str().ok_or(bad)?.to_owned());
                    continue;
                }
                check(r.get("method").is_none() && r["id"] == id && r["result"].is_object(), "unapproved_action")?;
                match id {
                    1 => check(r["result"]["protocolVersion"] == 1, "protocol")?,
                    2 => {
                        session = s(&r["result"], "sessionId").to_owned();
                        check(!session.is_empty(), "session")?;
                    }
                    _ => check(
                        r["result"]["stopReason"] == "end_turn" && answer.iter().any(|x| !x.trim().is_empty()),
                        "incomplete",
                    )?,
                }
                break;
            }
        }
        Ok(answer)
    }
}
