//! The shop between flights. After Classes/UpgradeScene.m.
use super::{Ctx, Next, Scene};
use crate::{
    audio::{Music, Sfx},
    frame::Frame,
    input::Key,
    save::{MAX_LEVEL, Save},
    stage::Stage,
};

const ROW: [f32; 7] = [249.0, 229.0, 202.0, 182.0, 137.0, 78.0, 46.0];
const LAUNCHER: &[i32] = &[20, 29, 64, 95, 316, 473, 1166, 1748, 6503, 9755];
const SANTA: &[i32] = &[10, 15, 32, 48, 158, 237, 583, 874, 77777, 99999];
/// Price of the next level, by levels already bought.
const COST: [&[i32]; 7] = [
    LAUNCHER,
    LAUNCHER,
    SANTA,
    SANTA,
    &[172, 557, 2762, 10199, 56905],
    &[147, 477, 2367, 8742, 48776],
    &[39, 59, 127, 191, 631, 947, 2331, 3497, 13007, 19510],
];
const SELECT: [&str; 7] = ["0", "1", "2", "3", "4", "5", "6"];
const FRAME: i32 = 1000;
const COMPLETE: i32 = 1100;
const NEXT: i32 = 2000;
const BOUGHT: i32 = 3000;
const BUY: i32 = 9000;

/// What the next level costs, or `None` when it can't be bought.
pub fn price(save: &Save, i: usize) -> Option<i32> {
    // fuel is for sale only once there is a rocket
    let sold = i != 6 || save.upgrade[5] > 0;
    COST[i].get(save.upgrade[i] as usize).copied().filter(|_| sold)
}

pub fn buy(save: &mut Save, i: usize) -> bool {
    match price(save, i) {
        Some(cost) if cost <= save.money => {
            save.money -= cost;
            save.upgrade[i] += 1;
            true
        }
        _ => false,
    }
}

pub struct Upgrade {
    stage: Stage,
    selected: Option<usize>,
}

impl Upgrade {
    pub fn new(cx: &mut Ctx) -> Upgrade {
        let mut s = Stage::new(0.1);
        s.default = Some("next");
        s.add("ready_house.png", 240.0, 160.0, 0, 0);
        s.add("upgrade_main2.png", 240.0, 168.0, 1, 0);
        s.add("upgrade_text_name.png", 126.0, 149.0, 5, 0);
        s.add("upgrade_money_cost_box.png", 409.0, 295.0, 5, 0);
        s.add("upgrade_money.png", 375.0, 304.0, 5, 0);
        s.add("upgrade_cost.png", 370.0, 287.0, 5, 0);
        for i in 0..7 {
            let (y, tag) = (ROW[i], i as i32);
            let (frame, input) = match i {
                4 => ("upgrade_select_glider.png", "upgrade_select_glider_input.png"),
                5 => ("upgrade_select_rocket.png", "upgrade_select_rocket_input.png"),
                _ => ("upgrade_select_chekbox.png", "upgrade_select_chekbox_input.png"),
            };
            let complete = ["launcher", "launcher", "santa", "santa", "glider_rocket", "glider_rocket", "energy"][i];
            s.add(frame, 240.0, y, 2, FRAME + tag).hidden();
            s.add(format!("upgrade_text_complete_{complete}.png"), 408.0, y + 1.0, 2, COMPLETE + tag).hidden();
            s.button(SELECT[i], input, input, 240.0, y, 5, 0);
            for level in 0..MAX_LEVEL[i] {
                let n = level + 1;
                let (x, none, next, bought) = match i {
                    4 => (
                        141 + 51 * level,
                        format!("upgrade_glider_none_{n}.png"),
                        format!("upgrade_glider_close_{n}.png"),
                        format!("upgrade_glider_open_{n}.png"),
                    ),
                    5 => (
                        168 + 46 * level,
                        format!("upgrade_rocket_none_{n}.png"),
                        format!("upgrade_rocket_close_{n}.png"),
                        format!("upgrade_rocket_open_{n}.png"),
                    ),
                    _ => (
                        219 + 16 * level,
                        "upgrade_check_none.png".to_string(),
                        "upgrade_check_now.png".to_string(),
                        format!("upgrade_check_complete_{}.png", ["g", "g", "r", "r", "", "", "y"][i]),
                    ),
                };
                s.add(none, x as f32, y, 5, 0);
                s.add(next, x as f32, y, 6, NEXT + 100 * tag + level).hidden();
                s.add(bought, x as f32, y, 6, BOUGHT + 100 * tag + level).hidden();
            }
        }
        s.button("next", "upgrade_next_n.png", "upgrade_next_o.png", 240.0, 18.0, 10, 0);
        s.button("menu", "upgrade_mainmenu_n2.png", "upgrade_mainmenu_o2.png", 36.0, 27.0, 10, 0);
        let mut scene = Upgrade { stage: s, selected: None };
        scene.show(cx.save);
        scene
    }

