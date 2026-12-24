//! The flight: launching, flying, landing and the results. After Classes/GameLoopScene.mm.
//!
//! Movement is advanced every frame. What the original does in countable steps (pictures of an animation, the launch, the
//! trail of a landing) still happens once per tick, and things that such a step moves get there in the course of the tick.
use super::{Ctx, Next, Scene, digits};
use crate::{
    audio::{Music, Sfx},
    frame::{Align, Frame, HEIGHT, Name, Quad, Source, Vec2, vec2},
    input::{Key, Pointer},
    sim::{Controls, Landing, Sim, TICK, speed_offset, start_speed},
    stage::Stage,
};

#[derive(Clone, Copy, PartialEq, Debug)]
pub enum Mode {
    Launcher,
    /// Santa flies into the picture; the buttons follow.
    Entering,
    Flying,
    Landing(Landing),
    Results,
}

struct Cloud {
    pos: Vec2,
    speed: f32,
    image: &'static str,
}

struct Boom {
    pos: Vec2,
    angle: f32,
    /// 1 to 5
    image: i32,
}

struct Snow {
    pos: Vec2,
    image: &'static str,
}

/// Along the ramp, from the sled's start to its end.
const RAMP: Vec2 = vec2(0.819_56, 0.572_97);
const SLED_START: Vec2 = vec2(118.0, 91.0);

const WING: [Vec2; 6] =
    [vec2(-15.0, 6.0), vec2(-12.0, 34.0), vec2(-29.0, 45.0), vec2(-13.0, 28.0), vec2(-7.0, 32.0), vec2(-17.0, 36.0)];
const ROCKET: [Vec2; 5] = [vec2(-18.0, -14.0), vec2(-18.0, -12.0), vec2(-18.0, -12.0), vec2(-21.0, -14.0), vec2(-18.0, -16.0)];
const FUEL: [Vec2; 5] = [vec2(-20.0, -14.0), vec2(-20.0, -12.0), vec2(-20.0, -13.0), vec2(-20.0, -14.0), vec2(-18.0, -16.0)];
const FIRE: [Vec2; 3] = [vec2(-87.0, -15.0), vec2(-90.0, -13.0), vec2(-135.0, -14.0)];
const BOOM: [Vec2; 3] = [vec2(-76.0, -15.0), vec2(-86.0, -13.0), vec2(-99.0, -12.0)];
const SNOW: [&str; 6] = [
    "map_dorpsnow_effect_01.png",
    "map_dorpsnow_effect_02.png",
    "map_dorpsnow_effect_03.png",
    "map_dorpsnow_effect_04.png",
    "map_dorpsnow_effect_05.png",
    "map_dorpsnow_effect_06.png",
];
const SPECIAL: [&str; 5] = [
    "Landed right behind the launcher",
    "Waited 15 seconds to launch",
    "Hit the ground with the rocket burning at full speed",
    "Landed at 35 degrees at full speed",
    "Flew 777 far",
];

const LEFT: usize = 0;
const RIGHT: usize = 1;
const FIRE_BUTTON: usize = 2;

pub struct Flight {
    pub sim: Sim,
    pub mode: Mode,
    /// Part of the present tick that has passed, 0 to 1.
    phase: f32,
    clock: f32,
    stage: Stage,
    helping: bool,
    paused: bool,
    wait: f32,

    launcher_ticks: i32,
    sled: (Vec2, Vec2),
    sled_angle: f32,
    /// Santa's place during the launch: before and after the present tick.
    seat: (Vec2, Vec2),
    /// Picture of the launcher's fire and its effect.
    launcher_fire: Option<(&'static str, Option<&'static str>)>,
    launcher_smoke: Option<f32>,
    launcher_cloud: Option<f32>,

    entering: f32,
    rocket_level: usize,
    wing_level: usize,
    rocket_ticks: i32,
    rocket_sound: i32,
    fire: Option<i32>,
    fire_time: f32,
    flash: Option<i32>,
    booms: Vec<Boom>,
    clouds: Vec<Cloud>,
    /// How far the mountains have moved.
    mountains: f32,
    seed: u32,

    touches: Vec<(u64, Option<usize>)>,
    pressed: [bool; 3],

    landing_ticks: i32,
    /// Snow thrown up on impact, in the world.
    impact: Option<Snow>,
    spray: Option<Snow>,
    trail: Vec<Snow>,
    slides: (i32, i32),
    slide_speed: f32,
    slowdown: f32,
    skid: f32,
    shake: f32,

    result_ticks: i32,
    board: (f32, f32),
    money: i32,

    toast: Option<(String, f32)>,
    ending: bool,
}

fn attach(at: Vec2, offset: Vec2, angle: f32) -> Vec2 {
    at + offset.turned(angle)
}

