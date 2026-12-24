//! Saves, prices and rewards, and a whole game played without a window.
use santa::{
    save::{MAX_LEVEL, Save},
    scenes::{mission, upgrade},
};

#[test]
fn saves_survive_the_round_trip() {
    let save = Save {
        money: 1234,
        day: 17,
        ending: true,
        mission: [1, 2, 3, 6, 5],
        upgrade: [10, 0, 3, 4, 5, 2, 9],
        best_speed: 123.456,
        best_time: 0.1,
        special: 6,
        music: false,
        ..Save::default()
    };
    assert_eq!(Save::from_text(&save.to_text()), Some(save));
}

#[test]
fn damaged_saves_are_refused() {
    let text = Save::default().to_text();
    for end in 0..text.trim_end().len() {
        assert_eq!(Save::from_text(&text[..end]), None, "cut at {end}");
    }
    for (from, to) in [
        ("upgrade 0", "upgrade 11"),
        ("mission 1", "mission 0"),
        ("best_time 0", "best_time NaN"),
        ("day 1", "day -3"),
        ("money 0", "money x"),
        ("save 1", "save 2"),
    ] {
        assert!(text.contains(from));
        assert_eq!(Save::from_text(&text.replace(from, to)), None, "{to}");
    }
}

#[test]
fn everything_can_be_bought_and_nothing_more() {
    let mut save = Save { money: i32::MAX, ..Save::default() };
    assert!(!upgrade::buy(&mut save, 6), "fuel needs a rocket");
    for (i, max) in MAX_LEVEL.into_iter().enumerate() {
        for _ in 0..max {
            assert!(upgrade::buy(&mut save, i));
        }
        assert!(!upgrade::buy(&mut save, i));
    }
    assert_eq!(save.upgrade, MAX_LEVEL);
    let mut poor = Save { money: 19, ..Save::default() };
    assert!(!upgrade::buy(&mut poor, 0));
    assert_eq!((poor.money, poor.upgrade[0]), (19, 0));
    poor.money = 20;
    assert!(upgrade::buy(&mut poor, 0));
    assert_eq!((poor.money, poor.upgrade[0]), (0, 1));
}

#[test]
fn missions_pay_once_and_end() {
    let mut save = Save { best_distance: 7.0, best_height: 5.9, special: 2, ..Save::default() };
    let done = mission::completed(&save);
    assert_eq!(done, [true, false, false, false, true]);
    assert_eq!(mission::settle(&mut save, done), 141 + 28);
    assert_eq!((save.money, save.mission), (169, [2, 1, 1, 1, 2]));
    assert_eq!(mission::completed(&save), [false; 5]);
    // far beyond the last goal
    save = Save { best_distance: 1e6, best_height: 1e6, best_speed: 1e6, best_time: 1e6, special: 6, ..save };
    for _ in 0..20 {
        let done = mission::completed(&save);
        mission::settle(&mut save, done);
    }
    assert_eq!(save.mission, [6; 5]);
}
