//! Sound effects and music. As in the original, each of the five channel groups plays one effect at a time.
use crate::ipa::Ipa;
use kira::{
    AudioManager, AudioManagerSettings, DefaultBackend, Tween,
    sound::static_sound::{StaticSoundData, StaticSoundHandle},
};
use std::{collections::HashMap, io::Cursor, rc::Rc, time::Duration};

#[derive(Clone, Copy, PartialEq, Eq, Hash)]
pub enum Sfx {
    MenuSanta,
    MenuCrash,
    Button,
    Ready,
    LauncherFire,
    LauncherRun,
    Coming,
    Control,
    Rocket,
    DropFast,
    DropSlow,
    DropSlide,
    Results,
    MissionComplete,
    MissionUp,
    Upgrade,
}

impl Sfx {
    pub const ALL: [Sfx; 16] = [
        Sfx::MenuSanta,
        Sfx::MenuCrash,
        Sfx::Button,
        Sfx::Ready,
        Sfx::LauncherFire,
        Sfx::LauncherRun,
        Sfx::Coming,
        Sfx::Control,
        Sfx::Rocket,
        Sfx::DropFast,
        Sfx::DropSlow,
        Sfx::DropSlide,
        Sfx::Results,
        Sfx::MissionComplete,
        Sfx::MissionUp,
        Sfx::Upgrade,
    ];

    /// File and channel group.
    pub fn file(self) -> (&'static str, usize) {
        match self {
            Sfx::MenuSanta => ("opening_santa.wav", 0),
            Sfx::MenuCrash => ("opening_satna_clash.wav", 1),
            Sfx::Button => ("menu_btn.wav", 2),
            Sfx::Ready => ("santa_ready.wav", 0),
            Sfx::LauncherFire => ("launcher_fire.wav", 0),
            Sfx::LauncherRun => ("launcher_run.wav", 1),
            Sfx::Coming => ("santa_coming.wav", 0),
            Sfx::Control => ("santa_control_do.wav", 1),
            Sfx::Rocket => ("roket_3.wav", 2),
            Sfx::DropFast => ("santa_dorp_fast.wav", 3),
            Sfx::DropSlow => ("santa_dorp_slow.wav", 3),
            Sfx::DropSlide => ("santa_dorp_slide.wav", 3),
            Sfx::Results => ("results_down.wav", 3),
            Sfx::MissionComplete => ("mission_complete.wav", 0),
            Sfx::MissionUp => ("mission_up.wav", 1),
            Sfx::Upgrade => ("upgrade_run.wav", 0),
        }
    }
}

#[derive(Clone, Copy, PartialEq, Eq, Hash, Debug)]
pub enum Music {
    Menu,
    Flight,
    Ending,
}

impl Music {
    pub const ALL: [Music; 3] = [Music::Menu, Music::Flight, Music::Ending];

    pub fn file(self) -> &'static str {
        match self {
            Music::Menu => "BGM_GAME.mp3",
            Music::Flight => "BGM_GAME2.mp3",
            Music::Ending => "BGM_WISH.mp3",
        }
    }
}

pub struct Audio {
    ipa: Rc<Ipa>,
    manager: Option<AudioManager>,
    /// Said so already.
    failed: bool,
    decoded: HashMap<&'static str, Option<StaticSoundData>>,
    groups: [Option<StaticSoundHandle>; 5],
    music: Option<(Music, StaticSoundHandle)>,
    pub music_on: bool,
    pub sound_on: bool,
}

impl Audio {
    pub fn new(ipa: Rc<Ipa>) -> Audio {
        Audio {
            ipa,
            manager: None,
            failed: false,
            decoded: HashMap::new(),
            groups: Default::default(),
            music: None,
            music_on: true,
            sound_on: true,
        }
    }

    /// Opens the sound device. Browsers allow this only after the first touch or key press, and a device can also turn up
    /// later, so this is called at every press until it works.
    pub fn unlock(&mut self) {
        if self.manager.is_none() {
            match AudioManager::<DefaultBackend>::new(AudioManagerSettings::default()) {
                Ok(m) => self.manager = Some(m),
                Err(e) if !self.failed => {
                    self.failed = true;
                    log::error!("no sound: {e}");
                }
                Err(_) => {}
            }
        }
    }

    /// Every file, for loading in advance.
    pub fn files() -> impl Iterator<Item = &'static str> {
        Sfx::ALL.iter().map(|s| s.file().0).chain(Music::ALL.iter().map(|m| m.file()))
    }

    pub fn decode(&mut self, file: &'static str) -> Option<StaticSoundData> {
        self.decoded
            .entry(file)
            .or_insert_with(|| {
                let data = StaticSoundData::from_cursor(Cursor::new(self.ipa.read(file)?));
                data.map_err(|e| log::error!("cannot decode {file}: {e}")).ok()
            })
            .clone()
    }

    pub fn play(&mut self, sfx: Sfx) {
        let (file, group) = sfx.file();
        if !self.sound_on || self.manager.is_none() {
            return;
        }
        let Some(data) = self.decode(file) else {
            return;
        };
        if let Some(old) = &mut self.groups[group] {
            old.stop(Tween { duration: Duration::from_millis(5), ..Default::default() });
        }
        self.groups[group] = self.manager.as_mut().and_then(|m| m.play(data).ok());
    }

    /// The music that should be playing now; called every update.
    pub fn set_music(&mut self, wanted: Option<Music>) {
        let wanted = wanted.filter(|_| self.music_on && self.manager.is_some());
        if self.music.as_ref().map(|m| m.0) == wanted {
            return;
        }
        if let Some((_, mut old)) = self.music.take() {
            old.stop(Tween { duration: Duration::from_millis(150), ..Default::default() });
        }
        let Some(music) = wanted else { return };
        let Some(data) = self.decode(music.file()) else {
            return;
        };
        let volume = if music == Music::Ending { 0.0 } else { -2.0 }; // decibels: the original's 1.0 and 0.8
        let handle = self.manager.as_mut().and_then(|m| m.play(data.loop_region(0.0..).volume(volume)).ok());
        self.music = handle.map(|h| (music, h));
    }
}
