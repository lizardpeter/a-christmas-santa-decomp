//! The game's screens and what they share.
mod ending;
pub mod flight;
mod menu;
pub mod mission;
mod opening;
pub mod upgrade;

use crate::{
    audio::Audio,
    frame::{Frame, View, vec2},
    input::Input,
    ipa::Ipa,
    rng::Rng,
    save::{Save, Store},
};

/// Seconds per tick of the scenes the original runs every 0.1 s; its timer fires every sixth or seventh frame.
pub const SLOW: f32 = 0.11;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Next {
    Menu,
    Opening,
    Ready,
    Flight,
    Mission,
    Upgrade,
    Ending,
}

/// Everything a scene can use.
pub struct Ctx<'a> {
    pub ipa: &'a Ipa,
    pub save: &'a mut Save,
    pub store: &'a Store,
    pub audio: &'a mut Audio,
    pub input: &'a Input,
    pub rng: &'a mut Rng,
    pub view: View,
    pub lost_focus: bool,
}

impl Ctx<'_> {
    pub fn store(&self) {
        self.store.store(self.save);
    }
}

pub trait Scene {
    fn update(&mut self, dt: f32, cx: &mut Ctx) -> Option<Next>;
    fn draw(&self, frame: &mut Frame, cx: &Ctx);
}

pub fn create(next: Next, cx: &mut Ctx) -> Box<dyn Scene> {
    match next {
        Next::Menu => Box::new(menu::Menu::new()),
        Next::Opening => Box::new(opening::Opening::new()),
        Next::Ready => Box::new(opening::Ready::new()),
        Next::Flight => Box::new(flight::Flight::new(cx)),
        Next::Mission => Box::new(mission::Mission::new(cx)),
        Next::Upgrade => Box::new(upgrade::Upgrade::new(cx)),
        Next::Ending => Box::new(ending::Ending::new(cx)),
    }
}

/// Counts the ticks of a scripted scene.
struct Ticks {
    length: f32,
    time: f32,
}

impl Ticks {
    fn new(length: f32) -> Ticks {
        Ticks { length, time: 0.0 }
    }

    fn pass(&mut self, dt: f32) -> u32 {
        self.time += dt;
        let n = (self.time / self.length) as u32;
        self.time -= n as f32 * self.length;
        n
    }
}

/// A number with its last digit at `x` and `step` between digits.
pub fn digits(f: &mut Frame, file: &str, value: i32, x: f32, step: f32, y: f32) {
    let text = value.max(0).to_string();
    let left = x - step * (text.len() - 1) as f32;
    for (i, d) in text.chars().enumerate() {
        f.image(file.replace("{}", &d.to_string()), vec2(left + step * i as f32, y));
    }
}
