//! The physics of the flight: `-[GameLoop SantaFlyLoop]`, `ControlAcceleration`, and the parts of `GameTimer:` and
//! `GameMainLoop` that move Santa and the world.
//!
//! The original advances by a fixed amount per timer tick. Here every amount is multiplied by `k`, the length of the step
//! in ticks, so the simulation runs at the display's rate. With `k = 1` each function computes exactly what the original
//! does, to the last bit; tests/physics.rs checks that against results of the original's machine code.
use crate::{
    frame::{Vec2, vec2},
    save::Save,
};

/// Seconds per tick. The original asks cocos2d for 0.05, but its timer drops the time left over and so fires every third
/// or fourth frame at 60 Hz. The game's own clock counts 0.065 per tick.
pub const TICK: f32 = 0.065;

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Controls {
    pub climb: bool,
    pub dive: bool,
    pub rocket: bool,
}

#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Landing {
    /// Slow: Santa just drops.
    Drop,
    /// Head or feet first.
    Crash,
    Slide,
}

#[derive(Clone, Debug, PartialEq)]
pub struct Sim {
    // what the upgrades set
    pub speed_limit: f32,
    pub acceleration: f32,
    pub air: f32,
    pub rocket_power: f32,
    pub fuel_limit: f32,
    pub basis: f32,
    pub gravity: f32,
    // the flight
    pub speed: f32,
    pub best_speed: f32,
    /// Degrees from level, negative is up.
    pub angle: f32,
    pub height: f32,
    pub best_height: f32,
    pub distance: f32,
    pub time: f32,
    pub fuel: f32,
    /// Extra fall while stalled and pointing up.
    pub crash: f32,
    /// Degrees per tick that holding a button turns Santa.
    pub control_power: f32,
    /// Where Santa's feet are on the screen, and the bottom left corner of the screen in the world.
    pub view: Vec2,
    pub world: Vec2,
    pub old_y: f32,
}

pub fn start_speed(level: i32) -> f32 {
    [80.0, 90.0, 100.0, 120.0, 140.0, 160.0, 180.0, 200.0, 220.0, 240.0, 260.0][level.clamp(0, 10) as usize]
}

/// How far right on the screen his speed puts Santa.
pub fn speed_offset(speed: f32) -> f32 {
    (speed / 5.0).clamp(0.0, 60.0)
}

impl Sim {
    pub fn new(save: &Save) -> Sim {
        let u = |i: usize| save.upgrade[i];
        let fuel_limit = if u(6) == 0 { 5.0 } else { 10.0 * u(6) as f32 };
        Sim {
            speed_limit: [90.0, 110.0, 130.0, 170.0, 230.0, 300.0][u(4) as usize],
            acceleration: [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0][u(2) as usize],
            air: [0.3, 0.28, 0.26, 0.24, 0.22, 0.2, 0.18, 0.16, 0.14, 0.12, 0.1][u(3) as usize],
            rocket_power: [0.0, 5.0, 6.0, 7.0, 8.0, 10.0][u(5) as usize],
            fuel_limit,
            basis: 0.3,
            gravity: 0.3,
            speed: 0.0,
            best_speed: 0.0,
            angle: -30.0,
            height: 0.0,
            best_height: 0.0,
            distance: 0.0,
            time: 0.0,
            fuel: if u(5) > 0 { fuel_limit } else { 0.0 },
            crash: 0.0,
            control_power: 0.0,
            view: vec2(120.0, 100.0),
            world: vec2(0.0, 0.0),
            old_y: 140.0,
        }
    }

