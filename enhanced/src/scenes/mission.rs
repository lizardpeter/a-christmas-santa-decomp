//! The mission board after a flight. After Classes/MissionScene.mm.
use super::{Ctx, Next, Scene, Ticks};
use crate::{
    audio::{Music, Sfx},
    frame::Frame,
    save::Save,
    sim::TICK,
    stage::Stage,
};

/// Goal of each mission by stage: distance, height, speed, flight time. A sixth stage is out of reach.
const GOAL: [[i32; 6]; 4] =
    [[7, 15, 55, 100, 300, 9999], [6, 10, 30, 50, 99, 999], [95, 115, 165, 225, 295, 999], [6, 15, 30, 70, 200, 9999]];
/// Rewards, also for the fifth mission: the special flights, whose goals the board keeps secret.
const MONEY: [[i32; 6]; 5] = [
    [141, 457, 2722, 11170, 74790, 0],
    [28, 91, 544, 2234, 14958, 0],
    [28, 91, 544, 2234, 14958, 0],
    [84, 274, 1633, 6702, 44874, 0],
    [28, 91, 544, 2234, 14958, 0],
];
const ROW: [f32; 5] = [231.0, 185.0, 139.0, 93.0, 47.0];
const STAMP: &[&str] = &["mission_complete_0.png", "mission_complete_1.png", "mission_complete_2.png", "mission_complete_3.png"];
const TEAR: &[&str] = &[
    "mission_complete_4.png",
    "mission_complete_5.png",
    "mission_complete_6.png",
    "mission_complete_7.png",
    "mission_complete_7.png",
    "mission_complete_7.png",
    "mission_complete_8.png",
    "mission_complete_9.png",
    "common_none.png",
];

pub struct Mission {
    stage: Stage,
    ticks: Ticks,
    frame: i32,
    done: [bool; 5],
    /// Reward that the purse doesn't show yet.
    left: i32,
}

/// Which missions the save has completed.
pub fn completed(save: &Save) -> [bool; 5] {
    let goal = |i: usize| GOAL[i][(save.mission[i] - 1) as usize] as f32;
    let done = [
        save.best_distance >= goal(0),
        save.best_height >= goal(1),
        save.best_speed >= goal(2),
        save.best_time >= goal(3),
        save.special > save.mission[4],
    ];
    std::array::from_fn(|i| done[i] && save.mission[i] <= 5)
}

/// Moves the completed missions on and returns the reward. It is part of the save at once, however soon the game is closed.
pub fn settle(save: &mut Save, done: [bool; 5]) -> i32 {
    let mut reward = 0;
    for i in (0..5).filter(|&i| done[i]) {
        reward += MONEY[i][(save.mission[i] - 1) as usize];
        save.mission[i] += 1;
    }
    save.money = save.money.saturating_add(reward);
    reward
}

impl Mission {
    pub fn new(cx: &mut Ctx) -> Mission {
        let mut stage = Stage::new(TICK);
        stage.add("ready_house.png", 240.0, 160.0, 0, 0);
        stage.add("upgrade_money_box.png", 408.0, 299.0, 10, 0);
        stage.add("upgrade_money.png", 375.0, 299.0, 10, 0);
        board(&mut stage, cx.save, 1);
        let icons = ["distance", "altitude", "speed", "duration", "hidden"];
        for (icon, y) in icons.iter().zip(ROW) {
            stage.add(format!("mission_icon_{icon}.png"), 76.0, y + 2.0, 6, 0);
        }
        let done = completed(cx.save);
        let left = settle(cx.save, done);
        cx.store();
        let mut scene = Mission { stage, ticks: Ticks::new(TICK), frame: 0, done, left };
        scene.purse(cx);
        scene
    }

    fn purse(&mut self, cx: &Ctx) {
        self.stage.amount("upgrade_money_d.png", "upgrade_money_{}.png", cx.save.money - self.left, 299.0, 10, 9000);
    }

    fn tick(&mut self, cx: &mut Ctx) {
        match self.frame {
            20 => {
                for i in (0..5).filter(|&i| self.done[i]) {
                    self.stage.add(STAMP[0], 240.0, ROW[i] + 2.0, 3, 1000 + i as i32).animate(0.1, false, STAMP);
                }
                if self.done.contains(&true) {
                    cx.audio.play(Sfx::MissionComplete);
                    cx.audio.play(Sfx::MissionUp);
                } else {
                    self.frame = 99;
                }
            }
            // count the reward into the purse, in steps that shrink with what is left
            21 if self.left > 0 => {
                self.left -= match self.left {
                    100_000.. => 100_000,
                    10_000.. => 10_000,
                    1000.. => 1000,
                    100.. => 100,
                    20.. => 10,
                    _ => 1,
                };
                self.purse(cx);
                return;
            }
            // tear the completed ones off and show a board with the new goals
            22 => {
                for i in (0..5).filter(|&i| self.done[i]) {
                    self.stage.remove(1000 + i as i32);
                    self.stage.add(TEAR[0], 240.0, ROW[i] + 2.0, 4, 1000 + i as i32).animate(0.15, false, TEAR);
                }
                board(&mut self.stage, cx.save, 3);
                self.frame = 99;
            }
            100 => self.stage.button("next", "upgrade_next_n.png", "upgrade_next_o.png", 240.0, 18.0, 10, 0),
            101.. => return,
            _ => {}
        }
        self.frame += 1;
    }
}

fn board(stage: &mut Stage, save: &Save, z: i32) {
    stage.add("mission_board.png", 240.0, 160.0, z, 0);
    stage.add("mission_text_name.png", 217.0, 139.0, z, 0);
    let files = ["distance_num_{}.png", "altitude_num_{}.png", "speed_num_{}.png", "duration_num_{}.png", "hidden_num_{}.png"];
    for i in 0..5 {
        let (y, step) = (ROW[i], save.mission[i]);
        stage.add(files[i].replace("{}", &step.to_string()), 133.0, y, z, 0);
        if i < 4 {
            let goal = GOAL[i][(step - 1) as usize] * if i == 1 { 100 } else { 1 };
            stage.digits(files[i], goal.min(9999), 285.0, 11.0, y, z);
        }
        stage.add("mission_icon_money.png", 390.0, y + 2.0, z + 5, 0);
        let money = MONEY[i][(step - 1) as usize];
        let digits = money.to_string().len();
        let left = [400.0, 396.0, 392.0, 388.0, 388.0, 384.0][digits - 1];
        stage.digits("upgrade_money_{}.png", money, left + 8.0 * (digits - 1) as f32, 8.0, y, z + 5);
    }
}

impl Scene for Mission {
    fn update(&mut self, dt: f32, cx: &mut Ctx) -> Option<Next> {
        cx.audio.set_music(Some(Music::Menu));
        for _ in 0..self.ticks.pass(dt) {
            self.tick(cx);
        }
        if self.stage.update(dt, cx.input, cx.ipa) == Some("next") {
            cx.audio.play(Sfx::Button);
            return Some(Next::Upgrade);
        }
        None
    }

    fn draw(&self, frame: &mut Frame, _cx: &Ctx) {
        frame.backdrop("ready_house.png");
        self.stage.draw(frame);
    }
}
