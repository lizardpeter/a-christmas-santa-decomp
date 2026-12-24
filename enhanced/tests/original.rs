//! Needs the original game: set SANTA_IPA to its .ipa file, or run tools/fetch_originals.py. Without it these pass unseen.
use santa::{
    audio::Audio,
    frame::{Source, View},
    game::Game,
    input::{Input, Key},
    ipa::Ipa,
    save::Store,
    scenes::Next,
};
use std::rc::Rc;

fn original() -> Option<Rc<Ipa>> {
    let default = concat!(env!("CARGO_MANIFEST_DIR"), "/../.work/originals/iOS_1_1_1.ipa");
    let path = std::env::var("SANTA_IPA").unwrap_or(default.into());
    let data = std::fs::read(&path).map_err(|_| eprintln!("no original at {path}: not tested")).ok()?;
    Some(Rc::new(Ipa::open(data).unwrap()))
}

/// Every picture and sound the program names is in the file and can be decoded.
#[test]
fn all_files_decode() {
    let Some(ipa) = original() else { return };
    let mut audio = Audio::new(ipa.clone());
    for file in Audio::files() {
        assert!(audio.decode(file).is_some_and(|d| d.duration().as_secs_f32() > 0.05), "{file}");
    }
    let sources = [
        include_str!("../src/scenes/menu.rs"),
        include_str!("../src/scenes/opening.rs"),
        include_str!("../src/scenes/flight.rs"),
        include_str!("../src/scenes/mission.rs"),
        include_str!("../src/scenes/upgrade.rs"),
        include_str!("../src/scenes/ending.rs"),
    ];
    let mut count = 0;
    for name in sources.iter().flat_map(|s| s.split('"')).filter(|s| s.ends_with(".png")) {
        // of a name with a number in it, the first one that every such set has
        let name = name.replace("complete_{}", "complete_g").replace("{n}", "1").replace("{}", "1");
        if name.contains('{') || name == "common_none.png" {
            continue;
        }
        assert!(ipa.image(&name).w > 1, "{name}");
        count += 1;
    }
    assert!(count > 200, "{count}");
}

/// Presses random keys for a long time in every scene: nothing may panic or draw a missing picture.
#[test]
fn random_play() {
    let Some(ipa) = original() else { return };
    let mut seen = std::collections::HashSet::new();
    for seed in 1..=12u64 {
        let mut game = Game::new(ipa.clone(), Store::Nowhere, seed);
        let mut random = santa::rng::Rng::new(seed * 7919);
        let mut input = Input::default();
        let view = View::fit([960.0, 1024.0, 2560.0][seed as usize % 3], [540.0, 768.0, 1080.0][seed as usize % 3]);
        game.save.money = if seed % 2 == 0 { 0 } else { 2_000_000 };
        for _ in 0..40_000 {
            if random.below(20) == 0 {
                let keys =
                    [Key::Left, Key::Right, Key::Up, Key::Down, Key::Rocket, Key::Confirm, Key::Confirm, Key::Confirm, Key::Back];
                let count = if random.below(20) == 0 { 9 } else { 8 }; // Back only rarely
                let key = keys[random.below(count) as usize];
                input.key(key, !input.held(key));
            }
            game.update([1.0 / 30.0, 1.0 / 60.0, 1.0 / 144.0][random.below(3) as usize], &mut input, view);
            if random.below(30) == 0 {
                for q in game.draw().quads {
                    assert!(q.center.x.is_finite() && q.center.y.is_finite());
                    if let Source::Image(name) = q.source {
                        assert!(ipa.has(&name), "{name}");
                    }
                }
            }
            seen.insert(format!("{:?}", game.scene()));
        }
    }
    for scene in [Next::Menu, Next::Opening, Next::Ready, Next::Flight, Next::Mission, Next::Upgrade] {
        assert!(seen.contains(&format!("{scene:?}")), "{scene:?} was never reached");
    }
}
