//! Progress and options, kept as text: next to the executable on a computer, in the browser's storage on the web.
use std::collections::HashMap;

/// Upgrade order: launch power, launch height, dive, air resistance, wings, rocket, fuel.
pub const MAX_LEVEL: [i32; 7] = [10, 10, 10, 10, 5, 5, 10];

#[derive(Clone, Debug, PartialEq)]
pub struct Save {
    pub money: i32,
    pub day: i32,
    pub ending: bool,
    /// Stage of each mission, from 1.
    pub mission: [i32; 5],
    pub upgrade: [i32; 7],
    pub best_speed: f32,
    pub best_time: f32,
    pub best_distance: f32,
    pub best_height: f32,
    pub best_skid: f32,
    /// Fewest days to the ending.
    pub best_days: i32,
    /// The next special flight to do, from 1; the fifth mission counts these.
    pub special: i32,
    pub music: bool,
    pub sound: bool,
}

impl Default for Save {
    fn default() -> Save {
        Save {
            money: 0,
            day: 1,
            ending: false,
            mission: [1; 5],
            upgrade: [0; 7],
            best_speed: 0.0,
            best_time: 0.0,
            best_distance: 0.0,
            best_height: 0.0,
            best_skid: 0.0,
            best_days: 99,
            special: 1,
            music: true,
            sound: true,
        }
    }
}

const HEADER: &str = "A Christmas Santa save 1";

impl Save {
    /// Starts over. The options and the record for the fewest days stay.
    pub fn new_game(&mut self) {
        *self = Save { best_days: self.best_days, music: self.music, sound: self.sound, ..Save::default() };
    }

    pub fn to_text(&self) -> String {
        let list = |v: &[i32]| v.iter().map(i32::to_string).collect::<Vec<_>>().join(" ");
        format!(
            "{HEADER}\nmoney {}\nday {}\nending {}\nmission {}\nupgrade {}\nbest_speed {}\nbest_time {}\nbest_distance {}\n\
             best_height {}\nbest_skid {}\nbest_days {}\nspecial {}\nmusic {}\nsound {}\nend\n",
            self.money,
            self.day,
            self.ending as i32,
            list(&self.mission),
            list(&self.upgrade),
            self.best_speed,
            self.best_time,
            self.best_distance,
            self.best_height,
            self.best_skid,
            self.best_days,
            self.special,
            self.music as i32,
            self.sound as i32
        )
    }

    /// `None` unless every value is there and in range, so a damaged file never leaves a half-loaded game.
    pub fn from_text(text: &str) -> Option<Save> {
        let mut lines = text.lines();
        if lines.next()? != HEADER || !text.trim_end().ends_with("\nend") {
            return None;
        }
        let map: HashMap<&str, &str> = lines.filter_map(|l| l.split_once(' ')).collect();
        let int = |k: &str, lo: i32, hi: i32| map.get(k)?.parse().ok().filter(|v| (lo..=hi).contains(v));
        let num = |k: &str| map.get(k)?.parse::<f32>().ok().filter(|v| v.is_finite() && *v >= 0.0);
        fn list<const N: usize>(s: Option<&&str>) -> Option<[i32; N]> {
            s?.split(' ').map(|v| v.parse().ok()).collect::<Option<Vec<i32>>>()?.try_into().ok()
        }
        let mission: [i32; 5] = list(map.get("mission"))?;
        let upgrade: [i32; 7] = list(map.get("upgrade"))?;
        if mission.iter().any(|m| !(1..=6).contains(m)) || upgrade.iter().zip(MAX_LEVEL).any(|(u, max)| !(0..=max).contains(u)) {
            return None;
        }
        Some(Save {
            money: int("money", 0, i32::MAX)?,
            day: int("day", 1, i32::MAX)?,
            ending: int("ending", 0, 1)? == 1,
            mission,
            upgrade,
            best_speed: num("best_speed")?,
            best_time: num("best_time")?,
            best_distance: num("best_distance")?,
            best_height: num("best_height")?,
            best_skid: num("best_skid")?,
            best_days: int("best_days", 1, i32::MAX)?,
            special: int("special", 1, 6)?,
            music: int("music", 0, 1)? == 1,
            sound: int("sound", 0, 1)? == 1,
        })
    }
}

/// Where the save is kept.
pub enum Store {
    /// For tests.
    Nowhere,
    #[cfg(not(target_arch = "wasm32"))]
    File(std::path::PathBuf),
    #[cfg(target_arch = "wasm32")]
    Browser,
}

#[cfg(target_arch = "wasm32")]
fn storage() -> Option<web_sys::Storage> {
    web_sys::window()?.local_storage().ok()?
}

impl Store {
    pub fn load(&self) -> Save {
        let text = match self {
            Store::Nowhere => None,
            #[cfg(not(target_arch = "wasm32"))]
            Store::File(path) => std::fs::read_to_string(path).ok(),
            #[cfg(target_arch = "wasm32")]
            Store::Browser => storage().and_then(|s| s.get_item("santa.sav").ok()?),
        };
        let Some(text) = text else {
            return Save::default();
        };
        Save::from_text(&text).unwrap_or_else(|| {
            log::error!("the save is damaged; starting a new one");
            // keep the damaged file, the next save would replace it
            #[cfg(not(target_arch = "wasm32"))]
            if let Store::File(path) = self {
                let _ = std::fs::rename(path, path.with_extension("damaged"));
            }
            Save::default()
        })
    }

    pub fn store(&self, save: &Save) {
        let _text = save.to_text();
        match self {
            Store::Nowhere => {}
            #[cfg(not(target_arch = "wasm32"))]
            Store::File(path) => {
                // written completely before it replaces the old one
                let new = path.with_extension("new");
                let write = || -> std::io::Result<()> {
                    let mut f = std::fs::File::create(&new)?;
                    std::io::Write::write_all(&mut f, _text.as_bytes())?;
                    f.sync_all()?;
                    drop(f);
                    std::fs::rename(&new, path)
                };
                if let Err(e) = write() {
                    log::error!("cannot save to {}: {e}", path.display());
                }
            }
            #[cfg(target_arch = "wasm32")]
            Store::Browser => {
                if storage().is_none_or(|s| s.set_item("santa.sav", &_text).is_err()) {
                    log::error!("the browser did not store the save");
                }
            }
        }
    }
}
