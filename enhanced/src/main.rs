#![cfg_attr(target_os = "windows", windows_subsystem = "windows")]

#[cfg(target_arch = "wasm32")]
fn main() {}

/// Looks for the original game next to the program; everything the program writes goes there too.
#[cfg(not(target_arch = "wasm32"))]
fn main() {
    use santa::{app, save::Store};
    use std::path::{Path, PathBuf};

    env_logger::Builder::from_env(
        env_logger::Env::default().default_filter_or("warn,symphonia_core=error,symphonia_bundle_mp3=error"),
    )
    .init();
    let folder = std::env::current_exe().ok().and_then(|p| p.parent().map(Path::to_path_buf)).unwrap_or_default();
    let mut found: Vec<PathBuf> = std::fs::read_dir(&folder)
        .into_iter()
        .flatten()
        .filter_map(|e| Some(e.ok()?.path()))
        .filter(|p| p.extension().is_some_and(|e| e.eq_ignore_ascii_case("ipa")))
        .collect();
    found.sort();
    // a file given on the command line comes first
    let given = std::env::args_os().nth(1).map(PathBuf::from);
    let ipa = given.into_iter().chain(found).find_map(|p| {
        let data = std::fs::read(&p).ok()?;
        santa::ipa::Ipa::open(data.clone()).map_err(|e| log::warn!("{}: {e}", p.display())).ok()?;
        Some(data)
    });
    let setup = app::Setup {
        ipa,
        store: Store::File(folder.join("A Christmas Santa.sav")),
        keep: Some(folder.join("A Christmas Santa.ipa")),
    };
    if let Err(e) = app::run(setup) {
        log::error!("{e}");
        std::process::exit(1);
    }
}