    /// Brings the pictures up to date.
    fn show(&mut self, save: &Save) {
        for i in 0..7 {
            let tag = i as i32;
            for level in 0..MAX_LEVEL[i] {
                self.stage.show(NEXT + 100 * tag + level, level == save.upgrade[i]);
                self.stage.show(BOUGHT + 100 * tag + level, level < save.upgrade[i]);
            }
            self.stage.show(COMPLETE + tag, save.upgrade[i] >= MAX_LEVEL[i]);
            self.stage.show(FRAME + tag, self.selected == Some(i));
        }
        let cost = self.selected.and_then(|i| price(save, i));
        self.stage.amount("upgrade_money_d.png", "upgrade_money_{}.png", save.money, 304.0, 8, 12000);
        self.stage.amount("upgrade_cost_d.png", "upgrade_cost_{}.png", cost.unwrap_or(0), 287.0, 8, 13000);
        self.stage.remove(BUY);
        if let (Some(i), Some(cost)) = (self.selected, cost)
            && cost <= save.money
        {
            self.stage.button("buy", "upgrade_upgrade_btn_n.png", "upgrade_upgrade_btn_o.png", 404.0, ROW[i], 10, BUY);
        }
    }

    fn buy(&mut self, cx: &mut Ctx) {
        let Some(i) = self.selected else { return };
        if buy(cx.save, i) {
            cx.audio.play(Sfx::Upgrade);
            cx.store();
            if cx.save.upgrade[i] >= MAX_LEVEL[i] {
                self.selected = None;
            }
        }
        self.show(cx.save);
    }
}

impl Scene for Upgrade {
    fn update(&mut self, dt: f32, cx: &mut Ctx) -> Option<Next> {
        cx.audio.set_music(Some(Music::Menu));
        // the keyboard walks through the rows that can still be bought; Enter buys, and without a row goes on
        let mut used = None;
        for key in &cx.input.pressed {
            match key {
                Key::Up | Key::Down => {
                    let rows: Vec<Option<usize>> =
                        (0..7).filter(|&i| price(cx.save, i).is_some()).map(Some).chain([None]).collect();
                    let at = rows.iter().position(|r| *r == self.selected).unwrap_or(rows.len() - 1);
                    let step = if *key == Key::Down { 1 } else { rows.len() - 1 };
                    self.selected = rows[(at + step) % rows.len()];
                    self.show(cx.save);
                }
                Key::Confirm => used = Some(if self.selected.is_some() { "buy" } else { "next" }),
                Key::Back => used = Some("menu"),
                _ => {}
            }
        }
        let pointers_only = crate::input::Input { pointers: cx.input.pointers.clone(), ..Default::default() };
        match used.or(self.stage.update(dt, &pointers_only, cx.ipa))? {
            "buy" => self.buy(cx),
            "next" => {
                cx.audio.play(Sfx::Button);
                return Some(Next::Ready);
            }
            "menu" => {
                cx.audio.play(Sfx::Button);
                return Some(Next::Menu);
            }
            row => {
                let i = SELECT.iter().position(|s| *s == row)?;
                if price(cx.save, i).is_some() {
                    self.selected = Some(i);
                    self.show(cx.save);
                }
            }
        }
        None
    }

    fn draw(&self, frame: &mut Frame, _cx: &Ctx) {
        frame.backdrop("ready_house.png");
        self.stage.draw(frame);
    }
}
