//! Pictures and buttons of the scenes that aren't the flight: what cocos2d's layers, menus and actions did.
//!
//! The original moves these pictures once per timer tick, 10 or 20 times a second. Here a move, fade or change of size
//! takes the length of a tick, so the motion is continuous and ends where and when the original's does.
use crate::{
    frame::{Frame, HEIGHT, Name, Quad, Source, Vec2, WIDTH, vec2},
    input::{Input, Key, Pointer},
    ipa::Ipa,
};

#[derive(Clone, Copy, PartialEq)]
struct Look {
    pos: Vec2,
    scale: f32,
    opacity: f32,
}

struct Glide {
    from: Look,
    time: f32,
    length: f32,
}

struct Anim {
    images: &'static [&'static str],
    delay: f32,
    time: f32,
    repeat: bool,
}

struct Button {
    id: &'static str,
    selected: Name,
}

pub struct Node {
    pub tag: i32,
    z: i32,
    image: Name,
    look: Look,
    glide: Option<Glide>,
    anim: Option<Anim>,
    button: Option<Button>,
    /// Bounces: (length, height, jumps, time so far)
    jump: Option<(f32, f32, f32, f32)>,
    pub visible: bool,
}

impl Node {
    pub fn opacity(&mut self, of255: f32) -> &mut Node {
        self.look.opacity = of255 / 255.0;
        self
    }

    pub fn scale(&mut self, scale: f32) -> &mut Node {
        self.look.scale = scale;
        self
    }

    pub fn hidden(&mut self) -> &mut Node {
        self.visible = false;
        self
    }

    pub fn animate(&mut self, delay: f32, repeat: bool, images: &'static [&'static str]) -> &mut Node {
        self.anim = Some(Anim { images, delay, time: 0.0, repeat });
        self
    }

    pub fn jump(&mut self, length: f32, height: f32, jumps: f32) -> &mut Node {
        self.jump = Some((length, height, jumps, 0.0));
        self
    }

    /// Goes to its present place, over `length` seconds, from there.
    pub fn slide_from(&mut self, from: Vec2, length: f32) -> &mut Node {
        self.glide = Some(Glide { from: Look { pos: from, ..self.look }, time: 0.0, length });
        self
    }

    fn change(&mut self, length: f32, f: impl FnOnce(&mut Look)) {
        let from = self.shown();
        f(&mut self.look);
        self.glide = Some(Glide { from, time: 0.0, length });
    }

    fn shown(&self) -> Look {
        let Some(g) = &self.glide else {
            return self.look;
        };
        let t = (g.time / g.length).min(1.0);
        Look {
            pos: g.from.pos.lerp(self.look.pos, t),
            scale: g.from.scale + (self.look.scale - g.from.scale) * t,
            opacity: g.from.opacity + (self.look.opacity - g.from.opacity) * t,
        }
    }
}

#[derive(Default)]
pub struct Stage {
    nodes: Vec<Node>,
    /// Seconds per tick of the scene, the length of moves.
    pub tick: f32,
    /// Buttons below this z are out of reach, while a window is open over them.
    pub modal: i32,
    /// Moves the whole picture (the original's camera).
    pub shake: f32,
    pressed: Option<(u64, &'static str)>,
    focus: Option<&'static str>,
    /// What Enter does before the arrow keys have chosen a button.
    pub default: Option<&'static str>,
}

impl Stage {
    pub fn new(tick: f32) -> Stage {
        Stage { tick, modal: i32::MIN, ..Default::default() }
    }

    pub fn add(&mut self, image: impl Into<Name>, x: f32, y: f32, z: i32, tag: i32) -> &mut Node {
        self.nodes.push(Node {
            tag,
            z,
            image: image.into(),
            look: Look { pos: vec2(x, y), scale: 1.0, opacity: 1.0 },
            glide: None,
            anim: None,
            button: None,
            jump: None,
            visible: true,
        });
        self.nodes.last_mut().unwrap()
    }

