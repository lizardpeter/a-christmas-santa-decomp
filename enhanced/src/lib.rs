//! A Christmas Santa, enhanced: a Rust port of the verified reconstruction in ../src, drawn with wgpu.
#![allow(clippy::needless_range_loop, clippy::should_implement_trait, clippy::too_many_arguments)]

pub mod app;
pub mod audio;
pub mod font;
pub mod frame;
pub mod game;
pub mod gfx;
pub mod input;
pub mod ipa;
pub mod rng;
pub mod save;
pub mod scenes;
pub mod sim;
pub mod stage;

#[cfg(target_arch = "wasm32")]
mod web;