fn cloud_image(n: u32) -> &'static str {
    ["map_cloud_1.png", "map_cloud_2.png", "map_cloud_3.png"][n as usize % 3]
}

impl Flight {
    pub fn new(cx: &mut Ctx) -> Flight {
        let mut stage = Stage::new(TICK);
        stage.default = Some("launch");
        stage.button("help", "upgrade_help_n.png", "upgrade_help_o.png", 452.0, 28.0, 10, 9001);
        // as many clouds for the visible width as the original has for its own
        let count = (70.0 * (cx.view.width() + 120.0) / 600.0) as usize;
        let mut clouds = Vec::new();
        for i in 0..count {
            clouds.push(Cloud {
                pos: vec2(
                    cx.rng.range(cx.view.left, cx.view.right + 120.0),
                    100.0 + cx.rng.range(0.0, if i < 3 { 300.0 } else { 9000.0 }),
                ),
                speed: 0.2 + 0.1 * cx.rng.below(8) as f32,
                image: cloud_image(cx.rng.next()),
            });
        }
        let mut flight = Flight {
            sim: Sim::new(cx.save),
            mode: Mode::Launcher,
            phase: 0.0,
            clock: 0.0,
            stage,
            helping: false,
            paused: false,
            wait: 0.0,
            launcher_ticks: 0,
            sled: (SLED_START, SLED_START),
            sled_angle: 0.0,
            seat: (vec2(120.0, 100.0), vec2(120.0, 100.0)),
            launcher_fire: None,
            launcher_smoke: None,
            launcher_cloud: None,
            entering: 0.0,
            rocket_level: cx.save.upgrade[5] as usize,
            wing_level: cx.save.upgrade[4] as usize,
            rocket_ticks: 0,
            rocket_sound: 0,
            fire: None,
            fire_time: 0.0,
            flash: None,
            booms: Vec::new(),
            clouds,
            mountains: 0.0,
            seed: cx.rng.next(),
            touches: Vec::new(),
            pressed: [false; 3],
            landing_ticks: 0,
            impact: None,
            spray: None,
            trail: Vec::new(),
            slides: (0, 0),
            slide_speed: 0.0,
            slowdown: 0.0,
            skid: 0.0,
            shake: 0.0,
            result_ticks: 0,
            board: (480.0, 480.0),
            money: 0,
            toast: None,
            ending: false,
        };
        if cx.save.day == 1 {
            flight.help(true);
        }
        flight
    }

    fn help(&mut self, open: bool) {
        self.helping = open;
        self.stage.remove(9002);
        if open {
            self.stage.button("close", "help_control.png", "help_control.png", 240.0, 160.0, 20, 9002);
        }
        self.stage.modal = if open { 20 } else { i32::MIN };
    }

    fn special(&mut self, number: i32, cx: &mut Ctx) {
        if cx.save.special == number {
            cx.save.special += 1;
            cx.store();
            self.toast = Some((format!("Special flight {number}: {}", SPECIAL[number as usize - 1]), 0.0));
        }
    }

    /// Size of the rocket's fire, 0 to 2.
    fn fire_size(&self) -> usize {
        self.rocket_level.clamp(1, 3) - 1
    }

    fn body(&self) -> Vec2 {
        let feet = match self.mode {
            Mode::Launcher => self.seat.0.lerp(self.seat.1, self.phase),
            _ => self.sim.view,
        };
        feet + vec2(0.0, 40.0)
    }

    /// Places of the buttons for left, right and the rocket.
    fn button(&self, i: usize, cx_right: f32) -> Vec2 {
        let t = match self.mode {
            Mode::Launcher => 0.0,
            Mode::Entering => self.entering / 40.0,
            _ => 1.0,
        };
        match i {
            LEFT => vec2(198.0, -160.0 + 200.0 * t),
            RIGHT => vec2(282.0, -160.0 + 200.0 * t),
            _ => vec2(630.0 - 200.0 * t + cx_right - 480.0, 90.0),
        }
    }