    /// One step of `k` ticks. Returns how Santa hit the ground, if he did.
    pub fn fly(&mut self, k: f32, controls: Controls) -> Option<Landing> {
        let angle = self.angle.abs();
        let burning = controls.rocket && self.fuel > 0.0;

        self.speed -= self.air * k;
        self.best_speed = self.best_speed.max(self.speed);
        self.best_height = self.best_height.max(self.height);

        // diving gains speed, climbing loses it unless the rocket is burning
        let change = angle / 14.0 * self.basis;
        if self.angle >= 0.0 {
            self.speed = (self.speed as f64 + change as f64 * (self.acceleration as f64 + 2.5) * k as f64) as f32;
        } else if burning {
            self.speed += change * -2.0 * k;
        } else {
            self.speed = (self.speed as f64 - change as f64 * (5.0 - self.acceleration as f64) * k as f64) as f32;
        }

        // gravity weakens with speed, in five steps
        let rest = 300.0 - self.speed;
        let lift = match self.speed {
            s if s > 200.0 => -1.2,
            s if s > 100.0 => -1.35,
            s if s > 30.0 => -1.3,
            s if s > 10.0 => -1.4,
            _ => -1.8,
        };
        let drop = (rest as f64 + rest as f64 / lift) / 300.0;
        self.speed = self.speed.max(0.0);
        let gravity = (drop * self.gravity as f64) as f32;
        self.speed = self.speed.min(self.speed_limit);

        let step = self.speed / 1200.0 / 100.0;
        let vertical = (step as f64 * (angle as f64 * 1.1)) as f32;
        let horizontal = (step as f64 * ((90.0 - angle) as f64 * 1.1)) as f32;
        self.distance += horizontal * k;
        self.time = (self.time as f64 + 0.065 * k as f64) as f32;
        self.height += vertical * if self.angle >= 0.0 { -5.0 } else { 5.0 } * k;

        // stalled while pointing almost straight up: fall faster and faster
        if self.angle < -80.0 && self.speed <= 0.0 {
            self.crash = (self.crash + gravity / 60.0 * k).min(gravity);
        } else {
            self.crash = 0.0;
        }
        if burning && self.angle < 0.0 {
            self.height += gravity / if self.angle < -15.0 { -5.0 } else { -3.0 } * k;
        } else {
            self.height -= gravity * k;
            self.height -= self.crash * k;
        }

        if (self.height as f64) < -0.04 {
            self.height = -0.04;
        }
        (self.height < 0.0).then(|| match self.speed {
            s if s < 50.0 => Landing::Drop,
            _ if (-60.0..=60.0).contains(&self.angle) => Landing::Slide,
            _ => Landing::Crash,
        })
    }

    /// Santa moves between 100 and 200 on the screen; past that the world moves instead.
    pub fn follow(&mut self, k: f32, flying: bool) {
        let y = self.height * 100.0;
        let down = self.old_y - y;
        let view = self.view.y;
        if down < 0.0 {
            if view - down > 200.0 {
                self.view.y = 200.0;
                self.world.y -= down + (200.0 - view);
            } else {
                self.view.y = view - down;
            }
        } else if view - down < 100.0 {
            self.view.y = 100.0;
            self.world.y -= down - (view - 100.0);
            if self.world.y < 0.0 {
                // the bottom of the world: only Santa can go lower
                self.view.y += self.world.y;
                self.world.y = 0.0;
            }
        } else {
            self.view.y = view - down;
        }
        if flying {
            self.world.x += self.speed * 0.5 / 90.0 * (90.0 - self.angle.abs()) * k;
            self.view.x = speed_offset(self.speed) + 150.0;
        }
        self.old_y = y;
    }

    /// The longer a button is held, the faster Santa turns.
    pub fn steer(&mut self, k: f32, controls: Controls) {
        if controls.climb || controls.dive {
            let turn = self.control_power * k;
            self.angle = (self.angle + if controls.climb { -turn } else { turn }).clamp(-90.0, 90.0);
            self.control_power += match self.control_power {
                p if p < 2.0 => 1.0,
                p if p < 10.0 => 1.5,
                _ => 2.5,
            } * k;
        }
        if controls.rocket && self.fuel > 0.0 {
            self.fuel -= k;
            self.speed = (self.speed + self.rocket_power * k).min(self.speed_limit);
        }
    }
}
