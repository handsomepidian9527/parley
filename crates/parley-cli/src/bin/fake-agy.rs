use parley_wire::*;
use std::io;
#[path = "../../fixtures/shared.rs"]
mod fixture;
fn main() {
    assert_eq!(std::env::args().skip(1).collect::<Vec<_>>(), ["acp"]);
    assert!(std::env::var_os("HOME").is_some());
    assert!(std::env::var_os("CLAUDE_CONFIG_DIR").is_none());
    for row in io::stdin().lines() {
        let r = parse(&row.unwrap()).unwrap();
        let result = match s(&r, "method") {
            "initialize" => json!({"protocolVersion":1}),
            "session/new" => {
                assert_eq!(r["params"]["cwd"], json!(std::env::current_dir().unwrap()));
                assert_eq!(r["params"]["mcpServers"], json!([]));
                json!({"sessionId":"mock"})
            }
            "session/prompt" => {
                let text = fixture::review("G", s(&r["params"]["prompt"][0], "text"));
                println!(
                    "{}",
                    json!({"jsonrpc":"2.0","method":"session/update","params":{"sessionId":"mock","update":{"sessionUpdate":"agent_message_chunk","content":{"type":"text","text":text}}}})
                );
                json!({"stopReason":"end_turn"})
            }
            _ => panic!("unexpected ACP request"),
        };
        println!("{}", json!({"jsonrpc":"2.0","id":r["id"],"result":result}));
    }
}
