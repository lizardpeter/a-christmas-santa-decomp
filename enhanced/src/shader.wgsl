struct Globals {
    // x: units to clip space, y: same for y, zw: centre
    transform: vec4f,
    // x: 1 when the target converts to sRGB itself
    flags: vec4f,
}

@group(0) @binding(0) var<uniform> globals: Globals;
@group(1) @binding(0) var image: texture_2d<f32>;
@group(1) @binding(1) var smooth_sampler: sampler;

struct Vertex {
    @location(0) pos: vec2f,
    @location(1) uv: vec2f,
    @location(2) color: vec4f,
}

struct Pixel {
    @builtin(position) pos: vec4f,
    @location(0) uv: vec2f,
    @location(1) color: vec4f,
}

@vertex
fn vertex(v: Vertex) -> Pixel {
    var out: Pixel;
    out.pos = vec4f((v.pos - globals.transform.zw) * globals.transform.xy, 0.0, 1.0);
    out.uv = v.uv;
    out.color = v.color;
    return out;
}

// cubic B-spline: smooth, and never outside the range of its inputs
fn weights(t: f32) -> vec4f {
    let s = 1.0 - t;
    return vec4f(s * s * s, 3.0 * t * t * t - 6.0 * t * t + 4.0, 3.0 * s * s * s - 6.0 * s * s + 4.0, t * t * t) / 6.0;
}

fn slopes(t: f32) -> vec4f {
    let s = 1.0 - t;
    return vec4f(-s * s, 3.0 * t * t - 4.0 * t, -3.0 * s * s + 4.0 * s, t * t) / 2.0;
}

// Catmull-Rom: keeps lines as thin as one pixel
fn weights_sharp(t: f32) -> vec4f {
    let t2 = t * t;
    let t3 = t2 * t;
    return vec4f(-t3 + 2.0 * t2 - t, 3.0 * t3 - 5.0 * t2 + 2.0, -3.0 * t3 + 4.0 * t2 + t, t3 - t2) / 2.0;
}

fn curves(t: f32) -> vec4f {
    return vec4f(1.0 - t, 3.0 * t - 2.0, 1.0 - 3.0 * t, t);
}

fn fine_at(at: vec2f, size: vec2f) -> vec4f {
    let base = floor(at - 0.5);
    let t = at - 0.5 - base;
    let wx = weights_sharp(t.x);
    let wy = weights_sharp(t.y);
    let last = vec2i(size) - 1;
    var sum = vec4f(0.0);
    var low = vec4f(1.0);
    var high = vec4f(0.0);
    for (var y = 0; y < 4; y++) {
        for (var x = 0; x < 4; x++) {
            let c = textureLoad(image, clamp(vec2i(base) + vec2i(x - 1, y - 1), vec2i(0), last), 0);
            sum += c * wx[x] * wy[y];
            if x > 0 && x < 3 && y > 0 && y < 3 {
                low = min(low, c);
                high = max(high, c);
            }
        }
    }
    // this filter overshoots next to edges
    return clamp(sum, low, high);
}

// The art was drawn for 480 by 320, and plain enlarging would blur it. This finds which way the colours change here and how
// their change bends: on one side of an edge it bends up, on the other down. The colour is then taken from a little further
// to that side, so the step between the two becomes as narrow as the screen allows. It never goes past the place where the
// colours stop changing, so a thin line keeps its middle.
fn enlarged(uv: vec2f, size: vec2f, pixels: f32) -> vec4f {
    let at = uv * size;
    let base = floor(at - 0.5);
    let t = at - 0.5 - base;
    let wx = weights(t.x);
    let wy = weights(t.y);
    let dx = slopes(t.x);
    let dy = slopes(t.y);
    let cx = curves(t.x);
    let cy = curves(t.y);
    let last = vec2i(size) - 1;
    var gx = vec4f(0.0);
    var gy = vec4f(0.0);
    var gxx = vec4f(0.0);
    var gyy = vec4f(0.0);
    var gxy = vec4f(0.0);
    for (var y = 0; y < 4; y++) {
        for (var x = 0; x < 4; x++) {
            let c = textureLoad(image, clamp(vec2i(base) + vec2i(x - 1, y - 1), vec2i(0), last), 0);
            gx += c * dx[x] * wy[y];
            gy += c * wx[x] * dy[y];
            gxx += c * cx[x] * wy[y];
            gyy += c * wx[x] * cy[y];
            gxy += c * dx[x] * dy[y];
        }
    }

    // the direction in which all channels together change most
    let xx = dot(gx, gx);
    let yy = dot(gy, gy);
    let xy = dot(gx, gy);
    let half = (xx - yy) * 0.5;
    let root = sqrt(half * half + xy * xy);
    var way = select(vec2f(xy, root - half), vec2f(root + half, xy), half > 0.0);
    let length_ = length(way);
    if length_ < 1e-7 {
        return fine_at(at, size);
    }
    way = way / length_;
    let slope = gx * way.x + gy * way.y;
    let steep = max(length(slope), 1e-5);
    let bend = dot(gxx * way.x * way.x + gyy * way.y * way.y + 2.0 * gxy * way.x * way.y, slope) / steep;
    // distance from the middle of the edge, and from the next place where nothing changes, in pixels of the image
    let from_edge = -0.45 * bend / steep;
    let to_rest = steep / max(abs(bend), 1e-5);
    // soft gradients have no edge to restore
    let shift = clamp(from_edge * pixels, -1.0, 1.0) * min(to_rest, 0.9) * smoothstep(0.02, 0.08, steep);
    return fine_at(at + way * shift, size);
}

// Makes the enlarged copy of an image, once.
@fragment
fn enlarge(p: Pixel) -> @location(0) vec4f {
    let size = vec2f(textureDimensions(image));
    let pixels = 1.0 / max(length(dpdx(p.uv * size)), 0.0001);
    let c = enlarged(p.uv, size, pixels);
    return vec4f(min(c.rgb, c.aaa), c.a);
}

@fragment
fn fragment(p: Pixel) -> @location(0) vec4f {
    var c = textureSample(image, smooth_sampler, p.uv) * vec4f(p.color.rgb * p.color.a, p.color.a);
    // less than one step of an 8-bit colour: hides the steps of enlarged gradients, leaves plain areas alone
    let noise = fract(52.9829189 * fract(dot(p.pos.xy, vec2f(0.06711056, 0.00583715)))) - 0.5;
    c = vec4f(clamp(c.rgb + noise * 0.98 / 255.0, vec3f(0.0), c.aaa), c.a);
    if globals.flags.x > 0.5 {
        c = vec4f(pow(c.rgb, vec3f(2.2)), c.a);
    }
    return c;
}
