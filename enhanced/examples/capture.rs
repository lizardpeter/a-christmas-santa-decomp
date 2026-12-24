//! Plays the game without a window and saves pictures, for checking it by eye.
//!
//!     cargo run --example capture -- <game.ipa> <out folder> <width>x<height> <command>...
//!
//! Commands: `go:<scene>`, `wait:<seconds>`, `key:<name>`, `hold:<name>`, `release:<name>`, `tap:<x>,<y>`, `shot:<name>`,
//! `set:<save line>` (as in the save file, e.g. `set:upgrade 5 5 5 5 3 2 4`), `state`, `fps:<n>`
use santa::{
    frame::{View, vec2},
    game::Game,
    gfx::Renderer,
    input::{Input, Key, Pointer},
    ipa::Ipa,
    save::{Save, Store},
    scenes::Next,
};
use std::rc::Rc;

fn key(name: &str) -> Key {
    match name {
        "left" => Key::Left,
        "right" => Key::Right,
        "up" => Key::Up,
        "down" => Key::Down,
        "rocket" => Key::Rocket,
        "confirm" => Key::Confirm,
        "back" => Key::Back,
        _ => panic!("no key {name}"),
    }
}

fn scene(name: &str) -> Next {
    match name {
        "menu" => Next::Menu,
        "opening" => Next::Opening,
        "ready" => Next::Ready,
        "flight" => Next::Flight,
        "mission" => Next::Mission,
        "upgrade" => Next::Upgrade,
        "ending" => Next::Ending,
        _ => panic!("no scene {name}"),
    }
}

fn main() {
    env_logger::init();
    let args: Vec<String> = std::env::args().skip(1).collect();
    let ipa = Rc::new(Ipa::open(std::fs::read(&args[0]).unwrap()).unwrap());
    let (w, h) = args[2].split_once('x').unwrap();
    let (w, h): (u32, u32) = (w.parse().unwrap(), h.parse().unwrap());

    let instance = wgpu::Instance::new(wgpu::InstanceDescriptor::new_without_display_handle());
    let adapter = pollster::block_on(instance.request_adapter(&Default::default())).unwrap();
    let (device, queue) = pollster::block_on(adapter.request_device(&wgpu::DeviceDescriptor {
        required_limits: wgpu::Limits::downlevel_webgl2_defaults().using_resolution(adapter.limits()),
        ..Default::default()
    }))
    .unwrap();
    let format = wgpu::TextureFormat::Rgba8Unorm;
    let mut renderer = Renderer::new(device.clone(), queue.clone(), format, ipa.clone());
    let target = device.create_texture(&wgpu::TextureDescriptor {
        label: None,
        size: wgpu::Extent3d { width: w, height: h, depth_or_array_layers: 1 },
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format,
        usage: wgpu::TextureUsages::RENDER_ATTACHMENT | wgpu::TextureUsages::COPY_SRC,
        view_formats: &[],
        texture_binding_view_dimension: None,
    });

    let mut game = Game::new(ipa, Store::Nowhere, 1);
    let mut input = Input::default();
    let view = View::fit(w as f32, h as f32);
    let mut fps = 60.0;
    for command in &args[3..] {
        let (name, value) = command.split_once(':').unwrap_or((command, ""));
        match name {
            "go" => game.go(scene(value)),
            "fps" => fps = value.parse().unwrap(),
            "wait" => {
                for _ in 0..(value.parse::<f32>().unwrap() * fps).round() as u32 {
                    game.update(1.0 / fps, &mut input, view);
                }
            }
            "key" => {
                input.key(key(value), true);
                game.update(1.0 / fps, &mut input, view);
                input.key(key(value), false);
                game.update(1.0 / fps, &mut input, view);
            }
            "hold" => input.key(key(value), true),
            "release" => input.key(key(value), false),
            "tap" => {
                let (x, y) = value.split_once(',').unwrap();
                let at = vec2(x.parse().unwrap(), y.parse().unwrap());
                input.pointers.push(Pointer::Down(1, at));
                game.update(1.0 / fps, &mut input, view);
                input.pointers.push(Pointer::Up(1, at));
                game.update(1.0 / fps, &mut input, view);
            }
            "set" => {
                let what = value.split(' ').next().unwrap();
                let text: String = game
                    .save
                    .to_text()
                    .lines()
                    .map(|l| if l.split(' ').next() == Some(what) { value } else { l }.to_string() + "\n")
                    .collect();
                game.save = Save::from_text(&text).expect("a valid save line");
            }
            "state" => println!("{:?} {:?}", game.scene(), game.save),
            "shot" => {
                let frame = game.draw();
                renderer.draw(&frame, &target.create_view(&Default::default()), w, h);
                let stride = (w * 4).next_multiple_of(256);
                let buffer = device.create_buffer(&wgpu::BufferDescriptor {
                    label: None,
                    size: (stride * h) as u64,
                    usage: wgpu::BufferUsages::COPY_DST | wgpu::BufferUsages::MAP_READ,
                    mapped_at_creation: false,
                });
                let mut encoder = device.create_command_encoder(&Default::default());
                encoder.copy_texture_to_buffer(
                    target.as_image_copy(),
                    wgpu::TexelCopyBufferInfo {
                        buffer: &buffer,
                        layout: wgpu::TexelCopyBufferLayout { offset: 0, bytes_per_row: Some(stride), rows_per_image: None },
                    },
                    target.size(),
                );
                queue.submit([encoder.finish()]);
                buffer.slice(..).map_async(wgpu::MapMode::Read, |r| r.unwrap());
                device.poll(wgpu::PollType::wait_indefinitely()).unwrap();
                let data = buffer.slice(..).get_mapped_range().unwrap();
                let rows: Vec<u8> = (0..h).flat_map(|y| data[(y * stride) as usize..][..(w * 4) as usize].to_vec()).collect();
                let file = std::fs::File::create(format!("{}/{value}.png", args[1])).unwrap();
                let mut encoder = png::Encoder::new(file, w, h);
                encoder.set_color(png::ColorType::Rgba);
                encoder.set_depth(png::BitDepth::Eight);
                encoder.write_header().unwrap().write_image_data(&rows).unwrap();
            }
            _ => panic!("no command {name}"),
        }
    }
}
