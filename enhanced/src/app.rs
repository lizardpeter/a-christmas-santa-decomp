//! The window: input, timing and the surface that wgpu draws to. The same code runs on a computer and in a browser.
use crate::{
    audio::Audio,
    frame::{Align, Frame, View, vec2},
    game::Game,
    gfx::Renderer,
    input::{Input, Key, Pointer},
    ipa::Ipa,
    save::Store,
};
use std::{path::PathBuf, rc::Rc, sync::Arc};
use web_time::{Duration, Instant};
use winit::{
    application::ApplicationHandler,
    event::{ElementState, MouseButton, TouchPhase, WindowEvent},
    event_loop::{ActiveEventLoop, ControlFlow, EventLoop, EventLoopProxy},
    keyboard::{KeyCode, PhysicalKey},
    window::{Fullscreen, Window, WindowId},
};

const TITLE: &str = "A Christmas Santa";
const MOUSE: u64 = u64::MAX;
/// Without waiting for the display, drawing more often than this only makes heat.
const MAX_FPS: f64 = 500.0;

pub struct Setup {
    /// The original game, if it has been found.
    pub ipa: Option<Vec<u8>>,
    pub store: Store,
    /// Where a file dropped on the window is kept for the next time.
    pub keep: Option<PathBuf>,
}

pub enum UserEvent {
    Gpu(Box<Gpu>),
    Failed(String),
}

pub struct Gpu {
    surface: wgpu::Surface<'static>,
    config: wgpu::SurfaceConfiguration,
    device: wgpu::Device,
    queue: wgpu::Queue,
}

enum State {
    /// Asks for the original game.
    Waiting(String),
    /// Files still to decode.
    Loading(Vec<String>, Vec<&'static str>, f32),
    Playing,
}

struct App {
    setup: Setup,
    proxy: EventLoopProxy<UserEvent>,
    window: Option<Arc<Window>>,
    gpu: Option<Gpu>,
    renderer: Option<Renderer>,
    game: Option<Game>,
    state: State,
    input: Input,
    mouse: (f64, f64),
    mouse_down: bool,
    last: Instant,
    next_frame: Instant,
    #[cfg(not(target_arch = "wasm32"))]
    pads: Option<gilrs::Gilrs>,
}

/// Runs until the window is closed. In a browser it returns at once and goes on in the background.
pub fn run(setup: Setup) -> Result<(), String> {
    let event_loop = EventLoop::<UserEvent>::with_user_event().build().map_err(|e| e.to_string())?;
    let app = App {
        setup,
        proxy: event_loop.create_proxy(),
        window: None,
        gpu: None,
        renderer: None,
        game: None,
        state: State::Waiting(String::new()),
        input: Input::default(),
        mouse: (0.0, 0.0),
        mouse_down: false,
        last: Instant::now(),
        next_frame: Instant::now(),
        #[cfg(not(target_arch = "wasm32"))]
        pads: gilrs::Gilrs::new().map_err(|e| log::warn!("no gamepads: {e}")).ok(),
    };
    #[cfg(target_arch = "wasm32")]
    {
        use winit::platform::web::EventLoopExtWebSys;
        event_loop.spawn_app(app);
        Ok(())
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        let mut app = app;
        event_loop.run_app(&mut app).map_err(|e| e.to_string())
    }
}

async fn open_gpu(window: Arc<Window>) -> Result<Gpu, String> {
    let mut descriptor = wgpu::InstanceDescriptor::new_without_display_handle();
    descriptor.backends = wgpu::Backends::from_env().unwrap_or(wgpu::Backends::all());
    #[cfg(target_arch = "wasm32")]
    let instance = wgpu::util::new_instance_with_webgpu_detection(descriptor).await;
    #[cfg(not(target_arch = "wasm32"))]
    let instance = wgpu::Instance::new(descriptor);
    let size = window.inner_size();
    let surface = instance.create_surface(window).map_err(|e| e.to_string())?;
    let adapter = instance
        .request_adapter(&wgpu::RequestAdapterOptions { compatible_surface: Some(&surface), ..Default::default() })
        .await
        .map_err(|e| e.to_string())?;
    log::info!("{:?}", adapter.get_info());
    let (device, queue) = adapter
        .request_device(&wgpu::DeviceDescriptor {
            required_limits: wgpu::Limits::downlevel_webgl2_defaults().using_resolution(adapter.limits()),
            ..Default::default()
        })
        .await
        .map_err(|e| e.to_string())?;
    let mut config =
        surface.get_default_config(&adapter, size.width.max(1), size.height.max(1)).ok_or("the display is not supported")?;
    let modes = surface.get_capabilities(&adapter);
    // the art's colours are blended as they are, like the original did
    if let Some(f) = modes.formats.iter().find(|f| !f.has_srgb_suffix()) {
        config.format = *f;
    }
    // the newest picture without waiting, but whole where the system can do that
    let wanted = [wgpu::PresentMode::Mailbox, wgpu::PresentMode::Immediate, wgpu::PresentMode::Fifo];
    config.present_mode = wanted.into_iter().find(|m| modes.present_modes.contains(m)).unwrap_or(wgpu::PresentMode::Fifo);
    config.desired_maximum_frame_latency = 1;
    surface.configure(&device, &config);
    Ok(Gpu { surface, config, device, queue })
}

fn keys(code: KeyCode) -> &'static [Key] {
    match code {
        KeyCode::ArrowLeft | KeyCode::KeyA => &[Key::Left],
        KeyCode::ArrowRight | KeyCode::KeyD => &[Key::Right],
        KeyCode::ArrowUp | KeyCode::KeyW => &[Key::Up],
        KeyCode::ArrowDown | KeyCode::KeyS => &[Key::Down],
        KeyCode::Space => &[Key::Rocket, Key::Confirm],
        KeyCode::ShiftLeft | KeyCode::ShiftRight => &[Key::Rocket],
        KeyCode::Enter | KeyCode::NumpadEnter => &[Key::Confirm],
        KeyCode::Escape | KeyCode::Backspace => &[Key::Back],
        _ => &[],
    }
}

