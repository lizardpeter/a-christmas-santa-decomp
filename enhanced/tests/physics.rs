//! The simulation against the original's machine code, and against itself at different frame rates.
use santa::{
    frame::vec2,
    save::Save,
    scenes::flight::reward,
    sim::{Controls, Landing, Sim, TICK, start_speed},
};
use std::collections::HashMap;

/// One side of a vector: the variables by name.
struct Vars<'a>(HashMap<&'a str, &'a str>);

impl Vars<'_> {
    fn words(&self, name: &str) -> Vec<u32> {
        self.0[name].split(',').map(|w| u32::from_str_radix(w, 16).unwrap()).collect()
    }

    fn f(&self, name: &str) -> f32 {
        f32::from_bits(self.words(name)[0])
    }

    fn i(&self, name: &str) -> i32 {
        self.words(name)[0] as i32
    }

    fn v(&self, name: &str) -> santa::frame::Vec2 {
        let w = self.words(name);
        vec2(f32::from_bits(w[0]), f32::from_bits(w[1]))
    }

    fn sim(&self) -> Sim {
        Sim {
            speed_limit: self.f("speed_limit"),
            acceleration: self.f("acceleration"),
            air: self.f("air"),
            rocket_power: self.f("rocket_power"),
            fuel_limit: 100.0,
            basis: self.f("basis"),
            gravity: self.f("gravity"),
            speed: self.f("speed"),
            best_speed: self.f("best_speed"),
            angle: self.f("angle"),
            height: self.f("height"),
            best_height: self.f("best_height"),
            distance: self.f("distance"),
            time: self.f("time"),
            fuel: self.f("fuel"),
            crash: self.f("crash"),
            control_power: self.f("control_power"),
            view: self.v("view"),
            world: self.v("world"),
            old_y: self.v("old").y,
        }
    }
}

#[test]
fn one_tick_is_the_originals() {
    let table = include_str!("physics.tsv");
    let mut lines = table.lines();
    let names: Vec<&str> = lines.next().unwrap().split('\t').skip(1).collect();
    let half = names.len() / 2;
    let mut count = HashMap::new();
    for (n, line) in lines.enumerate() {
        let (step, values) = line.split_once('\t').unwrap();
        let values: Vec<&str> = values.split('\t').collect();
        let side = |from: usize| Vars(names[..half].iter().copied().zip(values[from..].iter().copied()).collect());
        let (before, after) = (side(0), side(half));
        let (mut sim, want) = (before.sim(), after.sim());
        let mut controls = Controls {
            climb: before.i("left") != 0,
            dive: before.i("right") != 0 && before.i("left") == 0,
            rocket: before.i("rocket") != 0,
        };
        match step {
            "fly" => {
                let landing = sim.fly(1.0, controls);
                let drop = (after.i("flying") == 0).then(|| match after.i("drop") {
                    1 => Landing::Drop,
                    2 => Landing::Crash,
                    _ => Landing::Slide,
                });
                assert_eq!(landing, drop, "vector {n}");
            }
            "steer" => {
                // the original's method calls ControlAcceleration, which the harness only records
                if before.i("flying") != 0 {
                    sim.steer(1.0, controls);
                }
                sim.control_power = want.control_power;
            }
            "power" => {
                (controls.climb, controls.dive, controls.rocket) = (true, false, false);
                sim.steer(1.0, controls);
                sim.angle = want.angle;
            }
            "follow" => {
                sim.follow(1.0, before.i("flying") != 0);
                // the original keeps Santa on whole pixels
                assert!((sim.view.x - want.view.x).abs() < 1.0, "vector {n}");
                sim.view.x = want.view.x;
            }
            _ => panic!("{step}"),
        }
        assert_eq!(format!("{sim:?}"), format!("{want:?}"), "vector {n}, {step}");
        *count.entry(step).or_insert(0) += 1;
    }
    assert_eq!(count.len(), 4, "{count:?}");
}

/// A flight along fixed angles: rocket and nose up for a while, then level, then slowly down.
fn play(save: &Save, fps: f32) -> Sim {
    let mut sim = Sim::new(save);
    sim.speed = start_speed(save.upgrade[0]).min(sim.speed_limit);
    sim.height = (save.upgrade[1] + 5) as f32;
    let k = 1.0 / fps / TICK;
    for n in 0.. {
        let t = n as f32 / fps;
        let controls = Controls { rocket: t < 6.0, ..Controls::default() };
        sim.angle = if t < 6.0 { t.min(2.0) * -12.0 } else { ((t - 6.0) * 6.0 - 24.0).min(12.0) };
        sim.steer(k, controls);
        if sim.fly(k, controls).is_some() || t > 600.0 {
            break;
        }
    }
    sim
}

fn upgraded(level: i32) -> Save {
    let small = level.min(5);
    Save { upgrade: [level, level, level, level, small, small, level], ..Save::default() }
}

#[test]
fn frame_rate_changes_nothing() {
    for level in [0, 2, 5, 10] {
        let save = upgraded(level);
        let (slow, fast) = (play(&save, 60.0), play(&save, 1000.0));
        println!("level {level}: 60 fps {} in {} s, 1000 fps {} in {} s", slow.distance, slow.time, fast.distance, fast.time);
        assert!((slow.distance / fast.distance - 1.0).abs() < 0.03, "level {level}: {} and {}", slow.distance, fast.distance);
        assert!((slow.time / fast.time - 1.0).abs() < 0.03, "level {level}: {} and {}", slow.time, fast.time);
    }
}

#[test]
fn flights_are_as_long_as_the_originals() {
    for level in [0, 2, 5, 10] {
        let save = upgraded(level);
        let (original, smooth) = (play(&save, 1.0 / TICK), play(&save, 144.0));
        println!(
            "level {level}: original {} in {} s, 144 fps {} in {} s",
            original.distance, original.time, smooth.distance, smooth.time
        );
        assert!((smooth.distance / original.distance - 1.0).abs() < 0.08, "{} and {}", smooth.distance, original.distance);
    }
}

#[test]
fn rewards() {
    // (int)(d * 4), then + height, then + time * 4, cut to a whole number each time
    assert_eq!(reward(8.8, 10.3, 5.07), 65);
    assert_eq!(reward(1e6, 0.0, 0.0), 99_999);
}
