//! The ending, good or bad by the number of days it took. After Classes/EndingScene.mm.
use super::{Ctx, Next, SLOW, Scene, Ticks};
use crate::{
    audio::{Music, Sfx},
    frame::Frame,
    stage::Stage,
};

const SANTA: (f32, f32) = (220.0, 160.0);
const FIRE: &[&str] = &["fire_lev3_3.png", "fire_lev3_4.png", "fire_lev3_5.png", "fire_lev3_4.png"];
const COUNT: [&str; 6] = [
    "goodend_text_n_1.png",
    "goodend_text_n_2.png",
    "goodend_text_n_3.png",
    "goodend_text_n_4.png",
    "goodend_text_n_5.png",
    "goodend_text_n_6.png",
];

pub struct Ending {
    stage: Stage,
    ticks: Ticks,
    frame: i32,
    delay: i32,
    good: bool,
}

impl Ending {
    pub fn new(cx: &mut Ctx) -> Ending {
        let mut s = Stage::new(SLOW);
        s.add("game_map_bg.png", 240.0, 160.0, 0, 0).scale(10.0);
        s.add("opening_white.png", 240.0, 160.0, 2, 1000).scale(10.0);
        for _ in 0..5 {
            let cloud = format!("map_cloud_{}.png", cx.rng.below(3) + 1);
            s.add(cloud, cx.rng.below(480) as f32, cx.rng.below(320) as f32, 1, 0);
        }
        // Santa as last equipped
        let (x, y) = SANTA;
        let (wings, rocket) = (cx.save.upgrade[4] as usize, cx.save.upgrade[5] as usize);
        s.add("side_char_body.png", x, y, 1, 1001);
        s.add("face_normal.png", x + 25.0, y - 2.0, 1, 1002);
        let (dx, dy) = [(-15.0, 6.0), (-12.0, 34.0), (-29.0, 45.0), (-13.0, 28.0), (-7.0, 32.0), (-17.0, 36.0)][wings];
        s.add(format!("side_char_{wings}_arm.png"), x + dx, y + dy, 1, 1003);
        if rocket > 0 {
            let (dx, dy) = [(-18.0, -14.0), (-18.0, -12.0), (-18.0, -12.0), (-21.0, -14.0), (-18.0, -16.0)][rocket - 1];
            s.add(format!("side_char_{rocket}_roket.png"), x + dx, y + dy, 1, 1004);
            s.add(FIRE[0], x - 135.0, y - 14.0, 1, 1005).animate(0.1, true, FIRE);
        }
        cx.save.best_days = cx.save.best_days.min(cx.save.day);
        cx.save.ending = true;
        cx.save.day += 1;
        cx.store();
        // counted with this flight's day
        let good = cx.save.day < 46;
        Ending { stage: s, ticks: Ticks::new(SLOW), frame: 0, delay: 0, good }
    }

    fn face(&mut self, image: &'static str) {
        self.stage.remove(1002);
        self.stage.add(image, SANTA.0 + 25.0, SANTA.1 - 2.0, 1, 1002);
    }

    fn picture(&mut self, tag: i32, image: &'static str, x: f32, y: f32) {
        self.stage.remove(tag);
        self.stage.add(image, x, y, 3, tag);
    }

    /// True once `ticks` have passed since the picture before.
    fn waited(&mut self, ticks: i32) -> bool {
        self.delay += 1;
        self.delay > ticks
    }

    fn shift(&mut self, tags: std::ops::RangeInclusive<i32>, dx: f32) {
        for tag in tags {
            self.stage.move_by(tag, dx);
        }
    }

