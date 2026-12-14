pub fn review(id: &str, prompt: &str) -> String {
    use std::{fs, time::Duration};
    let cwd = std::env::current_dir().unwrap();
    let store = cwd.parent().unwrap();
    assert_eq!(fs::read_dir(&cwd).unwrap().count(), 0);
    assert!(!prompt.contains("DO_NOT_SEND"));
    let echo = prompt.contains("R1:PRIVATE_ECHO");
    if echo {
        for lane in ["A", "B", "G"] {
            assert_eq!(prompt.contains(&format!("PRIVATE_FIXTURE_{lane}")), id == lane);
        }
    }
    fs::write(store.join(id), b"ready").unwrap();
    for _ in 0..200 {
        if ["A", "B", "G"].iter().all(|k| store.join(k).is_file()) {
            if echo {
                return format!("PRIVATE_FIXTURE_{id}");
            }
            return format!("mock-{id}:{}", parley_wire::hash(&prompt));
        }
        std::thread::sleep(Duration::from_millis(10))
    }
    panic!("reviewers did not overlap")
}