    fn controls(&mut self, cx: &mut Ctx) -> Controls {
        let places = [LEFT, RIGHT, FIRE_BUTTON].map(|i| self.button(i, cx.view.right));
        let has_rocket = self.rocket_level > 0;
        let button_at = |pos: Vec2| {
            (0..3).find(|&i| {
                let (w, h) = cx.ipa.size(if i == FIRE_BUTTON { "game_control_roket_n.png" } else { "game_control_left_n.png" });
                let d = pos - places[i];
                (i != FIRE_BUTTON || has_rocket) && d.x.abs() < w / 2.0 + 1.0 && d.y.abs() < h / 2.0 + 1.0
            })
        };
        for p in &cx.input.pointers {
            match *p {
                Pointer::Down(id, pos) => {
                    self.touches.retain(|t| t.0 != id);
                    self.touches.push((id, button_at(pos)));
                }
                // a finger can slide from one button to the next
                Pointer::Move(id, pos) => {
                    if let Some(t) = self.touches.iter_mut().find(|t| t.0 == id) {
                        t.1 = button_at(pos);
                    }
                }
                Pointer::Up(id, _) => self.touches.retain(|t| t.0 != id),
            }
        }
        let held = |key| cx.input.held(key);
        let touched = |i| self.touches.iter().any(|t| t.1 == Some(i));
        let pressed = [
            touched(LEFT) || held(Key::Left) || held(Key::Up),
            touched(RIGHT) || held(Key::Right) || held(Key::Down),
            has_rocket && (touched(FIRE_BUTTON) || held(Key::Rocket)),
        ];
        if (pressed[LEFT] && !self.pressed[LEFT]) || (pressed[RIGHT] && !self.pressed[RIGHT]) {
            self.sim.control_power = 0.0;
        }
        self.pressed = pressed;
        Controls { climb: pressed[LEFT], dive: pressed[RIGHT] && !pressed[LEFT], rocket: pressed[FIRE_BUTTON] }
    }

    fn move_sled(&mut self, distance: f32) {
        let to = self.sled.1;
        self.sled = (to, to + vec2(RAMP.x * distance, RAMP.y * distance));
    }

    /// One tick of the launch: `nLauncherFrames`.
    fn launcher_tick(&mut self, cx: &mut Ctx) {
        self.sled.0 = self.sled.1;
        self.seat.0 = self.seat.1;
        if self.launcher_ticks < 30 {
            self.launcher_ticks += 1;
        }
        match self.launcher_ticks {
            30 => {
                cx.audio.play(Sfx::LauncherFire);
                self.launcher_smoke = Some(self.clock);
                self.stage.button(
                    "launch",
                    "launcher_control_start_n.png",
                    "launcher_control_start_o.png",
                    240.0,
                    40.0,
                    10,
                    9000,
                );
            }
            32 => {
                self.move_sled(100.0);
                self.launcher_fire = Some(("launcher_fire_4.png", Some("launcher_fire_effect_1.png")));
                self.launcher_cloud = Some(self.clock);
            }
            33 => {
                self.move_sled(100.0);
                self.launcher_fire = Some(("launcher_fire_5.png", Some("launcher_fire_effect_2.png")));
            }
            34 => {
                self.move_sled(40.0);
                self.launcher_fire = Some(("launcher_fire_5.png", Some("launcher_fire_effect_3.png")));
            }
            35 => {
                self.move_sled(36.0);
                self.launcher_fire = Some(("launcher_fire_6.png", Some("launcher_fire_effect_4.png")));
            }
            36 => {
                self.launcher_fire = None;
                self.sled_angle = 5.0;
                self.sled.1 = self.sled.0 + vec2(-2.0, 4.0);
            }
            37 => {
                self.sled_angle = 6.0;
                self.sled.1 = self.sled.0 + vec2(-4.0, 2.0);
            }
            38 => {
                self.sled_angle = 0.0;
                // the sled was tilted out of its track for a moment
                self.sled.1 = self.sled.1 + vec2(6.0 - RAMP.x * 10.0, -6.0 - RAMP.y * 10.0);
            }
            39 => self.move_sled(-30.0),
            40 => self.move_sled(-60.0),
            41 => self.move_sled(-100.0),
            42 => {
                self.move_sled(-76.0);
                self.stage.remove(9000);
                self.stage.remove(9001);
            }
            43 => return self.enter(cx),
            _ => return,
        }
        // Santa sits in the sled until it brakes at the top; he doesn't
        let ahead = match self.launcher_ticks {
            32..=34 => vec2(2.0, 9.0),
            35 => vec2(62.0, 49.0),
            36 => vec2(102.0, 89.0),
            _ => {
                if (38..=41).contains(&self.launcher_ticks) {
                    self.stage.move_to(9000, 240.0, 40.0 - 15.0 * (self.launcher_ticks - 37) as f32);
                }
                self.launcher_ticks += 1;
                return;
            }
        };
        self.seat.1 = ahead + if self.launcher_ticks == 36 { self.sled.0 } else { self.sled.1 };
        self.launcher_ticks += 1;
    }

    /// Cut to the sky.
    fn enter(&mut self, cx: &Ctx) {
        let s = &mut self.sim;
        s.speed = start_speed(cx.save.upgrade[0]).min(s.speed_limit);
        s.height = (cx.save.upgrade[1] + 5) as f32;
        s.old_y = s.height * 100.0;
        s.angle = 0.0;
        s.world = vec2(0.0, (s.height * 100.0 - 200.0).max(0.0));
        s.view = vec2(950.0 + speed_offset(s.speed), 200.0);
        self.entering = 0.0;
        self.mode = Mode::Entering;
    }

