use super::*;
impl Vault {
    pub fn align(&self, q: &V) -> R<V> {
        let dest = s(q, "destination");
        let classes = ids(&q["classes"])?;
        let wanted = ids(&q["refs"])?;
        check(
            DEST.contains(&dest) && matches!(s(q, "mode"), "work" | "chat") && !s(q, "question").trim().is_empty(),
            "invalid_query",
        )?;
        check(
            ["project", "room", "topic"].iter().all(|f| id(s(q, f)))
                && classes.iter().all(|x| KINDS.contains(&x.as_str())),
            "invalid_scope",
        )?;
        let scoped = |k: &str| {
            self.events.get(k).is_some_and(|e| {
                issue(e) == issue(q)
                    && classes.contains(s(e, "kind"))
                    && (dest == "local" || (e["visibility"] == "share" && !self.foreign.contains(k)))
            })
        };
        let mut reasons = Map::new();
        let mut missing = Set::new();
        let mut pairs = Vec::new();
        for k in &self.order {
            let e = &self.events[k];
            if !scoped(k) {
                continue;
            }
            let status = self.status(k);
            if matches!(status, "current" | "conflict" | "pin" | "dissent")
                || (q["mode"] == "work" && status == "work")
                || dest == "export"
            {
                reasons.insert(k.as_str(), status);
            }
            let parent = s(e, "parent");
            if status == "answer" && scoped(parent) && self.events[parent]["kind"] == "ask" && q["mode"] == "chat" {
                pairs.push([parent, k.as_str()]);
            }
        }
        for k in &wanted {
            if scoped(k) {
                reasons.insert(k, "explicit");
            } else {
                missing.insert("unavailable");
            }
        }
        for k in reasons.keys().copied().collect::<Vec<_>>() {
            for key in links(&self.events[k]) {
                if scoped(key) {
                    reasons.entry(key).or_insert("reference");
                } else {
                    missing.insert("unavailable");
                }
            }
        }
        let mut payload = json!({"project":q["project"],"room":q["room"],"topic":q["topic"],"question":q["question"],
            "mode":q["mode"],"endpoint":q["endpoint"].as_str().map(|url|hash(&url)),"destination":dest,"budget":if matches!(dest,"export"|"local"){"offline"}else{"gateway"},
            "missing":missing,"quotes":[]});
        let quote = |key: &str, why: &str| {
            let e = &self.events[key];
            json!({"id":key,"body":e["body"],"author":e["author"],"kind":e["kind"],"status":self.status(key),"hash":e["hash"],
                "path":path(e),"why":why,"links":links(e).filter(|k|scoped(k)).collect::<Vec<_>>()})
        };
        let rows = self.order.iter().filter_map(|k| reasons.get(k.as_str()).map(|why| quote(k, why)));
        payload["quotes"] = V::Array(rows.collect());
        if let Some(debate) = q.get("debate") {
            check(
                matches!(dest, "openai" | "anthropic")
                    && if debate.get("statement").is_some() {
                        wanted.is_empty()
                            && !self.dead.contains(s(debate, "ref"))
                            && !self.events.contains_key(s(debate, "ref"))
                    } else {
                        wanted.len() == 1 && wanted.contains(s(debate, "ref"))
                    },
                "invalid_debate",
            )?;
            payload["debate"] = debate.clone();
            payload["quotes"].as_array_mut().unwrap().retain(|row| {
                row["id"] == debate["ref"] || matches!(s(row, "status"), "current" | "conflict" | "history" | "dissent")
            });
            debate_parts(&payload)?;
            check(fits(&payload), "narrow_topic")?;
        } else if dest == "export" {
            let events: Vec<_> = self.order.iter().filter(|k| scoped(k)).map(|k| &self.events[k]).collect();
            let bundle = json!({"hash":hash(&events),"events":events});
            payload["packet"] = json!(format!("# Parley v1\n\n~~~json\n{bundle}\n~~~\n"));
        } else {
            check(fits(&payload), "narrow_topic")?;
            for pair in pairs.iter().rev().take(3) {
                let mut next = payload.clone();
                let rows = next["quotes"].as_array_mut().unwrap();
                rows.extend(pair.iter().filter(|k| reasons.insert(k, "recent").is_none()).map(|k| quote(k, "recent")));
                if !fits(&next) {
                    break;
                }
                payload = next;
            }
        }
        Ok(payload)
    }
}
pub fn suggest(text: &str, projects: &V) -> R<V> {
    let mut hits = Vec::new();
    for p in list(projects)? {
        if p["allowed"] != true || !id(s(p, "id")) {
            continue;
        }
        let alias = strings(&p["aliases"]).find(|a| a.trim() == text.trim() && a.chars().count() > 1);
        let keyword = strings(&p["keywords"]).find(|a| a.chars().count() > 1 && text.contains(a));
        let direct = text.split_whitespace().any(|word| word == format!("[[{}]]", s(p, "id")));
        if alias.is_some() || keyword.is_some() || direct {
            hits.push(json!({"id":p["id"],"exact":direct||alias.is_some(),"why":alias.or(keyword).unwrap_or("link")}));
        }
    }
    let selected = if hits.len() == 1 && hits[0]["exact"] == true { hits[0]["id"].clone() } else { V::Null };
    Ok(json!({"selected":selected,"suggestions":hits}))
}
