pub fn review(id: &str, prompt: &str) -> String {
    use std::{fs, time::Duration};
    let cwd = std::env::current_dir().unwrap();
    let store = cwd.parent().unwrap();
    assert_eq!(fs::read_dir(&cwd).unwrap().count(), 0);
    assert!(!prompt.contains("DO_NOT_SEND"));
    if prompt.contains("PARLEY_RELAY_FIXTURE") {
        // Only the project-built stand-ins receive this serial scenario. The parallel
        // fixture barrier below is deliberately unchanged for ordinary group dispatch.
        for note in ["先確認 25 的依據", "比較多走 30 公尺的影響", "補一條零轉彎的案例", "分析過程"]
        {
            assert!(!prompt.contains(note));
        }
        let packet = parley_wire::parse(prompt).unwrap();
        let question = packet["question"].as_str().unwrap();
        let delta = parley_wire::parse(question.lines().last().unwrap()).unwrap();
        let hop = delta["第幾棒"].as_u64().unwrap() as usize;
        let team = delta["夥伴"].as_array().unwrap();
        assert_eq!(team.len(), 3);
        assert!((1..=5).contains(&hop));
        assert_eq!(["A", "B", "G"][(hop - 1) % 3], id);
        assert_eq!(delta["接棒"], team[(hop - 1) % 3]);
        let prior = delta["上文"].as_array().unwrap();
        assert_eq!(prior.len(), usize::from(hop > 1));
        let points = ["轉彎會讓人迷路嗎？", "路程太長怎麼辦？", "夜間視線怎麼算？", "雨天是否另測？", "誰來決定取捨？"];
        if hop > 1 {
            assert_eq!(prior[0]["棒"], hop - 1);
            assert_eq!(prior[0]["發言"], team[(hop - 2) % 3]);
            assert_eq!(prior[0]["原句"], points[hop - 2]);
            assert_eq!(prior[0]["立場"], "先做步行測試。");
        }
        let rationale = "分析過程：保留不同走法，觀察行人在轉彎時猶豫多久，並記下偏離建議路徑的原因。".repeat(4);
        let next = team[hop % 3].as_str().unwrap();
        return format!("{rationale}\n共識：先做步行測試。\n異議：{}\n@{next}", points[hop - 1]);
    }
    let diff = prompt.contains("turns * 25");
    let pair = diff && prompt.contains("這次改動會影響哪些人？");
    if diff {
        assert!(
            prompt.contains("F1.swift")
                && !prompt.contains("scoring.swift")
                && prompt.contains("先比較步行距離與轉彎次數")
        );
        for (lane, note) in [("A", "先確認 25 的依據"), ("B", "比較多走 30 公尺的影響"), ("G", "補一條零轉彎的案例")]
        {
            assert_eq!(prompt.contains(note), lane == id);
        }
    }
    let echo = prompt.contains("R1:PRIVATE_ECHO");
    if echo {
        for lane in ["A", "B", "G"] {
            assert_eq!(prompt.contains(&format!("PRIVATE_FIXTURE_{lane}")), id == lane);
        }
    }
    fs::write(store.join(id), b"ready").unwrap();
    for _ in 0..200 {
        if store.join("A").is_file() && store.join("B").is_file() && (pair || store.join("G").is_file()) {
            if diff {
                return match id {
                    "A" => "模擬審查：先記下每次轉彎加 25 公尺的理由。",
                    "B" => "模擬審查：多走 30 公尺、少一次轉彎，分數反而多 5。",
                    _ => "模擬審查：補一個沒有轉彎的基準案例。",
                }
                .into();
            }
            if echo {
                return format!("PRIVATE_FIXTURE_{id}");
            }
            return format!("mock-{id}:{}", parley_wire::hash(&prompt));
        }
        std::thread::sleep(Duration::from_millis(10))
    }
    panic!("reviewers did not overlap")
}