    /// One tick of the rocket's pictures and sound.
    fn rocket_tick(&mut self, burning: bool, cx: &mut Ctx) {
        if burning {
            if self.rocket_sound <= 0 {
                cx.audio.play(Sfx::Rocket);
                self.rocket_sound = 7;
            } else {
                self.rocket_sound -= 1;
            }
            if self.rocket_ticks == 100 {
                self.rocket_ticks = 0;
            }
            let n = self.rocket_ticks;
            if n <= 4 {
                self.flash = (n < 4).then_some(n + 1);
                self.rocket_ticks += 1;
            }
            if n <= 2 {
                self.fire = Some(n + 1);
                self.fire_time = 0.0;
            }
            if n == 0 {
                let at = attach(self.body(), BOOM[self.fire_size()], self.sim.angle);
                self.booms.push(Boom { pos: at + self.sim.world, angle: self.sim.angle, image: 0 });
            }
        } else {
            self.rocket_sound = 0;
            self.flash = None;
            if self.rocket_ticks == 100 {
                self.fire = None;
                self.rocket_ticks = 0;
            } else if self.rocket_ticks > 0 {
                self.fire = Some(6);
                self.rocket_ticks = 100;
            }
        }
        for b in &mut self.booms {
            b.image += 1;
        }
        self.booms.retain(|b| b.image <= 5);
    }

    fn land(&mut self, landing: Landing, rocket: bool, cx: &mut Ctx) {
        let (speed, angle) = (self.sim.speed, self.sim.angle);
        let fast = speed > self.sim.speed_limit - 5.0;
        if rocket && fast {
            self.special(3, cx);
        }
        if fast && speed > 220.0 && angle > 34.0 && angle < 36.0 {
            self.special(4, cx);
        }
        if self.sim.distance < 2.0 {
            self.special(1, cx);
        }
        self.mode = Mode::Landing(landing);
        self.landing_ticks = 0;
        self.phase = 0.0;
        self.slides = (0, ((self.sim.speed / 20.0) as i32).min(10));
        self.slowdown = (self.sim.speed / 10.0).trunc();
        self.pressed = [false; 3];
        self.landing_tick(landing, cx);
    }

    fn landing_tick(&mut self, landing: Landing, cx: &mut Ctx) {
        let here = self.sim.view.x + self.sim.world.x;
        let snow = |y: f32, image| Some(Snow { pos: vec2(here, y), image });
        match self.landing_ticks {
            0 => {
                cx.audio.play(match landing {
                    Landing::Drop => Sfx::DropSlow,
                    Landing::Crash => Sfx::DropFast,
                    Landing::Slide => Sfx::DropSlide,
                });
                // the original means to shake harder above 100 too, but has cleared the speed when it asks
                self.shake = match landing {
                    Landing::Drop => 0.0,
                    Landing::Crash if self.sim.speed >= 100.0 => 10.0,
                    Landing::Crash => 6.0,
                    Landing::Slide => 2.0,
                };
                if landing != Landing::Slide {
                    self.sim.speed = 0.0;
                }
                self.impact = snow(40.0, "map_dorpsnow_01.png");
                self.spray = snow(60.0, SNOW[0]);
            }
            1 => {
                self.shake = 0.0;
                if landing != Landing::Slide {
                    self.impact = snow(40.0, "map_dorpsnow_02.png");
                }
                if let Some(s) = &mut self.spray {
                    s.image = SNOW[1];
                }
            }
            n @ 2..=5 => {
                if let Some(s) = &mut self.spray {
                    s.image = SNOW[n as usize];
                }
            }
            6 => {
                self.spray = None;
                if landing != Landing::Slide {
                    self.show_results();
                    return;
                }
            }
            _ => {}
        }
        self.landing_ticks += 1;
        if landing == Landing::Slide {
            self.slide_tick(cx);
        }
    }

    /// The trail of a slide: every tick he gets a bit further and pushes up another heap of snow.
    fn slide_tick(&mut self, cx: &mut Ctx) {
        let (now, count) = self.slides;
        if self.landing_ticks > 1 && now > 0 && self.trail.len() < now as usize {
            let last = now == count;
            let ahead = if last { vec2(40.0, 36.0) } else { vec2(30.0, 20.0 + cx.rng.below(10) as f32) };
            let image = if cx.rng.below(2) == 1 { "map_dorpsnow_slide_last_01.png" } else { "map_dorpsnow_slide_last_02.png" };
            self.trail.push(Snow { pos: vec2(self.sim.view.x + self.sim.world.x + ahead.x, ahead.y), image });
        }
        if now < count {
            let s = &mut self.sim;
            let mut slide = s.speed / 5.0;
            // a bonus for touching down between 25 and 45 degrees, best at 35
            if s.angle > 25.0 && s.angle < 45.0 && s.speed > 80.0 {
                slide += 25.0 - (s.angle - 35.0).abs();
            }
            self.slide_speed = slide;
            s.speed -= self.slowdown;
            self.skid += slide / 1200.0;
            self.slides.0 += 1;
        } else {
            self.slide_speed = 0.0;
            if self.landing_ticks >= 7 {
                self.sim.speed = 0.0;
                self.show_results();
            }
        }
    }

