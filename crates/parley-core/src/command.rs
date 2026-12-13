use super::*;
pub fn bind(old: &V, target: &V, confirm: bool) -> R<V> {
    let mut out = target.clone();
    let valid = id(s(target, "adapterId"))
        && id(s(target, "profileId"))
        && !s(target, "configDir").is_empty()
        && !s(target, "directoryId").is_empty()
        && matches!(s(target, "identityGeneration"), "verified" | "unverified");
    let same = identity(old, target);
    let changed = !valid || (!old.is_null() && !same && !confirm);
    let bump = !same || changed || confirm;
    if changed {
        out["identityGeneration"] = json!("changed");
    }
    out["bindingEpoch"] =
        json!(old["bindingEpoch"].as_u64().unwrap_or(0).checked_add(bump as u64).ok_or("epoch_limit")?);
    out["resume"] = json!(same && !changed && !confirm);
    out["pending"] = V::Null;
    Ok(out)
}
fn identity(a: &V, b: &V) -> bool {
    ["adapterId", "profileId", "configDir", "directoryId", "identityGeneration"].iter().all(|f| a[f] == b[f])
}
pub fn accepts(current: &V, started: &V) -> bool {
    current["identityGeneration"] != "changed"
        && current["bindingEpoch"].as_u64().is_some()
        && current["bindingEpoch"] == started["bindingEpoch"]
        && identity(current, started)
}
pub fn invoke(r: &V) -> R<V> {
    let op = s(r, "op");
    match op {
        "ping" => return Ok(json!({"ok":"pong"})),
        "version" => return Ok(json!({"version":env!("CARGO_PKG_VERSION")})),
        "suggest" => return suggest(s(r, "text"), &r["projects"]),
        _ => (),
    }
    let mut db = if r["state"].is_null() { Vault::default() } else { Vault::load(&r["state"])? };
    let q = &r["query"];
    match op {
        "view" => (),
        "save" => {
            check(r["confirmed"] == true, "not_confirmed")?;
            let event = seal(r["event"].clone());
            check(!db.dead.contains(s(&event, "id")), "deleted")?;
            db.apply(&[event], false)?;
        }
        "delete" => db.remove(s(r, "id"))?,
        "clear" => {
            check(r["confirmed"] == true, "not_confirmed")?;
            let mut dead = db.dead;
            dead.extend(db.events.into_keys());
            db = Vault { dead, ..Default::default() };
        }
        "import" => db.import(s(r, "packet"))?,
        "preview" | "approve" => {
            let now = r["now"].as_u64().ok_or("expired")?;
            if r["deadline"].as_u64().is_some_and(|t| t <= now) {
                return Ok(json!({"error":"timeout","missing":["alignment"],"options":["wait","sentence","cancel"]}));
            }
            let payload = db.align(q)?;
            if op == "approve" {
                let proof = &r["preview"];
                check(
                    r["confirmed"] == true && proof["payload"] == payload && payload["missing"] == json!([]),
                    "approval_invalid",
                )?;
                verify(proof, s(q, "destination"), now)?;
                return Ok(json!({"approved":proof}));
            }
            return Ok(json!({"preview":approval(&payload,now.saturating_add(300)),"tokens":estimate(&payload)}));
        }
        _ => return Err("invalid_input"),
    }
    let rows: Vec<_> = db
        .order
        .iter()
        .filter(|k| q.is_null() || issue(&db.events[*k]) == issue(q))
        .map(|k| {
            let mut row = db.events[k].clone();
            row["status"] = json!(db.status(k));
            row["path"] = json!(path(&row));
            row
        })
        .collect();
    Ok(json!({"state":db.state(),"timeline":rows}))
}
