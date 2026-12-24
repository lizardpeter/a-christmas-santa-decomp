//! The story before a new game, and the morning of every day. After Classes/OpeningScene.m and Classes/ReadyScene.m.
use super::{Ctx, Next, SLOW, Scene, Ticks};
use crate::{
    audio::{Music, Sfx},
    frame::{Frame, vec2},
    stage::Stage,
};

pub struct Opening {
    stage: Stage,
    ticks: Ticks,
    frame: i32,
}

impl Opening {
    pub fn new() -> Opening {
        let mut stage = Stage::new(SLOW);
        stage.add("scene_0_base.png", 240.0, 160.0, 0, 0);
        stage.add("opening_scene_0_effect.png", 343.0, 54.0, 0, 0).slide_from(vec2(343.0, 74.0), 3.0);
        Opening { stage, ticks: Ticks::new(SLOW), frame: 0 }
    }

    fn tick(&mut self) {
        let s = &mut self.stage;
        match self.frame {
            0..=19 => {}
            20 => {
                s.add("opening_scene_0_text_0.png", 240.0, 340.0, 1, 1000);
            }
            21 => s.move_to(1000, 240.0, 300.0),
            22 => s.move_to(1000, 240.0, 260.0),
            23 => s.move_to(1000, 240.0, 270.0),
            24 => {
                s.add("opening_scene_0_text_1.png", 0.0, 200.0, 1, 1001);
            }
            25 => s.move_to(1001, 100.0, 200.0),
            26 => s.move_to(1001, 260.0, 200.0),
            27 => s.move_to(1001, 240.0, 200.0),
            29 => {
                s.add("game_map_bg2.png", 240.0, 160.0, 2, 2000).scale(10.0).opacity(0.0);
                s.fade_to(2000, 50.0);
            }
            30 => s.fade_to(2000, 100.0),
            31 => s.fade_to(2000, 200.0),
            32 => s.fade_to(2000, 255.0),
            33 => {
                s.add("opening_scene_1_char.png", 60.0, 132.0, 3, 2001);
                s.add("opening_scene_1_text_1.png", 0.0, 280.0, 3, 2002);
            }
            34 => {
                s.move_to(2001, 160.0, 132.0);
                s.move_to(2002, 100.0, 280.0);
            }
            35 => {
                s.move_to(2001, 260.0, 132.0);
                s.move_to(2002, 200.0, 280.0);
            }
            36 => {
                s.move_to(2001, 300.0, 132.0);
                s.move_to(2002, 240.0, 280.0);
            }
            37 => {
                s.add("opening_scene_1_text_0.png", 240.0, 0.0, 3, 2003);
            }
            38 => s.move_to(2003, 240.0, 100.0),
            39 => s.move_to(2003, 240.0, 250.0),
            40 => s.move_to(2003, 240.0, 244.0),
            42 => {
                for tag in 2001..=2003 {
                    s.remove(tag);
                }
                s.add("opening_white.png", 240.0, 160.0, 3, 3000).scale(10.0);
            }
            43 => s.fade_to(3000, 200.0),
            44 => s.fade_to(3000, 100.0),
            45 => s.remove(3000),
            46 => {
                s.add("opening_scene_2_char.png", 500.0, 135.0, 3, 3001);
            }
            47 => s.move_to(3001, 420.0, 135.0),
            48 => s.move_to(3001, 320.0, 135.0),
            49 => s.move_to(3001, 330.0, 135.0),
            50 => {
                s.add("opening_scene_2_char_arm.png", 220.0, 120.0, 2, 3002);
            }
            51 => s.move_to(3002, 220.0, 100.0),
            52 => s.move_to(3002, 220.0, 120.0),
            53 => {
                let eye = &[
                    "santa_eye_and_ending_0.png",
                    "santa_eye_and_ending_1.png",
                    "santa_eye_and_ending_2.png",
                    "santa_eye_and_ending_3.png",
                    "common_none.png",
                ];
                s.add(eye[0], 338.0, 180.0, 3, 3003).animate(0.1, false, eye);
                s.add("opening_scene_2_text_0.png", 240.0, 280.0, 3, 3004);
            }
            _ => return, // waiting for a tap
        }
        self.frame += 1;
    }
}

impl Scene for Opening {
    fn update(&mut self, dt: f32, cx: &mut Ctx) -> Option<Next> {
        cx.audio.set_music(Some(Music::Menu));
        for _ in 0..self.ticks.pass(dt) {
            self.tick();
        }
        if cx.input.tapped() {
            match self.frame {
                28 | 41 => self.frame += 1,
                54 => {
                    cx.save.new_game();
                    cx.store();
                    return Some(Next::Ready);
                }
                _ => {}
            }
        }
        self.stage.update(dt, cx.input, cx.ipa);
        None
    }

    fn draw(&self, frame: &mut Frame, _cx: &Ctx) {
        frame.backdrop("scene_0_base.png");
        self.stage.draw(frame);
    }
}

pub struct Ready {
    stage: Stage,
    ticks: Ticks,
    frame: i32,
}

impl Ready {
    pub fn new() -> Ready {
        let mut stage = Stage::new(SLOW);
        stage.add("ready_house.png", 240.0, 160.0, 0, 0);
        stage.add("ready_face_0.png", 236.0, 158.0, 1, 1000);
        stage.add("ready_arm_0.png", 326.0, 79.0, 1, 1001);
        Ready { stage, ticks: Ticks::new(SLOW), frame: 0 }
    }
}

impl Scene for Ready {
    fn update(&mut self, dt: f32, cx: &mut Ctx) -> Option<Next> {
        for _ in 0..self.ticks.pass(dt) {
            self.frame += 1;
            if self.frame == 10 {
                cx.audio.play(Sfx::Ready);
                let s = &mut self.stage;
                s.remove(1000);
                s.remove(1001);
                s.add("ready_face_1.png", 236.0, 158.0, 1, 1000).animate(0.1, true, &["ready_face_1.png", "ready_face_2.png"]);
                s.add("ready_arm_1.png", 327.0, 167.0, 1, 1001);
                // the day, at most 99
                let day = cx.save.day.min(99);
                s.add(format!("results_num_{}.png", day / 10), 346.0, 186.0, 2, 0);
                s.add(format!("results_num_{}.png", day % 10), 358.0, 186.0, 2, 0);
            }
        }
        self.stage.update(dt, cx.input, cx.ipa);
        (self.frame >= 30 || (self.frame > 10 && cx.input.tapped())).then_some(Next::Flight)
    }

    fn draw(&self, frame: &mut Frame, _cx: &Ctx) {
        frame.backdrop("ready_house.png");
        self.stage.draw(frame);
    }
}
