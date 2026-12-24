//! What the page (web/index.html) calls.
use wasm_bindgen::prelude::*;

#[wasm_bindgen]
extern "C" {
    /// Shows a message in place of the game.
    #[wasm_bindgen(js_name = santaFailed)]
    pub fn fail(message: &str);
}

pub fn canvas() -> Option<web_sys::HtmlCanvasElement> {
    web_sys::window()?.document()?.get_element_by_id("game")?.dyn_into().ok()
}

/// An empty string if the file is the original game, otherwise what is wrong with it.
#[wasm_bindgen]
pub fn check(ipa: Vec<u8>) -> String {
    crate::ipa::Ipa::open(ipa).err().unwrap_or_default()
}

#[wasm_bindgen]
pub fn start(ipa: Vec<u8>) {
    console_error_panic_hook::set_once();
    let _ = console_log::init_with_level(log::Level::Error);
    let setup = crate::app::Setup { ipa: Some(ipa), store: crate::save::Store::Browser, keep: None };
    if let Err(e) = crate::app::run(setup) {
        fail(&e);
    }
}
