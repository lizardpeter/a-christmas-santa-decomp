//! Touches, mouse, keyboard and gamepad, collected between two updates.
use crate::frame::Vec2;

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
pub enum Key {
    /// Also climbs.
    Left,
    /// Also dives.
    Right,
    Up,
    Down,
    Rocket,
    Confirm,
    Back,
}

#[derive(Clone, Copy, Debug)]
pub enum Pointer {
    Down(u64, Vec2),
    Move(u64, Vec2),
    Up(u64, Vec2),
}

#[derive(Default)]
pub struct Input {
    pub pointers: Vec<Pointer>,
    pub pressed: Vec<Key>,
    pub(crate) held: Vec<Key>,
}

impl Input {
    pub fn key(&mut self, key: Key, down: bool) {
        if !down {
            // two physical keys may stand for one: each release takes back one press
            if let Some(i) = self.held.iter().position(|&k| k == key) {
                self.held.swap_remove(i);
            }
        } else {
            self.held.push(key);
            self.pressed.push(key);
        }
    }

    pub fn held(&self, key: Key) -> bool {
        self.held.contains(&key)
    }

    pub fn hit(&self, key: Key) -> bool {
        self.pressed.contains(&key)
    }

    /// Any press that means "go on".
    pub fn tapped(&self) -> bool {
        self.hit(Key::Confirm) || self.hit(Key::Rocket) || self.pointers.iter().any(|p| matches!(p, Pointer::Up(..)))
    }

    /// When the window loses the keyboard, no release will come.
    pub fn release_all(&mut self) {
        self.held.clear();
    }

    pub fn end_update(&mut self) {
        self.pointers.clear();
        self.pressed.clear();
    }
}
