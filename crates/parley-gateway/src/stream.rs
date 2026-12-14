use super::*;
use hyper::body::{Body, Frame};
use std::{
    io::{BufRead, BufReader, Read},
    pin::Pin,
    process::Child,
    task::{Context, Poll},
};
use tokio::sync::mpsc;

type Running = Arc<Mutex<Option<Child>>>;
#[derive(Clone)]
pub(super) struct Feed {
    tx: mpsc::Sender<String>,
    running: Running,
    until: Instant,
}
struct Events {
    rx: mpsc::Receiver<String>,
    running: Running,
}
impl Body for Events {
    type Data = Bytes;
    type Error = std::convert::Infallible;
    fn poll_frame(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<Option<Result<Frame<Bytes>, Self::Error>>> {
        self.rx.poll_recv(cx).map(|frame| frame.map(|data| Ok(Frame::data(Bytes::from(format!("data: {data}\n\n"))))))
    }
}
impl Drop for Events {
    fn drop(&mut self) {
        self.rx.close();
        if let Some(proc) = self.running.lock().unwrap().as_mut() {
            let _ = proc.kill();
        }
    }
}
fn channel() -> (Feed, Events) {
    let (tx, rx) = mpsc::channel(32);
    let running = Running::default();
    (Feed { tx, running: running.clone(), until: Instant::now() + Duration::from_secs(19) }, Events { rx, running })
}
pub(super) fn respond(g: Shared, provider: String, ticket: Ticket, audit: Audit) -> Response {
    let (out, body) = channel();
    tokio::spawn(async move {
        let result = g.run(&provider, ticket, Some(&out)).await;
        record(&g, &provider, audit, &result);
        let final_event = result.unwrap_or_else(|_| json!({"error":"reconcile"}).to_string());
        let _ = out.tx.send(final_event).await;
    });
    (
        [("content-type", "text/event-stream"), ("cache-control", "no-store"), ("x-accel-buffering", "no")],
        axum::body::Body::new(body),
    )
        .into_response()
}
fn piece(text: &str) -> String {
    json!({"delta":text}).to_string()
}
impl Feed {
    pub(super) fn closed(&self) -> bool {
        self.tx.is_closed() || Instant::now() >= self.until
    }
    pub(super) async fn preview(&self, text: &str) -> R<()> {
        let j = text.char_indices().nth(4).map_or(text.len(), |p| p.0);
        for part in [&text[..j], &text[j..]] {
            if !part.is_empty() {
                self.tx.send(piece(part)).await.map_err(|_| "cancelled")?;
                tokio::task::yield_now().await;
            }
        }
        Ok(())
    }
    // Only called on a blocking worker. Bound pending data even when a reader stalls.
    fn emit(&self, text: &str) -> Option<()> {
        let mut msg = piece(text);
        while !self.closed() {
            match self.tx.try_send(msg) {
                Ok(()) => return Some(()),
                Err(mpsc::error::TrySendError::Full(unsent)) => msg = unsent,
                Err(_) => return None,
            }
            std::thread::sleep(Duration::from_millis(5));
        }
        None
    }
    pub(super) fn read(&self, route: &str, mut child: Child) -> Option<V> {
        let stdout = child.stdout.take().expect("piped stdout");
        *self.running.lock().unwrap() = Some(child);
        let result = if self.closed() { None } else { decode(route, stdout, |s| self.emit(s)) };
        let mut child = self.running.lock().unwrap().take()?;
        if result.is_none() || self.closed() {
            let _ = child.kill();
        }
        child.wait().ok()?.success().then_some(())?;
        result
    }
}
fn typed(v: &V) -> Option<&str> {
    (v["type"] == "output_text" && v["refusal"].is_null()).then(|| v["text"].as_str()).flatten()
}
fn exact(v: &V, id: &str, parts: &[String]) -> bool {
    v["id"] == id
        && v["type"] == "message"
        && v["role"] == "assistant"
        && v["error"].is_null()
        && v.get("status").is_none_or(|s| s == "completed")
        && v["content"].as_array().is_some_and(|a| a.iter().map(typed).eq(parts.iter().map(|p| Some(p.as_str()))))
}
// Parse bounded frames, never raw terminal data. Only emit typed text, never reasoning or tool arguments.
fn decode(route: &str, input: impl Read, mut emit: impl FnMut(&str) -> Option<()>) -> Option<V> {
    let mut reader = BufReader::new(input.take(262145));
    let (mut name, mut data, mut answer, mut line) = (String::new(), String::new(), String::new(), String::new());
    let (mut started, mut block, mut ended, mut idx) = (false, false, false, 0u64);
    let (mut rid, mut item, mut parts) = (String::new(), String::new(), Vec::<String>::new());
    let mut terminal = None;
    let mut total = 0;
    loop {
        line.clear();
        let n = reader.read_line(&mut line).ok()?;
        if n == 0 {
            break;
        }
        total += n;
        if total > 262144 || !line.ends_with('\n') {
            return None;
        }
        let raw = line.trim_end_matches(['\r', '\n']);
        if raw.starts_with(':') {
            continue;
        }
        if let Some(x) = raw.strip_prefix("data:") {
            if !data.is_empty() {
                data.push('\n');
            }
            data.push_str(x.trim_start());
            continue;
        }
        if let Some(x) = raw.strip_prefix("event:") {
            if !name.is_empty() {
                return None;
            }
            name.push_str(x.trim());
            continue;
        }
        if !raw.is_empty() {
            return None;
        }
        if name.is_empty() && data.is_empty() {
            continue;
        }
        let msg = parse(&data).ok()?;
        let kind = s(&msg, "type");
        if terminal.is_some() || !msg["error"].is_null() || (!name.is_empty() && name != kind) {
            return None;
        }
        data.clear();
        name.clear();
        let mut push = |text: &str| {
            (answer.len() + text.len() <= 65536).then_some(())?;
            if !text.is_empty() {
                emit(text)?;
                answer.push_str(text)
            }
            Some(())
        };
        let matches_item = block && !ended && msg["output_index"] == idx && msg["item_id"] == item;
        let section = parts.len() as u64;
        let current = matches_item && section > 0 && msg["content_index"] == section - 1;
        match (route, kind) {
            ("openai", "response.created") if !started && !s(&msg["response"], "id").is_empty() => {
                started = true;
                rid = s(&msg["response"], "id").into()
            }
            ("openai", "response.in_progress") if started => (),
            ("openai", "response.output_text.done") if current && msg["text"] == *parts.last()? => (),
            ("openai", "response.content_part.done") if current && typed(&msg["part"])? == parts.last()? => (),
            ("openai", "response.output_item.added" | "response.output_item.done")
                if started && msg["item"]["type"] == "reasoning" =>
            {
                (!block || (msg["output_index"] != idx && msg["item"]["id"] != item)).then_some(())?;
            }
            ("openai", "response.output_item.done") if block && !ended && msg["output_index"] == idx => {
                exact(&msg["item"], &item, &parts).then_some(())?;
                ended = true
            }
            ("openai", "response.output_item.added")
                if started && !block && msg["item"]["type"] == "message" && msg["item"]["role"] == "assistant" =>
            {
                item = msg["item"]["id"].as_str()?.into();
                (!item.is_empty()).then_some(())?;
                idx = msg["output_index"].as_u64()?;
                block = true
            }
            ("openai", "response.content_part.added")
                if matches_item && msg["content_index"] == section && msg["part"]["type"] == "output_text" =>
            {
                parts.push(String::new());
                if section > 0 {
                    push("\n")?;
                }
            }
            ("openai", "response.output_text.delta") if current => {
                let text = msg["delta"].as_str()?;
                push(text)?;
                parts.last_mut()?.push_str(text);
            }
            ("openai", "response.completed") if block => {
                let response = &msg["response"];
                let values = list(&response["output"]).ok()?;
                if response["id"] != rid
                    || !response["error"].is_null()
                    || !response["incomplete_details"].is_null()
                    || !exact(values.get(usize::try_from(idx).ok()?)?, &item, &parts)
                    || !values
                        .iter()
                        .enumerate()
                        .all(|(i, x)| i as u64 == idx || (x["type"] == "reasoning" && x["id"] != item))
                    || extract(route, response)? != answer
                {
                    return None;
                }
                terminal = Some(response.clone())
            }
            ("anthropic", "ping") => (),
            ("anthropic", "message_start")
                if !started && msg["message"]["role"] == "assistant" && msg["message"]["content"] == json!([]) =>
            {
                started = true
            }
            ("anthropic", "content_block_start")
                if started && !ended && !block && msg["index"] == idx && msg["content_block"]["type"] == "text" =>
            {
                if idx > 0 {
                    push("\n")?;
                }
                block = true;
                push(msg["content_block"]["text"].as_str()?)?;
            }
            ("anthropic", "content_block_delta")
                if block && msg["index"] == idx && msg["delta"]["type"] == "text_delta" =>
            {
                push(msg["delta"]["text"].as_str()?)?
            }
            ("anthropic", "content_block_stop") if block && msg["index"] == idx => {
                block = false;
                idx += 1
            }
            ("anthropic", "message_delta")
                if idx > 0 && !block && !ended && msg["delta"]["stop_reason"] == "end_turn" =>
            {
                ended = true
            }
            ("anthropic", "message_stop") if ended && !answer.trim().is_empty() => {
                terminal = Some(
                    json!({"type":"message","role":"assistant","stop_reason":"end_turn","content":[{"type":"text","text":answer}]}),
                )
            }
            _ => return None,
        }
    }
    (data.is_empty() && name.is_empty()).then_some(())?;
    terminal
}

#[cfg(test)]
mod tests {
    use super::*;
    fn frames(events: &[V]) -> String {
        events.iter().map(|v| format!("event: {}\r\ndata: {v}\r\n\r\n", s(v, "type"))).collect()
    }
    #[test]
    fn typed_sse_only() {
        let o = [
            json!({"type":"response.created","response":{"id":"r"}}),
            json!({"type":"response.output_item.added","output_index":0,"item":{"role":"assistant","type":"message","id":"m"}}),
            json!({"type":"response.content_part.added","output_index":0,"item_id":"m","content_index":0,"part":{"type":"output_text"}}),
            json!({"type":"response.output_text.delta","output_index":0,"item_id":"m","content_index":0,"delta":"問"}),
            json!({"type":"response.output_text.delta","output_index":0,"item_id":"m","content_index":0,"delta":"🪴"}),
            json!({"type":"response.completed","response":{"id":"r","status":"completed","output":[{"id":"m","role":"assistant","type":"message","content":[{"type":"output_text","text":"問🪴"}]}]}}),
        ];
        let a = [
            json!({"type":"message_start","message":{"role":"assistant","content":[]}}),
            json!({"type":"ping"}),
            json!({"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}),
            json!({"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"問"}}),
            json!({"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"🪴"}}),
            json!({"type":"content_block_stop","index":0}),
            json!({"type":"message_delta","delta":{"stop_reason":"end_turn"}}),
            json!({"type":"message_stop"}),
        ];
        for (route, events) in [("openai", &o[..]), ("anthropic", &a[..])] {
            let msg = frames(events);
            let mut pieces = Vec::new();
            let content = decode(route, msg.as_bytes(), |part| {
                pieces.push(part.to_owned());
                Some(())
            })
            .unwrap();
            assert_eq!(pieces, ["問", "🪴"]);
            assert_eq!(extract(route, &content).unwrap(), pieces.concat());
            for bad in [
                frames(&events[..events.len() - 1]),
                msg.repeat(2),
                msg.replace("\"item_id\":\"m\"", "\"item_id\":\"wrong\"").replace("\"index\":0", "\"index\":2"),
                msg.replace("\"text_delta\"", "\"thinking_delta\"")
                    .replace("\"問\"", "\"secret\"")
                    .replace("output_text.delta", "refusal.delta"),
                msg.replacen("data: ", "data: {\"type\":\"error\"}\n\ndata: ", 1),
                msg.replacen("event: ", "event: bad", 1),
                msg.replace("end_turn", "max_tokens").replace("completed", "incomplete"),
                msg.replace("text_delta", "thinking_delta")
                    .replace("response.output_text.delta", "response.refusal.delta"),
                msg.replace("data: ", "data: {bad}"),
                format!("{msg}data: {{\"type\":\"error\"}}\n\n"),
                format!(":{}\n{msg}", "x".repeat(262144)),
            ] {
                let rejected = decode(route, bad.as_bytes(), |part| {
                    assert_ne!(part, "secret");
                    Some(())
                });
                assert!(rejected.is_none(), "{route}");
            }
            assert!(decode(route, msg.as_bytes(), |_| None).is_none());
        }
        let mut split = o.clone();
        split[3]["delta"] = json!("問\n");
        split[5]["response"]["output"][0]["content"] =
            json!([{"type":"output_text","text":"問"},{"type":"output_text","text":"🪴"}]);
        assert!(decode("openai", frames(&split).as_bytes(), |_| Some(())).is_none());
        let mut events = o.to_vec();
        let row = o[5]["response"]["output"][0].clone();
        events.insert(5, json!({"type":"response.output_item.done","output_index":0,"item":row}));
        let parse_events = |ev: &[V]| decode("openai", frames(ev).as_bytes(), |_| Some(()));
        assert!(parse_events(&events).is_some());
        for index in [5, 6] {
            let mut bad = events.clone();
            let x = if index == 5 { &mut bad[5]["item"] } else { &mut bad[6]["response"]["output"][0] };
            x["content"].as_array_mut().unwrap().push(json!({"type":"refusal","refusal":"deny"}));
            assert!(parse_events(&bad).is_none());
        }
        let mut bad = events.clone();
        bad[6]["response"]["output"].as_array_mut().unwrap().push(row);
        assert!(parse_events(&bad).is_none());
        events[6]["response"]["error"] = json!({"code":"bad"});
        assert!(parse_events(&events).is_none());
        assert!(decode("openai", frames(&o).replace("問🪴", "changed").as_bytes(), |_| Some(())).is_none());
        let (tx, rx) = channel();
        drop(rx);
        assert!(tx.emit("ignored").is_none() && tx.closed());
    }
    #[test]
    fn transport_drop_stops_reader() {
        let (feed, body) = channel();
        let c = Command::new("/bin/sleep").env_clear().arg("4").stdout(Stdio::piped()).spawn().unwrap();
        let slot = feed.running.clone();
        let start = Instant::now();
        let worker = std::thread::spawn(move || feed.read("openai", c));
        while slot.lock().unwrap().is_none() && start.elapsed() < Duration::from_secs(1) {
            std::thread::yield_now()
        }
        assert!(slot.lock().unwrap().is_some());
        drop(body);
        assert!(worker.join().unwrap().is_none());
        assert!(slot.lock().unwrap().is_none() && start.elapsed() < Duration::from_secs(2));
    }
}