    fn show_results(&mut self) {
        self.mode = Mode::Results;
        self.result_ticks = 0;
    }

    fn result_tick(&mut self, cx: &mut Ctx) {
        self.board.0 = self.board.1;
        self.result_ticks += 1;
        match self.result_ticks {
            20 => cx.audio.play(Sfx::Results),
            n @ 21..=25 => self.board.1 -= [100.0, 100.0, 50.0, 40.0, 30.0][n as usize - 21],
            41 => {
                let s = &self.sim;
                self.money = reward(s.distance, s.best_height, s.time);
                let save = &mut *cx.save;
                save.best_speed = save.best_speed.max(s.best_speed);
                save.best_height = save.best_height.max(s.best_height);
                save.best_time = save.best_time.max(s.time);
                save.best_distance = save.best_distance.max(s.distance);
                save.best_skid = save.best_skid.max(self.skid);
                save.money = save.money.saturating_add(self.money);
                save.day = save.day.saturating_add(1);
                cx.store();
            }
            47 => {
                self.stage.default = None;
                self.stage.button("next", "upgrade_next_n.png", "upgrade_next_o.png", 240.0, 18.0, 10, 0);
            }
            _ => {}
        }
        self.result_ticks = self.result_ticks.min(48);
    }

    fn tick(&mut self, burning: bool, cx: &mut Ctx) {
        match self.mode {
            Mode::Launcher => self.launcher_tick(cx),
            Mode::Entering => {}
            Mode::Flying => {}
            Mode::Landing(l) => self.landing_tick(l, cx),
            Mode::Results => self.result_tick(cx),
        }
        self.rocket_tick(burning, cx);
    }
}

/// What a flight earns.
pub fn reward(distance: f32, best_height: f32, time: f32) -> i32 {
    let money = (distance * 4.0) as i32;
    let money = (money as f32 + best_height) as i32;
    ((money as f32 + time * 4.0) as i32).min(99_999)
}

impl Scene for Flight {
    fn update(&mut self, dt: f32, cx: &mut Ctx) -> Option<Next> {
        cx.audio.set_music((self.mode == Mode::Flying && !self.paused).then_some(Music::Flight));
        if cx.input.hit(Key::Back) {
            if self.helping {
                self.help(false);
            } else if self.paused {
                return Some(Next::Menu);
            } else {
                self.paused = true;
                return None;
            }
        }
        if cx.lost_focus && matches!(self.mode, Mode::Flying | Mode::Entering) {
            self.paused = true;
        }
        if self.paused {
            self.paused = !cx.input.tapped();
            self.touches.clear();
            return None;
        }

        self.clock += dt;
        self.fire_time += dt;
        if let Some(t) = &mut self.toast {
            t.1 += dt;
        }
        // a held rocket key must not press buttons before the flight or after it
        match self.stage.update(dt, cx.input, cx.ipa) {
            Some("help") if self.mode == Mode::Launcher => self.help(true),
            Some("close") => self.help(false),
            Some("launch") if !self.helping => {
                cx.audio.play(Sfx::LauncherRun);
                self.stage.remove(9000);
                let images = &["launcher_start_1.png", "launcher_start_2.png", "launcher_start_3.png"];
                self.stage.add(images[0], 240.0, 40.0, 10, 9000).animate(0.1, false, images);
                self.launcher_ticks = 32;
            }
            Some("next") => {
                cx.audio.play(Sfx::Button);
                return Some(Next::Mission);
            }
            _ => {}
        }

        let k = dt / TICK;
        let controls = self.controls(cx);
        let burning = self.mode == Mode::Flying && controls.rocket && self.sim.fuel > 0.0;
        match self.mode {
            Mode::Launcher => {
                if self.launcher_ticks <= 31 {
                    self.wait += dt;
                    if self.wait > 15.0 {
                        self.special(2, cx);
                    }
                }
            }
            Mode::Entering => {
                self.entering += k;
                self.sim.world.x += (self.sim.speed + 40.0) * 0.5 * k;
                self.sim.view.x = 950.0 + speed_offset(self.sim.speed) - 20.0 * self.entering.min(40.0);
                if self.entering >= 40.0 {
                    cx.audio.play(Sfx::Control);
                    self.mode = Mode::Flying;
                } else if self.entering - k <= 0.0 {
                    cx.audio.play(Sfx::Coming);
                }
            }
            Mode::Flying => {
                self.sim.steer(k, controls);
                let landing = self.sim.fly(k, controls);
                self.mountains += self.sim.speed * 0.125 * k;
                self.sim.follow(k, landing.is_none());
                if self.sim.distance >= 777.0 {
                    self.special(5, cx);
                    if !cx.save.ending {
                        self.ending = true;
                    }
                }
                if self.ending {
                    return Some(Next::Ending);
                }
                if let Some(landing) = landing {
                    self.land(landing, controls.rocket, cx);
                }
            }
            Mode::Landing(_) => {
                let dx = self.slide_speed * k;
                if self.sim.view.x + dx < 350.0 {
                    self.sim.view.x += dx;
                } else {
                    self.sim.world.x += dx;
                }
            }
            Mode::Results => {}
        }

        for c in &mut self.clouds {
            c.pos.x -= c.speed * k;
            if c.pos.x - self.sim.world.x < cx.view.left - 60.0 {
                c.pos = vec2(self.sim.world.x + cx.view.right + 120.0, 100.0 + cx.rng.range(0.0, 9000.0));
            }
        }

        self.phase += k;
        while self.phase >= 1.0 {
            self.phase -= 1.0;
            self.tick(burning, cx);
        }
        None
    }

