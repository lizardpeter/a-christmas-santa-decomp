//! One running game: the present scene, the save, and the change from one scene to the next.
use crate::{
    audio::Audio,
    frame::{Frame, View, vec2},
    input::Input,
    ipa::Ipa,
    rng::Rng,
    save::{Save, Store},
    scenes::{Ctx, Next, Scene, create},
};
use std::rc::Rc;

/// Longest step of the simulation. A slower display takes several.
const MAX_STEP: f32 = 1.0 / 60.0;
const FADE: f32 = 0.18;

pub struct Game {
    ipa: Rc<Ipa>,
    pub save: Save,
    store: Store,
    pub audio: Audio,
    rng: Rng,
    scene: Option<Box<dyn Scene>>,
    now: Next,
    /// Where to, and the time since the change began. Halfway through, the screen is dark.
    change: Option<(Next, f32)>,
    dark: f32,
    view: View,
    lost_focus: bool,
}

impl Game {
    pub fn new(ipa: Rc<Ipa>, store: Store, seed: u64) -> Game {
        let audio = Audio::new(ipa.clone());
        Game {
            save: store.load(),
            ipa,
            store,
            audio,
            rng: Rng::new(seed),
            scene: None,
            now: Next::Menu,
            change: None,
            dark: 1.0,
            view: View::fit(480.0, 320.0),
            lost_focus: false,
        }
    }

    pub fn ipa(&self) -> &Ipa {
        &self.ipa
    }

    pub fn scene(&self) -> Next {
        self.now
    }

    /// For testing: straight to a scene.
    pub fn go(&mut self, next: Next) {
        self.now = next;
        self.scene = None;
        self.dark = 0.0;
    }

    pub fn lose_focus(&mut self) {
        self.lost_focus = true;
    }

    pub fn update(&mut self, dt: f32, input: &mut Input, view: View) {
        self.view = view;
        // a window that stood still, moved or minimised, doesn't make up for it
        let dt = dt.clamp(0.0, 0.1);
        let steps = (dt / MAX_STEP).ceil().max(1.0);
        for _ in 0..steps as u32 {
            self.step(dt / steps, input);
            input.end_update();
        }
        self.audio.music_on = self.save.music;
        self.audio.sound_on = self.save.sound;
    }

    fn step(&mut self, dt: f32, input: &Input) {
        if let Some((next, time)) = &mut self.change {
            *time += dt;
            self.dark = (*time / FADE).min(1.0);
            if *time >= FADE {
                self.now = *next;
                self.scene = None;
                self.change = None;
            }
        } else {
            self.dark = (self.dark - dt / FADE).max(0.0);
        }
        // while it gets dark the old scene goes on, but takes no more input
        let none = Input::default();
        let changing = self.change.is_some();
        let mut cx = Ctx {
            ipa: &self.ipa,
            save: &mut self.save,
            store: &self.store,
            audio: &mut self.audio,
            input: if changing { &none } else { input },
            rng: &mut self.rng,
            view: self.view,
            lost_focus: std::mem::take(&mut self.lost_focus),
        };
        let scene = match &mut self.scene {
            Some(s) => s,
            empty => empty.insert(create(self.now, &mut cx)),
        };
        if !changing && let Some(next) = scene.update(dt, &mut cx) {
            self.change = Some((next, 0.0));
        }
    }

    pub fn draw(&mut self) -> Frame {
        let mut frame = Frame::new(self.view);
        let none = Input::default();
        if let Some(scene) = &self.scene {
            let cx = Ctx {
                ipa: &self.ipa,
                save: &mut self.save,
                store: &self.store,
                audio: &mut self.audio,
                input: &none,
                rng: &mut self.rng,
                view: self.view,
                lost_focus: false,
            };
            scene.draw(&mut frame, &cx);
        }
        if self.dark > 0.0 {
            frame.offset = vec2(0.0, 0.0);
            frame.cover([0.0, 0.0, 0.0, self.dark]);
        }
        frame
    }
}