#[cfg(not(target_arch = "wasm32"))]
fn pad_keys(button: gilrs::Button) -> &'static [Key] {
    use gilrs::Button::*;
    match button {
        DPadLeft => &[Key::Left],
        DPadRight => &[Key::Right],
        DPadUp => &[Key::Up],
        DPadDown => &[Key::Down],
        South => &[Key::Rocket, Key::Confirm],
        RightTrigger | RightTrigger2 => &[Key::Rocket],
        East | Start => &[Key::Back],
        _ => &[],
    }
}

impl App {
    fn view(&self) -> View {
        let (w, h) = self.gpu.as_ref().map_or((480, 320), |g| (g.config.width, g.config.height));
        View::fit(w as f32, h as f32)
    }

    fn at(&self, x: f64, y: f64) -> crate::frame::Vec2 {
        let (w, h) = self.gpu.as_ref().map_or((480, 320), |g| (g.config.width, g.config.height));
        self.view().to_game(w as f32, h as f32, x as f32, y as f32)
    }

    /// Browsers let a page make sound only from here on.
    fn touched(&mut self) {
        if let Some(g) = &mut self.game {
            g.audio.unlock();
        }
    }

    /// Starts with the original's files.
    fn open(&mut self, data: Vec<u8>, new: bool) {
        match Ipa::open(data.clone()) {
            Ok(ipa) => {
                if new
                    && let Some(path) = &self.setup.keep
                    && let Err(e) = std::fs::write(path, &data)
                {
                    log::error!("cannot copy the game file to {}: {e}", path.display());
                }
                let ipa = Rc::new(ipa);
                if let Some(gpu) = &self.gpu {
                    self.renderer = Some(Renderer::new(gpu.device.clone(), gpu.queue.clone(), gpu.config.format, ipa.clone()));
                }
                // OpenFeint's own pictures stay out
                let images = ipa.names().filter(|n| n.ends_with(".png") && !n.starts_with("OF") && n.contains('_'));
                self.state = State::Loading(images.map(str::to_string).collect(), Audio::files().collect(), 0.0);
                let seed = web_time::SystemTime::now().duration_since(web_time::UNIX_EPOCH).map_or(1, |d| d.as_nanos() as u64);
                let store = std::mem::replace(&mut self.setup.store, Store::Nowhere);
                self.game = Some(Game::new(ipa, store, seed));
            }
            Err(e) => self.state = State::Waiting(e),
        }
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn poll_pads(&mut self) {
        use gilrs::{Axis, EventType};
        let Some(pads) = &mut self.pads else { return };
        let mut unlock = false;
        while let Some(event) = pads.next_event() {
            let mut key = |keys: &[Key], down: bool| {
                unlock |= down;
                keys.iter().for_each(|&k| self.input.key(k, down));
            };
            match event.event {
                EventType::ButtonPressed(b, _) => key(pad_keys(b), true),
                EventType::ButtonReleased(b, _) => key(pad_keys(b), false),
                EventType::AxisChanged(axis @ (Axis::LeftStickX | Axis::LeftStickY), v, _) => {
                    let (low, high) = if axis == Axis::LeftStickX { (Key::Left, Key::Right) } else { (Key::Down, Key::Up) };
                    for (k, on) in [(low, v < -0.5), (high, v > 0.5)] {
                        if on != self.input.held(k) {
                            self.input.key(k, on);
                        }
                    }
                }
                EventType::Disconnected => self.input.release_all(),
                _ => {}
            }
        }
        if unlock {
            self.touched();
        }
    }

    fn redraw(&mut self) {
        #[cfg(not(target_arch = "wasm32"))]
        self.poll_pads();
        let now = Instant::now();
        let dt = now.duration_since(self.last).as_secs_f32();
        self.last = now;
        let view = self.view();
        let Some(gpu) = &mut self.gpu else { return };

        let frame = match &mut self.state {
            State::Playing => {
                let game = self.game.as_mut().unwrap();
                game.update(dt, &mut self.input, view);
                game.draw()
            }
            State::Loading(images, sounds, time) => {
                *time += dt.min(0.1);
                let (game, renderer) = (self.game.as_mut().unwrap(), self.renderer.as_mut().unwrap());
                while now.elapsed() < Duration::from_millis(12) && !(images.is_empty() && sounds.is_empty()) {
                    if let Some(name) = images.pop() {
                        renderer.preload(&name);
                    } else if let Some(name) = sounds.pop() {
                        game.audio.decode(name);
                    }
                }
                let mut frame = Frame::new(view);
                frame.backdrop("loading_bg.png");
                frame.image("loading_bg.png", vec2(240.0, 160.0));
                if images.is_empty() && sounds.is_empty() && *time > 1.0 {
                    self.state = State::Playing;
                }
                self.input.end_update();
                frame
            }
            State::Waiting(error) => {
                self.input.end_update();
                let mut frame = Frame::new(view);
                frame.cover([0.13, 0.2, 0.38, 1.0]);
                let mut line = |text: &str, y: f32, size: f32, a: f32| {
                    frame.text(text, vec2(240.0, y), size, Align::Center, [1.0, 1.0, 1.0, a]);
                };
                line(TITLE, 210.0, 34.0, 1.0);
                line("Drop the original game's .ipa file (version 1.1.1) onto this window.", 160.0, 13.0, 1.0);
                line("It is copied next to this program, so you only do this once.", 140.0, 11.0, 0.75);
                line(error, 100.0, 13.0, 1.0);
                frame
            }
        };

        use wgpu::CurrentSurfaceTexture::*;
        let target = match gpu.surface.get_current_texture() {
            Success(t) | Suboptimal(t) => t,
            Outdated | Lost => {
                gpu.surface.configure(&gpu.device, &gpu.config);
                return;
            }
            Timeout | Occluded | Validation => return,
        };
        // the page that asks for the game needs letters, but no picture of the original
        let renderer = self.renderer.get_or_insert_with(|| {
            Renderer::new(gpu.device.clone(), gpu.queue.clone(), gpu.config.format, Rc::new(Ipa::empty()))
        });
        renderer.draw(&frame, &target.texture.create_view(&Default::default()), gpu.config.width, gpu.config.height);
        if let Some(w) = &self.window {
            w.pre_present_notify();
        }
        gpu.queue.present(target);
    }

    fn resize(&mut self, width: u32, height: u32) {
        let Some(gpu) = &mut self.gpu else { return };
        if width > 0 && height > 0 {
            let max = gpu.device.limits().max_texture_dimension_2d;
            (gpu.config.width, gpu.config.height) = (width.min(max), height.min(max));
            gpu.surface.configure(&gpu.device, &gpu.config);
            if let Some(r) = &mut self.renderer {
                r.forget_letters();
            }
        }
    }
}

impl ApplicationHandler<UserEvent> for App {
    fn resumed(&mut self, event_loop: &ActiveEventLoop) {
        if self.window.is_some() {
            return;
        }
        let attributes =
            Window::default_attributes().with_title(TITLE).with_min_inner_size(winit::dpi::LogicalSize::new(480.0, 320.0));
        #[cfg(not(target_arch = "wasm32"))]
        let attributes = attributes.with_inner_size(winit::dpi::LogicalSize::new(1280.0, 720.0));
        #[cfg(target_arch = "wasm32")]
        let attributes = {
            use winit::platform::web::WindowAttributesExtWebSys;
            attributes.with_canvas(crate::web::canvas())
        };
        let window = match event_loop.create_window(attributes) {
            Ok(w) => Arc::new(w),
            Err(e) => {
                log::error!("no window: {e}");
                return event_loop.exit();
            }
        };
        self.window = Some(window.clone());
        let proxy = self.proxy.clone();
        let open = async move {
            let _ = proxy.send_event(match open_gpu(window).await {
                Ok(gpu) => UserEvent::Gpu(Box::new(gpu)),
                Err(e) => UserEvent::Failed(e),
            });
        };
        #[cfg(target_arch = "wasm32")]
        wasm_bindgen_futures::spawn_local(open);
        #[cfg(not(target_arch = "wasm32"))]
        pollster::block_on(open);
    }

