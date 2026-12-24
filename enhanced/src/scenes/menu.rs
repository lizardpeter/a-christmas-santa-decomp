//! The main menu. After Classes/MainmenuScene.mm.
use super::{Ctx, Next, Scene, Ticks};
use crate::{
    audio::{Music, Sfx},
    frame::Frame,
    input::Key,
    sim::TICK,
    stage::Stage,
};

const SANTA: &[&str] = &["mainmenu_char_0.png", "mainmenu_char_1.png", "mainmenu_char_2.png"];

pub struct Menu {
    stage: Stage,
    ticks: Ticks,
    frame: i32,
    music: bool,
    popup: bool,
}

impl Menu {
    pub fn new() -> Menu {
        let mut stage = Stage::new(TICK);
        stage.add("mainmenu_background.png", 240.0, 160.0, 0, 0);
        stage.add("mainmenu_loding.png", 240.0, 160.0, 1, 1000);
        Menu { stage, ticks: Ticks::new(TICK), frame: 0, music: false, popup: false }
    }

    fn title(&mut self, y: f32, lit: bool) {
        self.stage.remove(1003);
        self.stage.add(if lit { "mainmenu_title_1.png" } else { "mainmenu_title_0.png" }, 240.0, y, 2, 1003);
    }

    /// Santa flies at the screen, hits the glass, and slides down.
    fn tick(&mut self, cx: &mut Ctx) {
        let s = &mut self.stage;
        match self.frame {
            0..=9 => s.fade_to(1000, 255.0 - self.frame as f32 * 25.0),
            10 => {
                s.remove(1000);
                s.add(SANTA[0], 240.0, 140.0, 1, 1001).scale(0.15).animate(0.1, true, SANTA);
            }
            11 => {
                cx.audio.play(Sfx::MenuSanta);
                s.grow_to(1001, 240.0, 180.0, 0.3);
            }
            12 => s.grow_to(1001, 240.0, 200.0, 0.4),
            13 => s.grow_to(1001, 240.0, 240.0, 0.5),
            14 => s.grow_to(1001, 240.0, 250.0, 0.6),
            15 => s.grow_to(1001, 240.0, 260.0, 0.7),
            16 => s.grow_to(1001, 240.0, 260.0, 0.8),
            17 => {
                cx.audio.play(Sfx::MenuCrash);
                s.remove(1001);
                s.add(SANTA[0], 240.0, 130.0, 1, 1001).scale(1.7);
                s.add("mainmenu_glass_effect.png", 240.0, 160.0, 1, 1002);
            }
            18 => s.shake = -10.0,
            19 => s.shake = 0.0,
            20 => s.shake = -5.0,
            21 => s.shake = 0.0,
            22 => self.title(290.0, false),
            23 => self.title(140.0, true),
            24 => {
                s.move_to(1001, 240.0, 80.0);
                self.title(230.0, false);
            }
            25 => {
                s.move_to(1001, 240.0, 30.0);
                self.title(200.0, true);
            }
            26 => {
                s.move_to(1001, 240.0, -20.0);
                s.fade_to(1002, 200.0);
                self.title(220.0, false);
            }
            27 => {
                s.move_to(1001, 240.0, -80.0);
                s.fade_to(1002, 160.0);
            }
            28 => {
                s.move_to(1001, 240.0, -150.0);
                s.fade_to(1002, 80.0);
            }
            29 => {
                s.remove(1001);
                s.remove(1002);
                self.music = true;
            }
            30 => {
                // the fourth button opened OpenFeint, which no longer exists
                s.button("new", "mainmenu_newgame_n.png", "mainmenu_newgame_o.png", 110.0, 90.0, 10, 9000);
                s.button("continue", "mainmenu_continue_n.png", "mainmenu_continue_o.png", 300.0, 90.0, 10, 9000);
                s.button("options", "mainmenu_option_n.png", "mainmenu_option_o.png", 240.0, 35.0, 10, 9000);
                s.default = Some(if cx.save.day == 1 { "new" } else { "continue" });
            }
            _ => return,
        }
        self.frame += 1;
    }

    fn switches(&mut self, cx: &Ctx) {
        for (tag, x, on) in [(6002, 204.0, cx.save.music), (6003, 364.0, cx.save.sound)] {
            self.stage.remove(tag);
            self.stage.add(if on { "option_on.png" } else { "option_off.png" }, x, 166.0, 21, tag);
        }
    }

    fn close(&mut self) {
        for tag in 5000..=6003 {
            while self.stage.node(tag).is_some() {
                self.stage.remove(tag);
            }
        }
        self.popup = false;
        self.stage.modal = i32::MIN;
    }

    fn open(&mut self) {
        self.popup = true;
        self.stage.modal = 20;
    }
}

impl Scene for Menu {
    fn update(&mut self, dt: f32, cx: &mut Ctx) -> Option<Next> {
        cx.audio.set_music(self.music.then_some(Music::Menu));
        // no need to watch the crash every time
        if (1..29).contains(&self.frame) && cx.input.tapped() {
            for tag in [1000, 1001, 1002] {
                self.stage.remove(tag);
            }
            self.stage.shake = 0.0;
            self.title(220.0, false);
            self.frame = 29;
            return None;
        }
        for _ in 0..self.ticks.pass(dt) {
            self.tick(cx);
        }
        let mut used = self.stage.update(dt, cx.input, cx.ipa);
        if self.popup && cx.input.hit(Key::Back) {
            used = Some("close");
        }
        if used.is_some() {
            cx.audio.play(Sfx::Button);
        }
        match used? {
            "new" if cx.save.day == 1 => return Some(Next::Opening),
            "new" => {
                self.stage.add("newgame_base.png", 240.0, 160.0, 20, 5000);
                self.stage.button("yes", "newgame_button_yes_n.png", "newgame_button_yes_o.png", 180.0, 110.0, 21, 5001);
                self.stage.button("close", "newgame_button_no_n.png", "newgame_button_no_o.png", 300.0, 110.0, 21, 5001);
                self.open();
            }
            "yes" => return Some(Next::Opening),
            "continue" => {
                return Some(if cx.save.day == 1 { Next::Opening } else { Next::Upgrade });
            }
            "options" => {
                self.stage.add("option_base.png", 240.0, 160.0, 20, 6000);
                self.switches(cx);
                self.stage.button("music", "option_button_bgm_n.png", "option_button_bgm_o.png", 124.0, 166.0, 21, 6001);
                self.stage.button("sound", "option_button_sfx_n.png", "option_button_sfx_o.png", 284.0, 166.0, 21, 6001);
                self.stage.button("close", "option_button_close_n.png", "option_button_close_o.png", 240.0, 110.0, 21, 6001);
                self.open();
            }
            "music" => {
                cx.save.music = !cx.save.music;
                self.switches(cx);
            }
            "sound" => {
                cx.save.sound = !cx.save.sound;
                self.switches(cx);
            }
            "close" => {
                self.close();
                cx.store();
            }
            _ => {}
        }
        None
    }

    fn draw(&self, frame: &mut Frame, _cx: &Ctx) {
        frame.backdrop("mainmenu_background.png");
        self.stage.draw(frame);
    }
}