    fn draw(&self, f: &mut Frame, cx: &Ctx) {
        self.draw_world(f, cx);
        self.draw_hud(f);
    }
}

impl Flight {
    fn draw_world(&self, f: &mut Frame, cx: &Ctx) {
        let (left, right) = (f.view.left - 12.0, f.view.right + 12.0);
        let world = self.sim.world;
        let height = self.sim.height;
        f.offset = vec2(self.shake, 0.0);

        // the sky: blue with a lighter band drifting by, darker with height, then stars
        let sky = |f: &mut Frame, name: &'static str, x: f32, w: f32, opacity: f32| {
            f.quad(Quad {
                size: Some(vec2(w, HEIGHT + 24.0)),
                part: Some([1.0, 1.0, 62.0, 62.0]),
                color: [1.0, 1.0, 1.0, opacity],
                ..Quad::new(Source::Image(name.into()), vec2(x, HEIGHT / 2.0))
            });
        };
        sky(f, "game_map_bg.png", (left + right) / 2.0, right - left, 1.0);
        let mut band = 800.0 - self.mountains * 8.0;
        band = (band - (left - 320.0)).rem_euclid(1120.0) + left - 320.0;
        while band - 320.0 < right {
            sky(f, "game_map_bg6.png", band, 640.0, 1.0);
            band += 1120.0;
        }
        let y = 60.0 - world.y;
        if y > -60.0 {
            let mut x = (140.0 - self.mountains - left).rem_euclid(285.0) + left - 285.0;
            while x < right + 143.0 {
                f.image("map_background2.png", vec2(x, y));
                x += 285.0;
            }
        }
        for c in &self.clouds {
            let p = c.pos - world;
            if p.y > -60.0 && p.y < HEIGHT + 60.0 && p.x < right + 80.0 {
                f.image(c.image, p);
            }
        }
        sky(f, "game_map_bg2.png", (left + right) / 2.0, right - left, ((height * 2.0 + 20.0) / 255.0).clamp(0.0, 1.0));
        let stars = ((height - 85.0) / 15.0).clamp(0.0, 1.0);
        if stars > 0.0 {
            let mut x = (240.0 - self.mountains * 0.2 - (left - 240.0)).rem_euclid(480.0) + left - 240.0;
            while x - 240.0 < right {
                f.quad(Quad {
                    color: [1.0, 1.0, 1.0, stars],
                    ..Quad::new(Source::Image("game_map_bg3.png".into()), vec2(x, 160.0))
                });
                x += 480.0;
            }
        }

        if world.y < 220.0 {
            // trees: half of them stand in front
            for front in [false, true] {
                let first = ((world.x + left - 60.0) / 40.0).floor() as i32;
                for i in first..first + ((right - left + 120.0) / 40.0) as i32 + 2 {
                    let mut r = crate::rng::Rng::new((i as i64 as u64).wrapping_mul(0x9E37_79B9_7F4A_7C15) ^ self.seed as u64);
                    let (_, kind, dx, layer) = (r.next(), r.below(3), r.below(20), r.below(2));
                    if (layer == 1) == front {
                        let image = ["map_tree_01.png", "map_tree_02.png", "map_tree_03.png"][kind as usize];
                        let h = cx.ipa.size(image).1;
                        f.image(image, vec2(40.0 * i as f32 + dx as f32, h / 2.0 + 20.0) - world);
                    }
                }
            }
        }
        if self.mode == Mode::Launcher {
            f.image("launcher_base.png", vec2(280.0, 160.0));
        }