    fn user_event(&mut self, event_loop: &ActiveEventLoop, event: UserEvent) {
        match event {
            UserEvent::Gpu(gpu) => {
                self.gpu = Some(*gpu);
                self.last = Instant::now();
                if let Some(size) = self.window.as_ref().map(|w| w.inner_size()) {
                    self.resize(size.width, size.height);
                }
                if let Some(data) = self.setup.ipa.take() {
                    self.open(data, false);
                }
            }
            UserEvent::Failed(e) => {
                log::error!("no graphics: {e}");
                #[cfg(target_arch = "wasm32")]
                crate::web::fail(&format!("This browser can't show the game: {e}"));
                event_loop.exit();
            }
        }
    }

    fn window_event(&mut self, event_loop: &ActiveEventLoop, _: WindowId, event: WindowEvent) {
        match event {
            WindowEvent::CloseRequested => event_loop.exit(),
            WindowEvent::Resized(size) => self.resize(size.width, size.height),
            WindowEvent::RedrawRequested => self.redraw(),
            WindowEvent::DroppedFile(path) if matches!(self.state, State::Waiting(_)) => match std::fs::read(&path) {
                Ok(data) => self.open(data, true),
                Err(e) => self.state = State::Waiting(format!("Cannot read that file: {e}")),
            },
            WindowEvent::Focused(false) => {
                self.input.release_all();
                if let Some(g) = &mut self.game {
                    g.lose_focus();
                }
            }
            WindowEvent::KeyboardInput { event, .. } if !event.repeat => {
                let PhysicalKey::Code(code) = event.physical_key else {
                    return;
                };
                let down = event.state == ElementState::Pressed;
                if down && code == KeyCode::F11 {
                    let window = self.window.as_ref().unwrap();
                    window.set_fullscreen(if window.fullscreen().is_some() { None } else { Some(Fullscreen::Borderless(None)) });
                }
                if down {
                    self.touched();
                }
                for &key in keys(code) {
                    self.input.key(key, down);
                }
            }
            WindowEvent::CursorMoved { position, .. } => {
                self.mouse = (position.x, position.y);
                if self.mouse_down {
                    let at = self.at(position.x, position.y);
                    self.input.pointers.push(Pointer::Move(MOUSE, at));
                }
            }
            WindowEvent::MouseInput { state, button: MouseButton::Left, .. } => {
                self.touched();
                let at = self.at(self.mouse.0, self.mouse.1);
                self.mouse_down = state == ElementState::Pressed;
                self.input.pointers.push(if self.mouse_down { Pointer::Down(MOUSE, at) } else { Pointer::Up(MOUSE, at) });
            }
            WindowEvent::Touch(touch) => {
                self.touched();
                let at = self.at(touch.location.x, touch.location.y);
                self.input.pointers.push(match touch.phase {
                    TouchPhase::Started => Pointer::Down(touch.id, at),
                    TouchPhase::Moved => Pointer::Move(touch.id, at),
                    TouchPhase::Ended | TouchPhase::Cancelled => Pointer::Up(touch.id, at),
                });
            }
            _ => {}
        }
    }

    fn about_to_wait(&mut self, event_loop: &ActiveEventLoop) {
        let Some(window) = &self.window else { return };
        if cfg!(target_arch = "wasm32") {
            // the browser calls back once per picture of the display
            event_loop.set_control_flow(ControlFlow::Wait);
            window.request_redraw();
            return;
        }
        let now = Instant::now();
        if now >= self.next_frame {
            self.next_frame = now + Duration::from_secs_f64(1.0 / MAX_FPS);
            window.request_redraw();
        }
        event_loop.set_control_flow(ControlFlow::WaitUntil(self.next_frame));
    }
}
