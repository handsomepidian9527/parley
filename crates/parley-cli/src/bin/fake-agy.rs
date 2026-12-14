use parley_wire::*;
use std::io;
#[path = "../../fixtures/shared.rs"]
mod fixture;
fn main() {
    assert_eq!(std::env::args().skip(1).collect::<Vec<_>>(), ["acp"]);
    assert!(std::env::var_os("HOME").is_some());
    let excluded = ["CLAUDE_CONFIG_DIR", "GEMINI_API_KEY", "GOOGLE_API_KEY", "GOOGLE_APPLICATION_CREDENTIALS"];
    assert!(excluded.iter().all(|key| std::env::var_os(key).is_none()));
    for row in io::stdin().lines() {
        let r = parse(&row.unwrap()).unwrap();
        let params = &r["params"];
        let result = match s(&r, "method") {
            "initialize" => {
                assert_eq!(params, &json!({"protocolVersion":1,"clientCapabilities":{}}));
                json!({"protocolVersion":1})
            }
            "session/new" => {
                assert_eq!(params, &json!({"cwd":std::env::current_dir().unwrap(),"mcpServers":[]}));
                json!({"sessionId":"mock"})
            }
            "session/prompt" => {
                let input = s(&params["prompt"][0], "text");
                assert_eq!(params, &json!({"sessionId":"mock","prompt":[{"type":"text","text":input}]}));
                let text = fixture::review("G", input);
                let chunk = |content: V| {
                    let message = json!({"sessionUpdate":"agent_message_chunk","content":content});
                    let notice = json!({"sessionId":"mock","update":message});
                    println!("{}", json!({"jsonrpc":"2.0","method":"session/update","params":notice}));
                };
                let (a, b) = text.split_at(text.chars().next().unwrap().len_utf8());
                for part in [a, b] {
                    chunk(json!({"type":"text","text":part}));
                }
                if input.contains("ACP_BAD_") {
                    let image = json!({"type":"image","text":"mock-trick"});
                    chunk(if input.contains("ACP_BAD_IMAGE") { image } else { json!({"type":"text","text":1}) });
                }
                if input.contains("ACP_ASK") {
                    let options = json!([{"optionId":"yes","name":"Allow","kind":"allow_once"},
                                       {"optionId":"no","name":"Reject","kind":"reject_once"}]);
                    let req = json!({"sessionId":"mock","toolCall":{"toolCallId":"t"},"options":options});
                    println!("{}", json!({"jsonrpc":"2.0","id":20,"method":"session/request_permission","params":req}));
                    return;
                }
                json!({"stopReason":"end_turn"})
            }
            _ => panic!("unexpected ACP request"),
        };
        println!("{}", json!({"jsonrpc":"2.0","id":r["id"],"result":result}));
    }
}
