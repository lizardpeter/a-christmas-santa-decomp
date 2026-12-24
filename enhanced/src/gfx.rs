//! Draws a `Frame` with wgpu: Vulkan, DirectX 12 or Metal on a computer, WebGPU or WebGL 2 in a browser.
use crate::{
    font,
    frame::{Frame, HEIGHT, Name, Source, View, WIDTH, vec2},
    ipa::Ipa,
};
use std::{collections::HashMap, rc::Rc};
use wgpu::util::DeviceExt;

const SAMPLES: u32 = 4;

#[repr(C)]
#[derive(Clone, Copy, bytemuck::Pod, bytemuck::Zeroable)]
struct Vertex {
    pos: [f32; 2],
    uv: [f32; 2],
    color: [f32; 4],
}

#[derive(PartialEq, Eq, Hash, Clone)]
enum Key {
    Image(Name),
    Glyph(char, u32),
    Solid,
}

struct Texture {
    bind: wgpu::BindGroup,
    size: (f32, f32),
    /// The enlarged copy that is drawn: times how much, and the last picture that used it.
    large: Option<(u32, u64, wgpu::BindGroup)>,
}

pub struct Renderer {
    device: wgpu::Device,
    queue: wgpu::Queue,
    format: wgpu::TextureFormat,
    sprites: wgpu::RenderPipeline,
    enlarge: wgpu::RenderPipeline,
    globals: wgpu::Buffer,
    globals_bind: wgpu::BindGroup,
    /// Maps -1 to 1 onto the whole target.
    whole_bind: wgpu::BindGroup,
    texture_layout: wgpu::BindGroupLayout,
    sampler: wgpu::Sampler,
    vertices: wgpu::Buffer,
    /// Two triangles that cover everything, for making the enlarged copies.
    corners: wgpu::Buffer,
    pictures: u64,
    multisampled: Option<(u32, u32, wgpu::TextureView)>,
    textures: HashMap<Key, Texture>,
    ipa: Rc<Ipa>,
}

