use parley_wire::*;
use std::collections::{BTreeMap as Map, BTreeSet as Set};
mod align;
pub use align::suggest;
mod command;
pub use command::*;
#[derive(Default, Clone)]
pub struct Vault {
    pub events: Map<String, V>,
    pub order: Vec<String>,
    foreign: Set<String>,
    dead: Set<String>,
    retired: Set<String>,
    heads: Map<String, usize>,
    back: Map<String, Set<String>>,
}
fn issue(e: &V) -> String {
    format!("{}/{}/{}", s(e, "project"), s(e, "room"), s(e, "topic"))
}
fn links(e: &V) -> impl Iterator<Item = &str> {
    strings(&e["refs"]).chain(strings(&e["supersedes"])).chain(e["parent"].as_str().filter(|x| !x.is_empty()))
}
pub fn path(e: &V) -> String {
    format!("events/{}/{}.md", s(e, "device"), s(e, "id"))
}
fn ids(v: &V) -> R<Set<String>> {
    check(list(v)?.iter().all(|x| x.as_str().is_some_and(id)), "invalid_id")?;
    Ok(strings(v).map(String::from).collect())
}
impl Vault {
    pub fn load(v: &V) -> R<Self> {
        let mut db = Self::default();
        exact(v, "events foreign dead retired")?;
        db.dead = ids(&v["dead"])?;
        db.retired = ids(&v["retired"])?;
        db.foreign = ids(&v["foreign"])?;
        for e in list(&v["events"])? {
            db.insert(e, false)?;
        }
        check(db.foreign.iter().all(|k| db.events.contains_key(k)), "invalid_foreign")?;
        db.index()?;
        Ok(db)
    }
    pub fn state(&self) -> V {
        json!({"events":self.events.values().collect::<Vec<_>>(),"foreign":self.foreign,"dead":self.dead,"retired":self.retired})
    }
    fn insert(&mut self, e: &V, external: bool) -> R<()> {
        validate(e)?;
        let k = s(e, "id");
        if self.dead.contains(k) {
            return Ok(());
        }
        if let Some(old) = self.events.get(k) {
            return check(old == e, "quarantined");
        }
        if external {
            self.foreign.insert(k.to_owned());
        }
        self.events.insert(k.to_owned(), e.clone());
        Ok(())
    }
    fn index(&mut self) -> R<()> {
        self.back.clear();
        self.heads.clear();
        self.order.clear();
        let mut counts = Map::new();
        let mut next = Set::new();
        for (k, e) in &self.events {
            let deps: Set<_> = links(e).filter(|x| self.events.contains_key(*x)).collect();
            if deps.is_empty() {
                next.insert((e["at"].as_u64(), k.clone()));
            }
            counts.insert(k.clone(), deps.len());
            for key in deps {
                let prior = &self.events[key];
                check(prior["project"] == e["project"] && prior["room"] == e["room"], "forbidden")?;
                self.back.entry(key.into()).or_default().insert(k.clone());
            }
            for key in strings(&e["supersedes"]) {
                if self.dead.contains(key) {
                    continue;
                }
                let prior = self.events.get(key).ok_or("missing_decision")?;
                check(
                    prior["kind"] == "decision"
                        && prior["visibility"] == e["visibility"]
                        && prior["topic"] == e["topic"],
                    "forbidden",
                )?;
                if !self.foreign.contains(k) {
                    check(!self.foreign.contains(key), "foreign_decision")?;
                    self.retired.insert(key.into());
                }
            }
        }
        while let Some((_, key)) = next.pop_first() {
            for child in self.back.get(&key).into_iter().flatten() {
                let count = counts.get_mut(child).unwrap();
                *count -= 1;
                if *count == 0 {
                    next.insert((self.events[child]["at"].as_u64(), child.clone()));
                }
            }
            let e = &self.events[&key];
            if e["kind"] == "decision" && !self.foreign.contains(&key) && !self.retired.contains(&key) {
                *self.heads.entry(issue(e)).or_default() += 1;
            }
            self.order.push(key);
        }
        check(self.events.len() == self.order.len(), "cycle")
    }
    pub fn status(&self, k: &str) -> &str {
        let e = &self.events[k];
        if self.foreign.contains(k) {
            "foreign"
        } else if self.retired.contains(k) {
            "history"
        } else if e["kind"] != "decision" {
            s(e, "kind")
        } else if self.heads[&issue(e)] > 1 {
            "conflict"
        } else {
            "current"
        }
    }
    pub fn apply(&mut self, items: &[V], external: bool) -> R<()> {
        let mut stage = self.clone();
        for e in items {
            stage.insert(e, external)?;
        }
        stage.index()?;
        *self = stage;
        Ok(())
    }
    pub fn remove(&mut self, k: &str) -> R<()> {
        check(self.events.remove(k).is_some(), "not_found")?;
        self.foreign.remove(k);
        self.retired.remove(k);
        self.dead.insert(k.into());
        self.index()
    }
    pub fn documents(&self) -> Map<String, String> {
        let mut docs = Map::<String, String>::new();
        let mut projects = Set::new();
        for k in &self.order {
            let e = &self.events[k];
            let project = format!("projects/{}.md", s(e, "project"));
            let room = format!("rooms/{}-{}.md", s(e, "project"), s(e, "room"));
            projects.insert(project.clone());
            let ptr = format!("- [{}]({}) · {}\n", k, path(e), self.status(k));
            docs.entry(project).or_default().push_str(&ptr);
            docs.entry(room).or_default().push_str(&ptr);
            docs.insert(path(e), format!("# {k}\n\n{e}\n"));
        }
        docs.insert("index.md".into(), projects.into_iter().collect::<Vec<_>>().join("\n"));
        for (k, refs) in &self.back {
            docs.insert(format!("links/{k}.md"), refs.iter().cloned().collect::<Vec<_>>().join("\n"));
        }
        docs
    }
    pub fn import(&mut self, md: &str) -> R<()> {
        let text = md
            .strip_prefix("# Parley v1\n\n~~~json\n")
            .and_then(|x| x.strip_suffix("\n~~~\n"))
            .ok_or("invalid_pack")?;
        let v = parse(text)?;
        exact(&v, "events hash")?;
        check(s(&v, "hash") == hash(&v["events"]), "hash_mismatch")?;
        self.apply(list(&v["events"])?, true)
    }
}
