//! The original used the system's Arial Rounded; Varela Round is a free font of the same style.
use fontdue::{Font, FontSettings, Metrics};
use std::sync::LazyLock;

static FONT: LazyLock<Font> = LazyLock::new(|| {
    Font::from_bytes(include_bytes!("../assets/VarelaRound-Regular.ttf").as_slice(), FontSettings::default())
        .expect("built-in font")
});

pub fn metrics(c: char, px: u32) -> Metrics {
    FONT.metrics(c, px as f32)
}

/// Width, height and coverage.
pub fn rasterize(c: char, px: u32) -> (u32, u32, Vec<u8>) {
    let (m, bits) = FONT.rasterize(c, px as f32);
    (m.width as u32, m.height as u32, bits)
}
