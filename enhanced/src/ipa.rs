//! The original game file: a zip archive, and the PNG variant iPhone apps use. Nothing from it is in this repository.
use miniz_oxide::inflate::{decompress_to_vec, decompress_to_vec_zlib};
use std::{cell::RefCell, collections::HashMap, rc::Rc};

/// Premultiplied RGBA.
pub struct Image {
    pub w: u32,
    pub h: u32,
    pub rgba: Vec<u8>,
}

struct Entry {
    offset: usize,
    packed: usize,
    method: u16,
}

pub struct Ipa {
    data: Vec<u8>,
    files: HashMap<String, Entry>,
    images: RefCell<HashMap<String, Rc<Image>>>,
}

fn u16_at(d: &[u8], o: usize) -> Option<usize> {
    Some(u16::from_le_bytes(d.get(o..o + 2)?.try_into().ok()?) as usize)
}

fn u32_at(d: &[u8], o: usize) -> Option<usize> {
    Some(u32::from_le_bytes(d.get(o..o + 4)?.try_into().ok()?) as usize)
}

impl Ipa {
    pub fn open(data: Vec<u8>) -> Result<Ipa, String> {
        let files = directory(&data).ok_or("This is not an .ipa file, or it is damaged.")?;
        let ipa = Ipa { data, files, images: RefCell::default() };
        if !ipa.has("side_char_body.png") || !ipa.has("BGM_GAME.mp3") {
            return Err("This is not A Christmas Santa.".into());
        }
        Ok(ipa)
    }

    /// Holds nothing, for the page that asks for the file.
    pub fn empty() -> Ipa {
        Ipa { data: Vec::new(), files: HashMap::new(), images: RefCell::default() }
    }

    pub fn has(&self, name: &str) -> bool {
        self.files.contains_key(name)
    }

    pub fn names(&self) -> impl Iterator<Item = &str> {
        self.files.keys().map(String::as_str)
    }

    pub fn read(&self, name: &str) -> Option<Vec<u8>> {
        let e = self.files.get(name)?;
        // the local header repeats the name and has an extra field of its own length
        let start = e.offset + 30 + u16_at(&self.data, e.offset + 26)? + u16_at(&self.data, e.offset + 28)?;
        let packed = self.data.get(start..start + e.packed)?;
        match e.method {
            0 => Some(packed.to_vec()),
            8 => decompress_to_vec(packed).ok(),
            _ => None,
        }
    }

    /// A decoded image. One that is missing or damaged is logged and replaced by a transparent pixel.
    pub fn image(&self, name: &str) -> Rc<Image> {
        if let Some(i) = self.images.borrow().get(name) {
            return i.clone();
        }
        let image = Rc::new(self.read(name).and_then(|d| decode_png(&d)).unwrap_or_else(|| {
            if name != "common_none.png" {
                log::error!("cannot read {name}");
            }
            Image { w: 1, h: 1, rgba: vec![0; 4] }
        }));
        self.images.borrow_mut().insert(name.to_string(), image.clone());
        image
    }

    pub fn size(&self, name: &str) -> (f32, f32) {
        let i = self.image(name);
        (i.w as f32, i.h as f32)
    }
}

/// File name (without folders) -> where its data is, from the zip's central directory.
fn directory(d: &[u8]) -> Option<HashMap<String, Entry>> {
    let end = (0..=d.len().checked_sub(22)?).rev().take(66_000).find(|&o| d[o..].starts_with(b"PK\x05\x06"))?;
    let (count, mut o) = (u16_at(d, end + 10)?, u32_at(d, end + 16)?);
    let mut files = HashMap::new();
    for _ in 0..count {
        if !d.get(o..)?.starts_with(b"PK\x01\x02") {
            return None;
        }
        let (name, extra, comment) = (u16_at(d, o + 28)?, u16_at(d, o + 30)?, u16_at(d, o + 32)?);
        let path = String::from_utf8_lossy(d.get(o + 46..o + 46 + name)?).into_owned();
        // folders below the app's own hold only OpenFeint's and Facebook's files
        if path.matches('/').count() == 2 && !path.ends_with('/') {
            let entry = Entry { offset: u32_at(d, o + 42)?, packed: u32_at(d, o + 20)?, method: u16_at(d, o + 10)? as u16 };
            files.insert(path.rsplit('/').next()?.to_string(), entry);
        }
        o += 46 + name + extra + comment;
    }
    Some(files)
}

/// 8-bit colour PNG without interlacing. Xcode stores them with blue and red swapped, premultiplied, and without the
/// zlib header, marked by a CgBI chunk.
fn decode_png(d: &[u8]) -> Option<Image> {
    if !d.starts_with(b"\x89PNG\r\n\x1a\n") {
        return None;
    }
    let (mut o, mut apple, mut idat) = (8, false, Vec::new());
    let (mut w, mut h, mut bpp) = (0usize, 0usize, 0usize);
    while o + 8 <= d.len() {
        let n = u32::from_be_bytes(d[o..o + 4].try_into().ok()?) as usize;
        let body = d.get(o + 8..o + 8 + n)?;
        match &d[o + 4..o + 8] {
            b"CgBI" => apple = true,
            b"IHDR" if n >= 13 => {
                w = u32::from_be_bytes(body[0..4].try_into().ok()?) as usize;
                h = u32::from_be_bytes(body[4..8].try_into().ok()?) as usize;
                bpp = match (body[8], body[9], body[12]) {
                    (8, 6, 0) => 4,
                    (8, 2, 0) => 3,
                    _ => return None,
                };
            }
            b"IDAT" => idat.extend_from_slice(body),
            b"IEND" => break,
            _ => {}
        }
        o += 12 + n;
    }
    if w == 0 || h == 0 || w > 8192 || h > 8192 {
        return None;
    }
    let mut raw = if apple { decompress_to_vec(&idat) } else { decompress_to_vec_zlib(&idat) }.ok()?;
    let stride = w * bpp;
    if raw.len() < (stride + 1) * h {
        return None;
    }
    let mut rgba = Vec::with_capacity(w * h * 4);
    for y in 0..h {
        let (above, rest) = raw.split_at_mut(y * (stride + 1));
        let above = if y > 0 { &above[(y - 1) * (stride + 1) + 1..] } else { &[] };
        let (filter, line) = (rest[0], &mut rest[1..stride + 1]);
        for i in 0..stride {
            let a = if i >= bpp { line[i - bpp] } else { 0 };
            let b = if y > 0 { above[i] } else { 0 };
            let c = if y > 0 && i >= bpp { above[i - bpp] } else { 0 };
            line[i] = line[i].wrapping_add(match filter {
                0 => 0,
                1 => a,
                2 => b,
                3 => ((a as u16 + b as u16) / 2) as u8,
                4 => {
                    let p = a as i32 + b as i32 - c as i32;
                    let (pa, pb, pc) = ((p - a as i32).abs(), (p - b as i32).abs(), (p - c as i32).abs());
                    if pa <= pb && pa <= pc {
                        a
                    } else if pb <= pc {
                        b
                    } else {
                        c
                    }
                }
                _ => return None,
            });
        }
        for p in line.chunks_exact(bpp) {
            let a = if bpp == 4 { p[3] } else { 255 };
            if apple {
                rgba.extend_from_slice(&[p[2], p[1], p[0], a]);
            } else {
                rgba.extend(p[..3].iter().map(|&v| ((v as u16 * a as u16 + 127) / 255) as u8));
                rgba.push(a);
            }
        }
    }
    Some(Image { w: w as u32, h: h as u32, rgba })
}
