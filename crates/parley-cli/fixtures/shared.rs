pub fn review(id: &str, prompt: &str) -> String {
    use std::{fs, time::Duration};
    let cwd = std::env::current_dir().unwrap();
    let store = cwd.parent().unwrap();
    assert_eq!(fs::read_dir(&cwd).unwrap().count(), 0);
    assert!(!prompt.contains("DO_NOT_SEND"));
    fs::write(store.join(id), b"ready").unwrap();
    for _ in 0..200 {
        if ["A", "B", "G"].iter().all(|k| store.join(k).is_file()) {
            return format!("mock-{id}:{}", parley_wire::hash(&prompt));
        }
        std::thread::sleep(Duration::from_millis(10))
    }
    panic!("reviewers did not overlap")
}