impl Renderer {
    pub fn new(device: wgpu::Device, queue: wgpu::Queue, format: wgpu::TextureFormat, ipa: Rc<Ipa>) -> Renderer {
        let shader = device.create_shader_module(wgpu::include_wgsl!("shader.wgsl"));
        let globals_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("globals"),
            entries: &[wgpu::BindGroupLayoutEntry {
                binding: 0,
                visibility: wgpu::ShaderStages::VERTEX_FRAGMENT,
                ty: wgpu::BindingType::Buffer {
                    ty: wgpu::BufferBindingType::Uniform,
                    has_dynamic_offset: false,
                    min_binding_size: None,
                },
                count: None,
            }],
        });
        let texture_layout = device.create_bind_group_layout(&wgpu::BindGroupLayoutDescriptor {
            label: Some("texture"),
            entries: &[
                wgpu::BindGroupLayoutEntry {
                    binding: 0,
                    visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Texture {
                        sample_type: wgpu::TextureSampleType::Float { filterable: true },
                        view_dimension: wgpu::TextureViewDimension::D2,
                        multisampled: false,
                    },
                    count: None,
                },
                wgpu::BindGroupLayoutEntry {
                    binding: 1,
                    visibility: wgpu::ShaderStages::FRAGMENT,
                    ty: wgpu::BindingType::Sampler(wgpu::SamplerBindingType::Filtering),
                    count: None,
                },
            ],
        });
        let layout = device.create_pipeline_layout(&wgpu::PipelineLayoutDescriptor {
            label: None,
            bind_group_layouts: &[Some(&globals_layout), Some(&texture_layout)],
            ..Default::default()
        });
        let pipeline = |entry: &str, format, blend, samples| {
            device.create_render_pipeline(&wgpu::RenderPipelineDescriptor {
                label: Some(entry),
                layout: Some(&layout),
                vertex: wgpu::VertexState {
                    module: &shader,
                    entry_point: Some("vertex"),
                    compilation_options: Default::default(),
                    buffers: &[Some(wgpu::VertexBufferLayout {
                        array_stride: size_of::<Vertex>() as u64,
                        step_mode: wgpu::VertexStepMode::Vertex,
                        attributes: &wgpu::vertex_attr_array![0 => Float32x2, 1 => Float32x2, 2 => Float32x4],
                    })],
                },
                fragment: Some(wgpu::FragmentState {
                    module: &shader,
                    entry_point: Some(entry),
                    compilation_options: Default::default(),
                    targets: &[Some(wgpu::ColorTargetState { format, blend, write_mask: wgpu::ColorWrites::ALL })],
                }),
                primitive: wgpu::PrimitiveState::default(),
                depth_stencil: None,
                multisample: wgpu::MultisampleState { count: samples, ..Default::default() },
                multiview_mask: None,
                cache: None,
            })
        };
        let sprites = pipeline("fragment", format, Some(wgpu::BlendState::PREMULTIPLIED_ALPHA_BLENDING), SAMPLES);
        let enlarge = pipeline("enlarge", wgpu::TextureFormat::Rgba8Unorm, None, 1);
        let globals = device.create_buffer(&wgpu::BufferDescriptor {
            label: Some("globals"),
            size: 32,
            usage: wgpu::BufferUsages::UNIFORM | wgpu::BufferUsages::COPY_DST,
            mapped_at_creation: false,
        });
        let whole = device.create_buffer_init(&wgpu::util::BufferInitDescriptor {
            label: Some("whole"),
            contents: bytemuck::cast_slice(&[1.0f32, 1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]),
            usage: wgpu::BufferUsages::UNIFORM,
        });
        let [globals_bind, whole_bind] = [&globals, &whole].map(|buffer| {
            device.create_bind_group(&wgpu::BindGroupDescriptor {
                label: None,
                layout: &globals_layout,
                entries: &[wgpu::BindGroupEntry { binding: 0, resource: buffer.as_entire_binding() }],
            })
        });
        let sampler = device.create_sampler(&wgpu::SamplerDescriptor {
            mag_filter: wgpu::FilterMode::Linear,
            min_filter: wgpu::FilterMode::Linear,
            ..Default::default()
        });
        let vertices = vertex_buffer(&device, 1024);
        let corner = |x: f32, y: f32| Vertex { pos: [x, y], uv: [(x + 1.0) / 2.0, (1.0 - y) / 2.0], color: [1.0; 4] };
        let all = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)].map(|(x, y)| corner(x, y));
        let corners = vertex_buffer(&device, 6);
        queue.write_buffer(&corners, 0, bytemuck::cast_slice(&all));
        Renderer {
            device,
            queue,
            format,
            sprites,
            enlarge,
            corners,
            pictures: 0,
            globals,
            globals_bind,
            whole_bind,
            texture_layout,
            sampler,
            vertices,
            multisampled: None,
            textures: HashMap::new(),
            ipa,
        }
    }

    pub fn device(&self) -> &wgpu::Device {
        &self.device
    }

    pub fn queue(&self) -> &wgpu::Queue {
        &self.queue
    }

    /// Prepares an image ahead of its first use.
    pub fn preload(&mut self, name: &str) {
        self.texture(Key::Image(name.to_string().into()));
    }

    /// Letters are made for one size, so a new window size makes them all useless.
    pub fn forget_letters(&mut self) {
        self.textures.retain(|k, _| !matches!(k, Key::Glyph(..)));
    }

    fn texture(&mut self, key: Key) -> &Texture {
        if !self.textures.contains_key(&key) {
            let (w, h, rgba) = match &key {
                Key::Image(name) => {
                    let i = self.ipa.image(name);
                    (i.w, i.h, i.rgba.clone())
                }
                Key::Glyph(c, px) => {
                    let (w, h, bits) = font::rasterize(*c, *px);
                    (w, h, bits.iter().flat_map(|&a| [a; 4]).collect())
                }
                Key::Solid => (1, 1, vec![255; 4]),
            };
            let texture = self.device.create_texture_with_data(
                &self.queue,
                &image_descriptor(w, h, wgpu::TextureUsages::COPY_DST),
                wgpu::util::TextureDataOrder::LayerMajor,
                &rgba,
            );
            let bind = self.bind(&texture);
            self.textures.insert(key.clone(), Texture { bind, size: (w as f32, h as f32), large: None });
        }
        &self.textures[&key]
    }

    fn bind(&self, texture: &wgpu::Texture) -> wgpu::BindGroup {
        self.device.create_bind_group(&wgpu::BindGroupDescriptor {
            label: None,
            layout: &self.texture_layout,
            entries: &[
                wgpu::BindGroupEntry {
                    binding: 0,
                    resource: wgpu::BindingResource::TextureView(&texture.create_view(&Default::default())),
                },
                wgpu::BindGroupEntry { binding: 1, resource: wgpu::BindingResource::Sampler(&self.sampler) },
            ],
        })
    }

    /// Makes the enlarged copies this picture needs, and lets go of those not used for a while.
    fn prepare(&mut self, runs: &[(Key, std::ops::Range<u32>)], scale: f32) {
        self.pictures += 1;
        let limit = self.device.limits().max_texture_dimension_2d;
        let mut encoder = None;
        for (key, _) in runs {
            let texture = &self.textures[key];
            let (w, h) = (texture.size.0 as u32, texture.size.1 as u32);
            let times = (scale.ceil() as u32).clamp(1, 6).min(limit / w.max(h)).max(1);
            let large = match &texture.large {
                _ if !matches!(key, Key::Image(_)) || times == 1 => None,
                Some((t, _, bind)) if *t == times => Some((times, self.pictures, bind.clone())),
                _ => {
                    let target = self.device.create_texture(&image_descriptor(
                        w * times,
                        h * times,
                        wgpu::TextureUsages::RENDER_ATTACHMENT,
                    ));
                    let encoder = encoder.get_or_insert_with(|| self.device.create_command_encoder(&Default::default()));
                    let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                        label: Some("enlarge"),
                        color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                            view: &target.create_view(&Default::default()),
                            depth_slice: None,
                            resolve_target: None,
                            ops: wgpu::Operations {
                                load: wgpu::LoadOp::Clear(wgpu::Color::TRANSPARENT),
                                store: wgpu::StoreOp::Store,
                            },
                        })],
                        ..Default::default()
                    });
                    pass.set_pipeline(&self.enlarge);
                    pass.set_bind_group(0, &self.whole_bind, &[]);
                    pass.set_bind_group(1, &texture.bind, &[]);
                    pass.set_vertex_buffer(0, self.corners.slice(..));
                    pass.draw(0..6, 0..1);
                    drop(pass);
                    Some((times, self.pictures, self.bind(&target)))
                }
            };
            self.textures.get_mut(key).unwrap().large = large;
        }
        if let Some(e) = encoder {
            self.queue.submit([e.finish()]);
        }
        if self.pictures.is_multiple_of(256) {
            let old = self.pictures.saturating_sub(2048);
            for t in self.textures.values_mut() {
                t.large.take_if(|l| l.1 < old);
            }
        }
    }

    pub fn draw(&mut self, frame: &Frame, target: &wgpu::TextureView, width: u32, height: u32) {
        let mut data: Vec<Vertex> = Vec::with_capacity(frame.quads.len() * 6);
        let mut runs: Vec<(Key, std::ops::Range<u32>)> = Vec::new();
        for q in &frame.quads {
            let key = match &q.source {
                Source::Image(n) => Key::Image(n.clone()),
                Source::Glyph(c, px) => Key::Glyph(*c, *px),
                Source::Solid => Key::Solid,
            };
            let (tw, th) = self.texture(key.clone()).size;
            let part = q.part.unwrap_or([0.0, 0.0, tw, th]);
            let size = q.size.unwrap_or(vec2(part[2], part[3]));
            let (hw, hh) = (size.x * q.scale / 2.0, size.y * q.scale / 2.0);
            let corner = |sx: f32, sy: f32| {
                let p = q.center + vec2(sx * hw, sy * hh).turned(q.angle);
                let uv = [(part[0] + part[2] * (sx + 1.0) / 2.0) / tw, (part[1] + part[3] * (1.0 - sy) / 2.0) / th];
                Vertex { pos: [p.x, p.y], uv, color: q.color }
            };
            let (a, b, c, d) = (corner(-1.0, -1.0), corner(1.0, -1.0), corner(1.0, 1.0), corner(-1.0, 1.0));
            let start = data.len() as u32;
            data.extend([a, b, c, a, c, d]);
            match runs.last_mut() {
                Some((k, range)) if *k == key => range.end += 6,
                _ => runs.push((key, start..start + 6)),
            }
        }
        if (data.len() * size_of::<Vertex>()) as u64 > self.vertices.size() {
            self.vertices = vertex_buffer(&self.device, data.len().next_power_of_two());
        }
        self.queue.write_buffer(&self.vertices, 0, bytemuck::cast_slice(&data));
        self.prepare(&runs, frame.view.scale);

        let View { left, right, scale } = frame.view;
        let globals: [f32; 8] = [
            2.0 * scale / width as f32,
            2.0 * scale / height as f32,
            WIDTH / 2.0,
            HEIGHT / 2.0,
            self.format.has_srgb_suffix() as u32 as f32,
            0.0,
            0.0,
            0.0,
        ];
        self.queue.write_buffer(&self.globals, 0, bytemuck::cast_slice(&globals));

        if self.multisampled.as_ref().is_none_or(|m| (m.0, m.1) != (width, height)) {
            let texture = self.device.create_texture(&wgpu::TextureDescriptor {
                label: Some("multisampled"),
                size: wgpu::Extent3d { width, height, depth_or_array_layers: 1 },
                mip_level_count: 1,
                sample_count: SAMPLES,
                dimension: wgpu::TextureDimension::D2,
                format: self.format,
                usage: wgpu::TextureUsages::RENDER_ATTACHMENT,
                view_formats: &[],
                texture_binding_view_dimension: None,
            });
            self.multisampled = Some((width, height, texture.create_view(&Default::default())));
        }
        let mut encoder = self.device.create_command_encoder(&Default::default());
        {
            let mut pass = encoder.begin_render_pass(&wgpu::RenderPassDescriptor {
                label: None,
                color_attachments: &[Some(wgpu::RenderPassColorAttachment {
                    view: &self.multisampled.as_ref().unwrap().2,
                    depth_slice: None,
                    resolve_target: Some(target),
                    ops: wgpu::Operations { load: wgpu::LoadOp::Clear(wgpu::Color::BLACK), store: wgpu::StoreOp::Discard },
                })],
                ..Default::default()
            });
            // black bars where the window has a shape the game doesn't fill
            let w = ((right - left) * scale).round().clamp(1.0, width as f32) as u32;
            let h = (HEIGHT * scale).round().clamp(1.0, height as f32) as u32;
            pass.set_scissor_rect((width - w) / 2, (height - h) / 2, w, h);
            pass.set_pipeline(&self.sprites);
            pass.set_bind_group(0, &self.globals_bind, &[]);
            pass.set_vertex_buffer(0, self.vertices.slice(..));
            for (key, range) in runs {
                let t = &self.textures[&key];
                pass.set_bind_group(1, t.large.as_ref().map_or(&t.bind, |l| &l.2), &[]);
                pass.draw(range, 0..1);
            }
        }
        self.queue.submit([encoder.finish()]);
    }
}

fn vertex_buffer(device: &wgpu::Device, count: usize) -> wgpu::Buffer {
    device.create_buffer(&wgpu::BufferDescriptor {
        label: Some("vertices"),
        size: (count * size_of::<Vertex>()) as u64,
        usage: wgpu::BufferUsages::VERTEX | wgpu::BufferUsages::COPY_DST,
        mapped_at_creation: false,
    })
}

fn image_descriptor(width: u32, height: u32, usage: wgpu::TextureUsages) -> wgpu::TextureDescriptor<'static> {
    wgpu::TextureDescriptor {
        label: None,
        size: wgpu::Extent3d { width, height, depth_or_array_layers: 1 },
        mip_level_count: 1,
        sample_count: 1,
        dimension: wgpu::TextureDimension::D2,
        format: wgpu::TextureFormat::Rgba8Unorm,
        usage: usage | wgpu::TextureUsages::TEXTURE_BINDING,
        view_formats: &[],
        texture_binding_view_dimension: None,
    }
}
