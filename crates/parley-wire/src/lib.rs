mod debate;
pub use debate::{debate_parts, legacy_prompt, DEBATE_RULES};
pub use serde_json::{json, Value as V};
use sha2::{Digest, Sha256};
pub type R<T> = Result<T, &'static str>;
pub const KINDS: [&str; 9] = ["decision", "dissent", "pin", "ask", "answer", "work", "note", "bookmark", "review"];
pub const DEST: [&str; 4] = ["local", "openai", "anthropic", "export"];
pub const FIELDS: &str =
    "id device project room topic author source kind body parent refs supersedes visibility at hash";
pub fn check(ok: bool, error: &'static str) -> R<()> {
    ok.then_some(()).ok_or(error)
}
pub fn parse(s: &str) -> R<V> {
    check(s.len() <= 16_777_216, "too_large")?;
    serde_json::from_str(s).map_err(|_| "invalid_input")
}
pub fn hash(x: &impl serde::Serialize) -> String {
    format!("{:x}", Sha256::digest(serde_json::to_vec(x).expect("JSON value")))
}
pub fn s<'a>(v: &'a V, k: &str) -> &'a str {
    v[k].as_str().unwrap_or("")
}
pub fn id(x: &str) -> bool {
    (1..=72).contains(&x.len()) && x.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'-' || b == b'_')
}
pub fn strings(a: &V) -> impl Iterator<Item = &str> {
    a.as_array().into_iter().flatten().filter_map(V::as_str)
}
pub fn list(v: &V) -> R<&Vec<V>> {
    v.as_array().ok_or("invalid_list")
}
pub fn exact(v: &V, fields: &str) -> R<()> {
    let object = v.as_object().ok_or("invalid_fields")?;
    let mut keys = fields.split_whitespace();
    check(object.len() == keys.clone().count() && keys.all(|k| object.contains_key(k)), "invalid_fields")
}
pub fn seal(mut e: V) -> V {
    if let Some(o) = e.as_object_mut() {
        o.remove("hash");
        e["hash"] = json!(hash(&e));
    }
    e
}
pub fn validate(e: &V) -> R<()> {
    exact(e, FIELDS)?;
    for f in ["id", "device", "project", "room", "topic"] {
        check(id(s(e, f)), "invalid_id")?
    }
    for f in ["refs", "supersedes"] {
        let a = list(&e[f])?;
        check(a.len() <= 32 && a.iter().all(|x| x.as_str().is_some_and(id)), "invalid_ref")?;
    }
    let k = s(e, "kind");
    let src = s(e, "source");
    let text = s(e, "body");
    check(e["parent"] == "" || id(s(e, "parent")), "invalid_parent")?;
    for (value, limit) in [(s(e, "author"), 120), (text, 65536)] {
        check(!value.trim().is_empty() && value.len() <= limit, "invalid_text")?;
    }
    check(e["at"].as_u64().is_some() && KINDS.contains(&k), "invalid_fields")?;
    check(matches!(src, "owner" | "model" | "document" | "tool" | "link"), "invalid_fields")?;
    check(
        matches!(s(e, "visibility"), "local" | "share") && (k == "decision" || list(&e["supersedes"])?.is_empty()),
        "forbidden",
    )?;
    check((k != "decision" || src == "owner") && (k != "dissent" || !list(&e["refs"])?.is_empty()), "not_confirmed")?;
    check((k == "bookmark") == (src == "link") && (k != "bookmark" || e["visibility"] == "local"), "private_link")?;
    check(seal(e.clone()) == *e, "hash_mismatch")
}
pub fn estimate(p: &V) -> usize {
    // Charge one unit per ASCII, two for common CJK and four for supplementary scalars.
    let units = |text: &str| text.chars().map(|c| [0, 1, 2, 2, 4][c.len_utf8()]).sum::<usize>();
    let quotes = p["quotes"].as_array().into_iter().flatten();
    units(s(p, "question"))
        + units(s(&p["debate"], "seat"))
        + units(s(&p["debate"], "opponent"))
        + units(s(&p["debate"], "statement"))
        + quotes.map(|q| units(s(q, "author")) + units(s(q, "body"))).sum::<usize>()
}
pub fn fits(p: &V) -> bool {
    estimate(p) <= 3232 && p.to_string().len() <= 12_288
}
pub fn approval(payload: &V, expires: u64) -> V {
    json!({"payload":payload,"expires":expires,"digest":hash(&(payload,expires))})
}
pub fn verify(a: &V, route: &str, now: u64) -> R<()> {
    let payload = &a["payload"];
    let until = a["expires"].as_u64().ok_or("expired")?;
    check(until > now && until <= now.saturating_add(300), "expired")?;
    check(s(payload, "destination") == route && DEST.contains(&route), "approval_invalid")?;
    check(approval(payload, until) == *a, "approval_invalid")
}
#[test]
fn contract() {
    assert_eq!(parse(&json!({"a":1}).to_string()), Ok(json!({"a":1})));
    for bad in ["{}", "null", "[]", "{\"id\":\"../\"}"] {
        assert!(validate(&parse(bad).unwrap()).is_err())
    }
    assert!(parse("{").is_err());
    assert_eq!(hash(&"abc").len(), 64);
    assert_eq!(estimate(&json!({"question":"問","quotes":[{"author":"A","body":"🪴","hash":"x".repeat(64)}]})), 7);
    assert!(fits(&json!({"question":"x".repeat(3232)})));
}
