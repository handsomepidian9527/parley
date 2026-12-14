use std::{
    env,
    io::{self, Read},
};
fn main() {
    assert_eq!(
        env::args().skip(1).collect::<Vec<_>>(),
        ["-p", "--tools", "", "--no-session-persistence", "--output-format", "text"]
    );
    let profile = env::var("CLAUDE_CONFIG_DIR").unwrap();
    assert_eq!(env::var("HOME").unwrap(), profile);
    let mut prompt = String::new();
    io::stdin().read_to_string(&mut prompt).unwrap();
    let id = std::path::Path::new(&profile).file_name().unwrap().to_str().unwrap();
    println!("{}", fixture::review(id, prompt.trim()));
}
#[path = "../../fixtures/shared.rs"]
mod fixture;
