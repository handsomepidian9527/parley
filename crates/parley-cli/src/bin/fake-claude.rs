use parley_wire::json;
use std::{env, io};
fn main() {
    let args = env::args().skip(1).collect::<Vec<_>>();
    let stream = args.contains(&"--include-partial-messages".into());
    assert_eq!(args[..5], ["-p", "--tools", "", "--no-session-persistence", "--output-format"]);
    if stream {
        assert_eq!(args[5..], ["stream-json", "--verbose", "--include-partial-messages"])
    } else {
        assert_eq!(args[5..], ["text"])
    };
    let profile = env::var("CLAUDE_CONFIG_DIR").unwrap();
    assert_eq!(env::var("HOME").unwrap(), profile);
    let prompt = io::read_to_string(io::stdin()).unwrap();
    let id = std::path::Path::new(&profile).file_name().unwrap().to_str().unwrap();
    let result = fixture::review(id, prompt.trim());
    if !stream {
        println!("{result}");
        return;
    }
    let event = |v: parley_wire::V| println!("{}", json!({"type":"stream_event","parent_tool_use_id":null,"event":v}));
    event(json!({"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}));
    if prompt.contains("TEST_WRONG_KIND") {
        event(json!({"type":"content_block_delta","index":0,"delta":{"text":"do not show","type":"input_json_delta"}}));
    }
    let (a, b) = result.split_at(result.chars().next().unwrap().len_utf8());
    for s in [a, b] {
        event(json!({"type":"content_block_delta","index":0,"delta":{"text":s,"type":"text_delta"}}));
        if prompt.contains("TEST_SLOW_STREAM") {
            std::thread::sleep(std::time::Duration::from_secs(3))
        }
    }
    event(json!({"type":"content_block_stop","index":0}));
    let full = if prompt.contains("TEST_BAD_STREAM") { "wrong" } else { &result };
    println!("{}", json!({"type":"result","subtype":"success","is_error":false,"result":full}));
}
#[path = "../../fixtures/shared.rs"]
mod fixture;