    pub fn button(&mut self, id: &'static str, image: &'static str, selected: &'static str, x: f32, y: f32, z: i32, tag: i32) {
        self.add(image, x, y, z, tag).button = Some(Button { id, selected: selected.into() });
    }

    pub fn node(&mut self, tag: i32) -> Option<&mut Node> {
        self.nodes.iter_mut().find(|n| n.tag == tag)
    }

    pub fn remove(&mut self, tag: i32) {
        if let Some(i) = self.nodes.iter().position(|n| n.tag == tag) {
            self.nodes.remove(i);
        }
    }

    pub fn show(&mut self, tag: i32, visible: bool) {
        if let Some(n) = self.node(tag) {
            n.visible = visible;
        }
    }

    pub fn move_to(&mut self, tag: i32, x: f32, y: f32) {
        let tick = self.tick;
        if let Some(n) = self.node(tag) {
            n.change(tick, |l| l.pos = vec2(x, y));
        }
    }

    pub fn move_by(&mut self, tag: i32, dx: f32) {
        let tick = self.tick;
        if let Some(n) = self.node(tag) {
            n.change(tick, |l| l.pos.x += dx);
        }
    }

    pub fn grow_to(&mut self, tag: i32, x: f32, y: f32, scale: f32) {
        let tick = self.tick;
        if let Some(n) = self.node(tag) {
            n.change(tick, |l| (l.pos, l.scale) = (vec2(x, y), scale));
        }
    }

    pub fn fade_to(&mut self, tag: i32, of255: f32) {
        let tick = self.tick;
        if let Some(n) = self.node(tag) {
            n.change(tick, |l| l.opacity = of255 / 255.0);
        }
    }

    /// A number with its last digit at `x` and `step` between digits. `{}` in the file name stands for the digit.
    pub fn digits(&mut self, file: &str, value: i32, x: f32, step: f32, y: f32, z: i32) {
        let digits = value.max(0).to_string();
        let left = x - step * (digits.len() - 1) as f32;
        for (i, d) in digits.chars().enumerate() {
            self.add(file.replace("{}", &d.to_string()), left + step * i as f32, y, z, 0);
        }
    }

    /// An amount of money centred around x = 442, its sign first, all with the same tag.
    pub fn amount(&mut self, sign: &'static str, file: &str, amount: i32, y: f32, z: i32, tag: i32) {
        while self.node(tag).is_some() {
            self.remove(tag);
        }
        let digits = amount.clamp(0, 999_999).to_string();
        let x = 434.0 - 4.0 * (digits.len() - 1) as f32;
        self.add(sign, x, y, z, tag);
        for (i, d) in digits.chars().enumerate() {
            self.add(file.replace("{}", &d.to_string()), x + 8.0 * (i + 1) as f32, y, z, tag);
        }
    }

    /// Advances the pictures and returns the button that was used, if any.
    pub fn update(&mut self, dt: f32, input: &Input, ipa: &Ipa) -> Option<&'static str> {
        for n in &mut self.nodes {
            if let Some(g) = &mut n.glide {
                g.time += dt;
                if g.time >= g.length {
                    n.glide = None;
                }
            }
            if let Some(a) = &mut n.anim {
                a.time += dt;
            }
            if let Some(j) = &mut n.jump {
                j.3 += dt;
            }
        }
        for p in &input.pointers {
            match *p {
                Pointer::Down(id, pos) => {
                    self.focus = None;
                    self.pressed = self.button_at(pos, ipa).map(|b| (id, b));
                }
                Pointer::Move(..) => {}
                Pointer::Up(id, pos) => {
                    let pressed = self.pressed.take_if(|p| p.0 == id);
                    if let Some((_, button)) = pressed
                        && self.button_at(pos, ipa) == Some(button)
                    {
                        return Some(button);
                    }
                }
            }
        }
        for &key in &input.pressed {
            match key {
                Key::Confirm => {
                    let all: Vec<_> = self.reachable().map(|(id, _)| id).collect();
                    match self.focus.filter(|f| all.contains(f)) {
                        Some(f) => return Some(f),
                        None if self.default.is_some() && self.modal == i32::MIN => {
                            if let Some(d) = self.default.filter(|d| all.contains(d)) {
                                return Some(d);
                            }
                        }
                        None if all.len() == 1 => return Some(all[0]),
                        None => self.focus = all.first().copied(),
                    }
                }
                Key::Left => self.move_focus(vec2(-1.0, 0.0)),
                Key::Right => self.move_focus(vec2(1.0, 0.0)),
                Key::Up => self.move_focus(vec2(0.0, 1.0)),
                Key::Down => self.move_focus(vec2(0.0, -1.0)),
                _ => {}
            }
        }
        None
    }

