//! What one picture consists of. Coordinates are the original's: 480 by 320, origin at the bottom left. A wider window
//! shows more on both sides of that.
use std::borrow::Cow;

pub type Name = Cow<'static, str>;

pub const WIDTH: f32 = 480.0;
pub const HEIGHT: f32 = 320.0;

#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Vec2 {
    pub x: f32,
    pub y: f32,
}

pub const fn vec2(x: f32, y: f32) -> Vec2 {
    Vec2 { x, y }
}

impl std::ops::Add for Vec2 {
    type Output = Vec2;
    fn add(self, o: Vec2) -> Vec2 {
        vec2(self.x + o.x, self.y + o.y)
    }
}

impl std::ops::Sub for Vec2 {
    type Output = Vec2;
    fn sub(self, o: Vec2) -> Vec2 {
        vec2(self.x - o.x, self.y - o.y)
    }
}

impl Vec2 {
    pub fn lerp(self, to: Vec2, t: f32) -> Vec2 {
        vec2(self.x + (to.x - self.x) * t, self.y + (to.y - self.y) * t)
    }

    /// Turned clockwise.
    pub fn turned(self, degrees: f32) -> Vec2 {
        let (s, c) = degrees.to_radians().sin_cos();
        vec2(self.x * c + self.y * s, self.y * c - self.x * s)
    }
}

#[derive(Clone, Debug)]
pub enum Source {
    /// An image of the original.
    Image(Name),
    /// A letter, rasterised for a height in physical pixels.
    Glyph(char, u32),
    Solid,
}

#[derive(Clone, Debug)]
pub struct Quad {
    pub source: Source,
    pub center: Vec2,
    /// Size on the screen; `None` is the image's own.
    pub size: Option<Vec2>,
    /// Part of the image, in its pixels: left, top, width, height.
    pub part: Option<[f32; 4]>,
    /// Clockwise, in degrees.
    pub angle: f32,
    pub scale: f32,
    /// Multiplies the image, not premultiplied.
    pub color: [f32; 4],
}

impl Quad {
    pub fn new(source: Source, center: Vec2) -> Quad {
        Quad { source, center, size: None, part: None, angle: 0.0, scale: 1.0, color: [1.0; 4] }
    }
}

/// What the window shows.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct View {
    pub left: f32,
    pub right: f32,
    /// Physical pixels per unit.
    pub scale: f32,
}

impl View {
    /// Fits a window of this many pixels: at least 480 by 320, and wider up to about 21:9. The rest stays black.
    pub fn fit(w: f32, h: f32) -> View {
        let scale = (h / HEIGHT).min(w / WIDTH);
        let width = (w / scale).min(HEIGHT * 2.4);
        View { left: (WIDTH - width) / 2.0, right: (WIDTH + width) / 2.0, scale }
    }

    pub fn width(&self) -> f32 {
        self.right - self.left
    }

    /// From physical pixels, counted from the top left.
    pub fn to_game(&self, w: f32, h: f32, x: f32, y: f32) -> Vec2 {
        vec2((x - w / 2.0) / self.scale + WIDTH / 2.0, HEIGHT / 2.0 - (y - h / 2.0) / self.scale)
    }
}

#[derive(Clone, Copy, PartialEq)]
pub enum Align {
    Left,
    Center,
}

pub struct Frame {
    pub view: View,
    /// Moves everything drawn after it is set.
    pub offset: Vec2,
    pub quads: Vec<Quad>,
}

impl Frame {
    pub fn new(view: View) -> Frame {
        Frame { view, offset: Vec2::default(), quads: Vec::new() }
    }

    pub fn quad(&mut self, mut q: Quad) {
        q.center = q.center + self.offset;
        self.quads.push(q);
    }

    pub fn image(&mut self, name: impl Into<Name>, center: Vec2) {
        self.quad(Quad::new(Source::Image(name.into()), center));
    }

    pub fn turned(&mut self, name: impl Into<Name>, center: Vec2, angle: f32) {
        self.quad(Quad { angle, ..Quad::new(Source::Image(name.into()), center) });
    }

    pub fn solid(&mut self, center: Vec2, size: Vec2, color: [f32; 4]) {
        self.quad(Quad { size: Some(size), color, ..Quad::new(Source::Solid, center) });
    }

    /// Covers the whole view, whatever the offset.
    pub fn cover(&mut self, color: [f32; 4]) {
        let size = vec2(self.view.width() + 2.0, HEIGHT + 2.0);
        self.quads.push(Quad { size: Some(size), color, ..Quad::new(Source::Solid, vec2(WIDTH / 2.0, HEIGHT / 2.0)) });
    }

    /// A 480 by 320 picture behind a scene. In a wider window its sides are a larger, darker copy.
    pub fn backdrop(&mut self, name: &'static str) {
        if self.view.width() > WIDTH + 1.0 {
            let scale = self.view.width() / WIDTH;
            let q = Quad { scale, color: [0.45, 0.45, 0.5, 1.0], ..Quad::new(Source::Image(name.into()), vec2(240.0, 160.0)) };
            self.quads.push(q);
        }
    }

    /// One line of text; `y` is the baseline.
    pub fn text(&mut self, text: &str, at: Vec2, size: f32, align: Align, color: [f32; 4]) {
        let px = (size * self.view.scale).round().clamp(4.0, 400.0) as u32;
        let to_units = size / px as f32;
        let width: f32 = text.chars().map(|c| crate::font::metrics(c, px).advance_width).sum::<f32>() * to_units;
        let mut x = at.x - if align == Align::Center { width / 2.0 } else { 0.0 };
        for c in text.chars() {
            let m = crate::font::metrics(c, px);
            if m.width > 0 {
                let (w, h) = (m.width as f32 * to_units, m.height as f32 * to_units);
                let center = vec2(x + m.xmin as f32 * to_units + w / 2.0, at.y + m.ymin as f32 * to_units + h / 2.0);
                self.quad(Quad { size: Some(vec2(w, h)), color, ..Quad::new(Source::Glyph(c, px), center) });
            }
            x += m.advance_width * to_units;
        }
    }
}