    fn tick(&mut self, cx: &mut Ctx) {
        match self.frame {
            1 => self.stage.fade_to(1000, 200.0),
            2 => self.stage.fade_to(1000, 100.0),
            3 => self.stage.remove(1000),
            4 => {
                self.stage.add("ending_text_0.png", 480.0, 280.0, 2, 2000);
                self.face("ending_face_1.png");
            }
            5 => {
                self.stage.move_to(2000, 280.0, 280.0);
                self.face("ending_face_2.png");
            }
            6 => {
                self.stage.move_to(2000, 120.0, 280.0);
                self.face("face_normal.png");
            }
            7 => self.stage.move_to(2000, 130.0, 280.0),
            8 => {
                self.stage.add("ending_text_1.png", 480.0, 280.0, 2, 2001);
                self.face("ending_face_1.png");
            }
            9 => {
                self.stage.move_to(2001, 320.0, 280.0);
                self.face("ending_face_2.png");
            }
            10 => {
                self.stage.move_to(2001, 330.0, 280.0);
                self.face("face_normal.png");
                self.delay = 0;
            }
            11 => {
                if !self.waited(16) {
                    return;
                }
                cx.audio.play(Sfx::Rocket);
                self.shift(1001..=1005, -5.0);
            }
            12 => self.shift(1001..=1005, -10.0),
            13 => {
                self.shift(2000..=2001, -100.0);
                self.shift(1001..=1005, 100.0);
            }
            14 => {
                self.shift(2000..=2001, -100.0);
                self.shift(1001..=1005, 200.0);
            }
            15 => {
                for tag in (1001..=1005).chain(2000..=2001) {
                    self.stage.remove(tag);
                }
            }
            16 => {
                self.stage.add("game_map_bg2.png", 240.0, 160.0, 3, 3000).scale(10.0).opacity(0.0);
                self.stage.fade_to(3000, 50.0);
            }
            17 => self.stage.fade_to(3000, 100.0),
            18 => self.stage.fade_to(3000, 200.0),
            19 => self.stage.fade_to(3000, 255.0),
            20 if self.good => {
                self.stage.add("goodend_tree.png", 140.0, 130.0, 3, 0);
            }
            20 => {
                self.stage.add("badend_tree.png", 140.0, 118.0, 3, 0);
            }
            21 => {
                self.stage.add("goodend_char_1.png", 440.0, 106.0, 3, 3001);
            }
            // Santa hops in
            n @ 22..=26 => self.stage.move_to(3001, 440.0 - 20.0 * (n - 21) as f32, if n % 2 == 0 { 126.0 } else { 106.0 }),
            27 => {
                self.stage.move_to(3001, 320.0, 106.0);
                self.frame = if self.good { 100 } else { 200 };
                return;
            }
            100 => self.picture(3001, "goodend_char_2_0.png", 320.0, 106.0),
            101 | 107 => {
                self.picture(3002, if self.frame == 101 { "goodend_text_0.png" } else { "goodend_text_1.png" }, 240.0, 270.0);
                self.delay = 0;
            }
            102 | 108 => {
                if !self.waited(16) {
                    return;
                }
            }
            103 | 109 => self.stage.fade_to(3002, 200.0),
            104 | 110 => self.stage.fade_to(3002, 160.0),
            105 | 111 => self.stage.fade_to(3002, 80.0),
            106 | 112 | 119 => self.stage.remove(3002),
            n @ 113..=118 => self.picture(3002, COUNT[n as usize - 113], 240.0, 270.0),
            120 => {
                self.picture(3002, "goodend_text_2.png", 240.0, 270.0);
                self.picture(3001, "goodend_char_3_body.png", 315.0, 99.0);
                self.stage.add("goodend_char_3_face.png", 318.0, 144.0, 3, 0).jump(0.8, -4.0, 4.0);
                let arm = &[
                    "goodend_char_3_arm_0.png",
                    "goodend_char_3_arm_1.png",
                    "goodend_char_3_arm_2.png",
                    "goodend_char_3_arm_1.png",
                ];
                self.stage.add(arm[0], 382.0, 184.0, 3, 0).animate(0.1, true, arm);
                self.frame = 1000;
                return;
            }
            200 => {
                self.picture(3001, "badend_char_0_0.png", 320.0, 106.0);
                self.picture(4000, "badend_text_0.png", 240.0, 270.0);
            }
            201 => {
                self.picture(3001, "badend_char_0_1.png", 320.0, 106.0);
                self.delay = 0;
            }
            202 => {
                if !self.waited(10) {
                    return;
                }
            }
            203 | 210 => self.stage.fade_to(4000, 200.0),
            204 | 211 => self.stage.fade_to(4000, 160.0),
            205 | 212 => self.stage.fade_to(4000, 80.0),
            206 | 217 => self.stage.remove(4000),
            207 => {
                self.picture(4000, "badend_text_1.png", 240.0, 270.0);
                let images = &["badend_char_0_1.png", "badend_char_0_2.png"];
                self.stage.remove(3001);
                self.stage.add(images[0], 320.0, 106.0, 3, 3001).animate(0.1, true, images);
                self.delay = 0;
            }
            208 => {
                if !self.waited(20) {
                    return;
                }
            }
            209 => {}
            213 => {
                self.stage.remove(4000);
                self.picture(3001, "goodend_char_2_0.png", 320.0, 106.0);
            }
            214 => {
                self.stage.remove(3001);
                self.stage.add("badend_char_1_1.png", 320.0, 84.0, 4, 3001);
                self.stage.add("badend_char_1_0.png", 316.0, 150.0, 3, 5001);
                self.stage.add("badend_char_1_2.png", 316.0, 122.0, 5, 5002);
            }
            215 => {
                self.picture(4000, "badend_text_2.png", 240.0, 270.0);
                self.delay = 0;
            }
            216 => {
                if !self.waited(20) {
                    // Santa trembles
                    let down = if self.delay % 2 == 1 { 2.0 } else { 0.0 };
                    self.stage.move_to(5001, 320.0, 150.0 - down);
                    self.stage.move_to(5002, 316.0, 122.0 - down);
                    return;
                }
            }
            218 => {
                self.stage.add("badend_text_3.png", 240.0, 296.0, 3, 0);
                self.delay = 0;
            }
            219 | 220 => {
                if !self.waited(10) {
                    return;
                }
                let (image, y) = if self.frame == 219 { ("badend_text_4.png", 270.0) } else { ("badend_text_5.png", 236.0) };
                self.stage.add(image, 240.0, y, 3, 0);
                self.delay = 0;
            }
            221 => {
                self.frame = 1000;
                return;
            }
            1000 => return, // over, waiting for a tap
            _ => {}
        }
        self.frame += 1;
    }
}

impl Scene for Ending {
    fn update(&mut self, dt: f32, cx: &mut Ctx) -> Option<Next> {
        cx.audio.set_music(Some(Music::Ending));
        for _ in 0..self.ticks.pass(dt) {
            self.tick(cx);
        }
        self.stage.update(dt, cx.input, cx.ipa);
        (self.frame == 1000 && cx.input.tapped()).then_some(Next::Menu)
    }

    fn draw(&self, frame: &mut Frame, _cx: &Ctx) {
        self.stage.draw(frame);
    }
}