        self.draw_santa(f);

        let ground = |f: &mut Frame| {
            if world.y < 60.0 {
                let mut x = (121.0 - world.x - left).rem_euclid(240.0) + left - 240.0;
                while x < right + 121.0 {
                    f.image("map_ground2.png", vec2(x, 18.0 - world.y));
                    x += 240.0;
                }
            }
        };
        for s in &self.trail {
            f.image(s.image, s.pos - world);
        }
        ground(f);
        if self.mode == Mode::Launcher {
            self.draw_launcher(f);
        }
        for s in self.impact.iter().chain(&self.spray) {
            f.image(s.image, vec2(s.pos.x - world.x, s.pos.y));
        }
        f.offset = Vec2::default();
    }

    fn draw_launcher(&self, f: &mut Frame) {
        let at = self.sled.0.lerp(self.sled.1, self.phase);
        f.turned("launcher_base_sled.png", at, self.sled_angle);
        let loop_of = |images: &[&'static str], delay: f32| images[(self.clock / delay) as usize % images.len()];
        // one pass through the pictures, then nothing
        let once = |since: Option<f32>, images: &[&'static str]| images.get(((self.clock - since?) / 0.08) as usize).copied();
        if let Some((fire, effect)) = self.launcher_fire {
            f.image(fire, at + vec2(-157.0, -90.0));
            if let Some(effect) = effect {
                f.image(effect, at + vec2(-104.0, -53.0));
            }
        } else if (30..=31).contains(&self.launcher_ticks) {
            let fire = ["launcher_fire_1.png", "launcher_fire_2.png", "launcher_fire_3.png", "launcher_fire_2.png"];
            f.image(loop_of(&fire, 0.08), at + vec2(-158.0, -91.0));
            let sweat = ["launcher_sweat_1.png", "launcher_sweat_2.png", "launcher_sweat_3.png", "launcher_sweat_4.png"];
            f.turned(loop_of(&sweat, 0.08), at + vec2(-50.0, 110.0), -30.0);
        }
        let smoke = [
            "launcher_smoke_1.png",
            "launcher_smoke_2.png",
            "launcher_smoke_3.png",
            "launcher_smoke_4.png",
            "launcher_smoke_5.png",
        ];
        if let Some(image) = once(self.launcher_smoke, &smoke) {
            f.image(image, SLED_START + vec2(-99.0, -43.0));
        }
        let cloud = [
            "launcher_cloud_1.png",
            "launcher_cloud_2.png",
            "launcher_cloud_3.png",
            "launcher_cloud_4.png",
            "launcher_cloud_5.png",
        ];
        if let Some(image) = once(self.launcher_cloud, &cloud) {
            f.image(image, SLED_START + vec2(RAMP.x * 100.0 - 125.0, RAMP.y * 100.0 - 70.0));
        }
    }

    fn draw_santa(&self, f: &mut Frame) {
        let at = self.body();
        let angle = self.sim.angle;
        let mut part = |image: Name, offset: Vec2| f.turned(image, attach(at, offset, angle), angle);
        let body = match self.mode {
            Mode::Launcher => "side_char_body.png",
            Mode::Entering | Mode::Flying => ["side_char_fly_1.png", "side_char_fly_2.png"][(self.clock / 0.1) as usize % 2],
            _ => ["side_char_body.png", "side_char_drop.png"][(self.clock / 0.4) as usize % 2],
        };
        part(body.into(), Vec2::default());
        let face = match (self.mode, self.launcher_ticks) {
            (Mode::Launcher, 30..=31) => ["face_fear_1.png", "face_fear_2.png"][(self.clock / 0.08) as usize % 2],
            (Mode::Launcher, 32..) | (Mode::Entering, _) => "face_worst.png",
            _ => "face_normal.png",
        };
        part(face.into(), vec2(25.0, 2.0));
        part(format!("side_char_{}_arm.png", self.wing_level).into(), WING[self.wing_level]);
        if self.rocket_level == 0 {
            return;
        }
        let n = self.rocket_level - 1;
        part(format!("side_char_{}_roket.png", n + 1).into(), ROCKET[n]);
        part(format!("side_char_{}_roket_energy.png", n + 1).into(), FUEL[n]);
        let empty = 29 - (self.sim.fuel / (self.sim.fuel_limit / 100.0) * 0.29) as i32;
        part(format!("side_char_roket_energy_{}.png", empty.clamp(0, 29)).into(), FUEL[n]);

        let size = self.fire_size();
        for b in &self.booms {
            f.turned(format!("fire_lev{}_cloud_{}.png", size + 1, b.image.max(1)), b.pos - self.sim.world, b.angle);
        }
        if let Some(n) = self.flash {
            f.quad(Quad {
                angle,
                color: [1.0, 1.0, 1.0, 150.0 / 255.0],
                ..Quad::new(Source::Image(format!("fire_lev1_effect_{n}.png").into()), attach(at, vec2(-55.0, -9.0), angle))
            });
        }
        if let Some(n) = self.fire {
            let n = if n == 3 { [3, 4, 5, 4][(self.fire_time / 0.1) as usize % 4] } else { n };
            f.turned(format!("fire_lev{}_{n}.png", size + 1), attach(at, FIRE[size], angle), angle);
        }
    }

    fn draw_hud(&self, f: &mut Frame) {
        let (left, right) = (f.view.left, f.view.right);
        const WHITE: [f32; 4] = [1.0; 4];
        const SHADOW: [f32; 4] = [0.3, 0.3, 0.3, 1.0];
        let shadowed = |f: &mut Frame, text: &str, at: Vec2, size: f32, align: Align| {
            f.text(text, at + vec2(1.5, -2.0), size, align, SHADOW);
            f.text(text, at, size, align, WHITE);
        };

        // the gauges slide in from the top
        let drop = match self.mode {
            Mode::Launcher => 200.0,
            Mode::Entering => 200.0 - 5.0 * self.entering,
            _ => 0.0,
        };
        let edge = right - 480.0;
        // the height gauge is a window onto a tall image
        let top = (400.0 - self.sim.height.max(0.0) * 4.0).clamp(0.0, 400.0);
        f.quad(Quad {
            part: Some([0.0, top, 26.0, 80.0]),
            ..Quad::new(Source::Image("gameui_height.png".into()), vec2(465.0 + edge, 280.0 + drop))
        });
        f.image("gameui_fly.png", vec2(388.0 + edge, 278.0 + drop));
        f.turned("gameui_speed.png", vec2(374.0 + edge, 314.0 + drop), self.sim.speed / -1.66);

        shadowed(f, &format!("Flight Duration : {:.1}", self.sim.time), vec2(left + 8.0, 302.0), 18.0, Align::Left);
        shadowed(f, &format!("Distance : {:.2}", self.sim.distance), vec2(left + 8.0, 283.0), 18.0, Align::Left);

        if matches!(self.mode, Mode::Entering | Mode::Flying) {
            let images = [
                ["game_control_left_n.png", "game_control_left_o.png"],
                ["game_control_right_n.png", "game_control_right_o.png"],
                ["game_control_roket_n.png", "game_control_roket_o.png"],
            ];
            for (i, [normal, lit]) in images.into_iter().enumerate() {
                if i != FIRE_BUTTON || self.rocket_level > 0 {
                    f.image(normal, self.button(i, right));
                    if self.pressed[i] && self.mode == Mode::Flying {
                        f.image(lit, self.button(i, right));
                    }
                }
            }
        }

        if self.mode == Mode::Results && self.result_ticks >= 20 {
            f.image("results_board.png", vec2(240.0, self.board.0 + (self.board.1 - self.board.0) * self.phase));
            let s = &self.sim;
            for (tick, file, value, y) in [
                (29, "distance_num_{}.png", s.distance, 194.0),
                (33, "altitude_num_{}.png", s.best_height * 100.0, 164.0),
                (37, "duration_num_{}.png", s.time, 136.0),
            ] {
                if self.result_ticks >= tick {
                    digits(f, file, (value as i32).min(99_999), 340.0, 11.0, y);
                }
            }
            if self.result_ticks >= 41 {
                let count = self.money.to_string().len() as f32;
                f.image("results_num_d.png", vec2(328.0 - 12.0 * (count - 1.0), 84.0));
                digits(f, "results_num_{}.png", self.money, 340.0, 12.0, 84.0);
            }
        }

        if self.helping {
            f.backdrop("help_control.png");
        }
        self.stage.draw(f);

        if let Some((text, time)) = &self.toast {
            let opacity = (time * 5.0).min(4.5 - time).clamp(0.0, 1.0);
            if opacity > 0.0 {
                f.solid(vec2(240.0, 250.0), vec2(440.0, 26.0), [0.1, 0.15, 0.3, 0.75 * opacity]);
                f.text(text, vec2(240.0, 245.5), 14.0, Align::Center, [1.0, 1.0, 1.0, opacity]);
            }
        }
        if self.paused {
            f.cover([0.0, 0.0, 0.0, 0.5]);
            shadowed(f, "Paused", vec2(240.0, 175.0), 36.0, Align::Center);
            shadowed(f, "Tap or press Enter to go on, Esc for the menu", vec2(240.0, 140.0), 16.0, Align::Center);
        }
    }
}