    fn reachable(&self) -> impl Iterator<Item = (&'static str, Vec2)> {
        let buttons = self.nodes.iter().filter(|n| n.visible && n.z >= self.modal);
        buttons.filter_map(|n| Some((n.button.as_ref()?.id, n.look.pos)))
    }

    fn move_focus(&mut self, way: Vec2) {
        let Some((_, at)) = self.reachable().find(|b| Some(b.0) == self.focus) else {
            let first = self.reachable().next().map(|b| b.0);
            self.focus = first;
            return;
        };
        // the nearest one that way; being off to the side counts double
        let far = |p: Vec2| {
            let d = p - at;
            let (along, across) = (d.x * way.x + d.y * way.y, (d.x * way.y - d.y * way.x).abs());
            (along > 1.0).then_some(along + 2.0 * across)
        };
        let next = self.reachable().filter_map(|b| Some((b.0, far(b.1)?))).min_by(|a, b| a.1.total_cmp(&b.1));
        if let Some((id, _)) = next {
            self.focus = Some(id);
        }
    }

    fn button_at(&self, pos: Vec2, ipa: &Ipa) -> Option<&'static str> {
        let hit = self.nodes.iter().filter(|n| n.visible && n.z >= self.modal && n.button.is_some()).filter(|n| {
            let (w, h) = ipa.size(&n.image);
            let d = pos - n.look.pos;
            d.x.abs() <= w / 2.0 && d.y.abs() <= h / 2.0
        });
        hit.max_by_key(|n| n.z)?.button.as_ref().map(|b| b.id)
    }

    pub fn draw(&self, frame: &mut Frame) {
        frame.offset = vec2(self.shake, 0.0);
        let mut order: Vec<&Node> = self.nodes.iter().filter(|n| n.visible).collect();
        order.sort_by_key(|n| n.z);
        for n in order {
            let mut image = &n.image;
            let shown;
            if let Some(a) = &n.anim {
                let i = (a.time / a.delay) as usize;
                let i = if a.repeat { i % a.images.len() } else { i.min(a.images.len() - 1) };
                shown = Name::Borrowed(a.images[i]);
                image = &shown;
            }
            if let Some(b) = &n.button
                && (self.pressed.is_some_and(|p| p.1 == b.id) || self.focus == Some(b.id))
            {
                image = &b.selected;
            }
            if image == "common_none.png" {
                continue;
            }
            let look = n.shown();
            let mut center = look.pos;
            if let Some((length, height, jumps, time)) = n.jump {
                let t = (time / length).min(1.0);
                center.y += height * (t * jumps * std::f32::consts::PI).sin().abs();
            }
            let mut q = Quad::new(Source::Image(image.clone()), center);
            q.scale = look.scale;
            q.color[3] = look.opacity;
            // the plain colours that covered the original's screen cover a wider one too
            if look.scale == 10.0 {
                q.size = Some(vec2(frame.view.width().max(WIDTH) + 20.0, HEIGHT + 20.0));
                q.part = Some([2.0, 2.0, 60.0, 60.0]);
                q.scale = 1.0;
            }
            frame.quad(q);
        }
        frame.offset = Vec2::default();
    }
}
