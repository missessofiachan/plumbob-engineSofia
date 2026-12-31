// What the ambient, season and atmosphere passes share about the lot under a screen pixel: its position from the
// lot's depth and the terrain's, and the indoor mask. Include after the samplers depthMap, groundMap and indoorMap and
// ambientUniforms.glsl.

const float DEPTH_UNIT = 27.712813;  // 32 cos 30°: scene pixels along the view axis per unit of x + y
const vec3 WORLD_UP = vec3(0.0, -0.8660254, 0.5);
const vec3 WORLD_TOWARD = vec3(0.0, 0.5, 0.8660254);

vec4 positionAt(vec2 pixel) {
    ivec2 ip = clamp(ivec2(floor(pixel)), ivec2(0), max(ivec2(ambient.extent.xy) - 1, ivec2(0)));
    vec2 scene = (vec2(ip) + 0.5 - ambient.view.xy) / ambient.view.z;
    float depth = texelFetch(depthMap, ip, 0).r;
    if (depth < 1.0) return vec4(scene, (0.62 - depth) / 0.003 * DEPTH_UNIT, 0.0);
    float ground = texelFetch(groundMap, ip, 0).r;
    if (ground < 1.0) return vec4(scene, ((0.62 - ground) / 0.003 + ambient.view.w) * DEPTH_UNIT, 0.5);
    return vec4(scene, -1.0e5, 1.0);
}

float closeSpritePinholesDepth(ivec2 fullPx, float rawDepth, float scale, ivec2 limitPx) {
    int s1 = max(1, int(round(scale * 0.55)));
    int s2 = max(2, int(round(scale * 1.15)));
    float dL2 = min(
        texelFetch(depthMap, clamp(fullPx - ivec2(s1, 0), ivec2(0), limitPx), 0).r,
        texelFetch(depthMap, clamp(fullPx - ivec2(s2, 0), ivec2(0), limitPx), 0).r);
    if (rawDepth >= 1.0 && dL2 >= 1.0) return rawDepth;
    float dR2 = min(
        texelFetch(depthMap, clamp(fullPx + ivec2(s1, 0), ivec2(0), limitPx), 0).r,
        texelFetch(depthMap, clamp(fullPx + ivec2(s2, 0), ivec2(0), limitPx), 0).r);
    if (rawDepth >= 1.0 && (dR2 >= 1.0 || abs(dL2 - dR2) >= 0.0018)) return rawDepth;
    float dU2 = min(
        texelFetch(depthMap, clamp(fullPx - ivec2(0, s1), ivec2(0), limitPx), 0).r,
        texelFetch(depthMap, clamp(fullPx - ivec2(0, s2), ivec2(0), limitPx), 0).r);
    float dD2 = min(
        texelFetch(depthMap, clamp(fullPx + ivec2(0, s1), ivec2(0), limitPx), 0).r,
        texelFetch(depthMap, clamp(fullPx + ivec2(0, s2), ivec2(0), limitPx), 0).r);
    if (rawDepth >= 1.0) {
        if (max(dU2, dD2) < 1.0 && abs(dU2 - dD2) < 0.0018) {
            return 0.25 * (dL2 + dR2 + dU2 + dD2);
        }
        return rawDepth;
    }
    float dNW = texelFetch(depthMap, clamp(fullPx + ivec2(-s1, -s1), ivec2(0), limitPx), 0).r;
    float dSE = texelFetch(depthMap, clamp(fullPx + ivec2( s1,  s1), ivec2(0), limitPx), 0).r;
    float dNE = texelFetch(depthMap, clamp(fullPx + ivec2( s1, -s1), ivec2(0), limitPx), 0).r;
    float dSW = texelFetch(depthMap, clamp(fullPx + ivec2(-s1,  s1), ivec2(0), limitPx), 0).r;
    float bridge = min(
        min(max(dL2, dR2), max(dU2, dD2)),
        min(max(dNW, dSE), max(dNE, dSW)));
    return (bridge < 1.0 && rawDepth - bridge > 0.00035) ? bridge : rawDepth;
}

float receiverDepth(ivec2 pixel, ivec2 limit, int kind, bool onSnow, inout vec4 centre) {
    float depth = texelFetch(depthMap, pixel, 0).r;
    if (centre.w > 0.25 && kind == 2)
        depth = texelFetch(groundMap, pixel, 0).r - 0.003 * ambient.view.w;
    else if (!onSnow && kind != 1)
        depth = closeSpritePinholesDepth(pixel, depth, ambient.view.z, limit);
    if (depth < 1.0) {
        centre.z = (0.62 - depth) / 0.003 * DEPTH_UNIT;
        centre.w = 0.0;
    }
    return depth;
}

vec3 wrappedNormal(vec3 n) {
    return normalize(mix(n, vec3(0.0, 0.0, 1.0), 0.25));
}

float spriteFlatness(vec2 pixel, float hereZ, float scale) {
    float sxz = 0.0, sxx = 0.0;
    float hxz = 0.0, hxx = 0.0;
    for (int i = -3; i <= 3; i++) {
        if (i == 0) continue;
        float off = 2.0 * float(i);
        vec4 v = positionAt(pixel + vec2(0.0, off * scale));
        if (v.w < 0.25) {
            float dz = lotPoint(v.xy, v.z / DEPTH_UNIT, false, ambient.frame.xy).z - hereZ;
            float w = 1.0 - smoothstep(0.10, 0.18, abs(dz));
            sxz += w * off * dz;
            sxx += w * off * off;
        }
        vec4 h = positionAt(pixel + vec2(off * scale, 0.0));
        if (h.w < 0.25) {
            float dz = lotPoint(h.xy, h.z / DEPTH_UNIT, false, ambient.frame.xy).z - hereZ;
            float w = 1.0 - smoothstep(0.10, 0.18, abs(dz));
            hxz += w * off * dz;
            hxx += w * off * off;
        }
    }
    float slope = 40.0 * max(abs(sxz) / max(sxx, 8.0), abs(hxz) / max(hxx, 8.0));
    return 1.0 - smoothstep(0.35, 0.70, slope);
}

float groundAt(vec2 pixel) {
    ivec2 ip = clamp(ivec2(floor(pixel)), ivec2(0), max(ivec2(ambient.extent.xy) - 1, ivec2(0)));
    float ground = texelFetch(groundMap, ip, 0).r;
    return ground < 1.0 ? ((0.62 - ground) / 0.003 + ambient.view.w) * DEPTH_UNIT : -1.0e5;
}

vec3 snowSurfaceOffset(vec4 lift) {
    return lift.z > 0.5 ? vec3(1.25, 1.25, 1.0) * lift.y : vec3(0.0);
}

vec3 snowLampLight(vec3 light, float coverage) {
    float peak = max(light.r, max(light.g, light.b));
    if (peak <= 0.22 || coverage <= 0.001) return light;
    float excess = peak - 0.22;
    float compressed = 0.22 + excess / (1.0 + 2.8 * excess);
    return light * mix(1.0, compressed / peak, smoothstep(0.001, 0.35, coverage));
}

vec3 groundLampNormal(vec2 pixel, vec3 fallback) {
    float scale = max(ambient.view.z, 0.25);
    float radius = max(2.0, round(12.0 * scale));
    vec2 h = vec2(radius, 0.0);
    float l = groundAt(pixel - h);
    float r = groundAt(pixel + h);
    float u = groundAt(pixel - h.yx);
    float d = groundAt(pixel + h.yx);
    if (min(min(l, r), min(u, d)) < -1e4) return fallback;
    return normalize(vec3(l - r, u - d, 2.0 * radius / scale));
}

int indoorBandH(ivec2 size) {
    if (size.x <= 1) return 1;
    int orient = int(ambient.clouds.z + 0.5);
    int hTiles = (orient & 1) == 0 ? int(ambient.drift.w + 0.5) : int(ambient.drift.z + 0.5);
    int margin = int(ambient.frame.w + 0.5);
    return hTiles > 0 ? hTiles + 2 * margin : size.x;
}

int indoorStories(ivec2 size, int bandH) {
    return size.x <= 1 ? 2 : max(1, size.y / (2 * bandH));
}

int indoorStories() {
    ivec2 size = textureSize(indoorMap, 0);
    return indoorStories(size, indoorBandH(size));
}

// PackIndoorCells stores rooms, elevations, floor parts and column flags, then walls, fences and window masks.
const int HAS_DIAGONAL_ROOM = 1;
const int HAS_ROOM = 2;
const int HAS_WINDOW_EDGE = 4;
const int HAS_WALL = 8;

int structureDistance(ivec4 ground) {
    return ground.a >> 4;
}

bool clearSegment(ivec4 ground, vec2 delta) {
    return max(abs(delta.x), abs(delta.y)) + 1.01 < float(structureDistance(ground));
}

ivec4 indoorData(ivec2 at, int row, int width, int bandH) {
    if (width <= 1 || at.x < 0 || at.y < 0 || at.x >= width || at.y >= bandH) return ivec4(0);
    return ivec4(texelFetch(indoorMap, ivec2(at.x, at.y + row * bandH), 0) * 255.0 + 0.5);
}

ivec4 indoorCell(ivec2 at, int row) {
    ivec2 size = textureSize(indoorMap, 0);
    int bandH = indoorBandH(size);
    if (row < 0 || row >= indoorStories(size, bandH)) return ivec4(0);
    return indoorData(at, row, size.x, bandH);
}

int maskCatFast(ivec2 at, int cat, int row, ivec2 size, int bandH, int stories) {
    if (row < 0 || row >= stories) return 0;
    if (cat >= 3) return indoorData(at, stories + row, size.x, bandH)[cat - 3];
    return indoorData(at, row, size.x, bandH)[cat];
}

int cellRoom(ivec4 data, vec2 localU) {
    int room = data.r >> 1;
    int part = data.b & 7;
    if (room == 0 || part == 0) return room;
    vec2 toward = part == 1 ? vec2(1.0, -1.0) : part == 2 ? vec2(-1.0, 1.0) : part == 3 ? vec2(-1.0) : vec2(1.0);
    return dot(localU - 0.5, toward) >= 0.0 ? room : 0;
}

int rayRoom(ivec2 cell, ivec4 ground, int row, vec2 localU) {
    if (ground.g == 0 || (ground.a & HAS_ROOM) == 0) return 0;
    return cellRoom(row == 0 ? ground : indoorCell(cell, row), localU);
}

int effectiveRoomAt(ivec2 cell, int row, vec2 localU) {
    return cellRoom(indoorCell(cell, row), localU);
}

// Category 4 marks windows on a cell's low-x (0x40) and low-y (0x80) edges; category 0 bit 0 is a window in a diagonal wall.
bool windowEdge(ivec2 from, ivec2 to, int row, ivec2 size, int bandH, int stories) {
    int bit = from.x != to.x ? 0x40 : 0x80;
    return (maskCatFast(max(from, to), 4, row, size, bandH, stories) & bit) != 0;
}

bool nearWindow(ivec2 at, vec2 u, int row, ivec2 size, int bandH, int stories) {
    const float REACH = 0.22;
    int here = maskCatFast(at, 4, row, size, bandH, stories);
    if (u.x < REACH && (here & 0x40) != 0) return true;
    if (u.y < REACH && (here & 0x80) != 0) return true;
    if (u.x > 1.0 - REACH && (maskCatFast(at + ivec2(1, 0), 4, row, size, bandH, stories) & 0x40) != 0) return true;
    if (u.y > 1.0 - REACH && (maskCatFast(at + ivec2(0, 1), 4, row, size, bandH, stories) & 0x80) != 0) return true;
    if (abs(u.x - u.y) >= REACH && abs(u.x + u.y - 1.0) >= REACH) return false;
    return (maskCatFast(at, 0, row, size, bandH, stories) & 1) != 0;
}

int maskCatAt(ivec2 at, int cat, int row) {
    ivec2 size = textureSize(indoorMap, 0);
    int bandH = indoorBandH(size);
    int stories = indoorStories(size, bandH);
    return maskCatFast(at, cat, row, size, bandH, stories);
}

float floorHeight(int code, int row, float fallback) {
    return code == 0 ? fallback : ambient.contact.w + float(row) * STORY_HEIGHT + float(code - 1) / 8.0;
}

float floorAt(ivec2 at, int row, float fallback) {
    return floorHeight(maskCatAt(at, 1, row), row, fallback);
}

float wallBase(int a, int b) {
    return floorHeight(max(a, b), 0, ambient.contact.w);
}

float wallFloorAt(ivec2 cell, ivec2 to, int row, float base0) {
    if (row == 0) return base0;
    int code = max(maskCatAt(cell, 1, row), maskCatAt(to, 1, row));
    return floorHeight(code, row, base0 + float(row) * STORY_HEIGHT);
}

const float ROOM_BLEND_RADIUS = 0.10;

vec3 builtWallPoint(vec2 sceneXY, float key, vec2 n) {
    vec3 shifted = lotPoint(sceneXY, key + 0.14, false, ambient.frame.xy);
    vec2 at = shifted.xy + ambient.frame.w;
    vec2 snapped = at;
    if (abs(n.x) > 0.9) snapped.x = floor(at.x + 0.5);
    else if (abs(n.y) > 0.9) snapped.y = floor(at.y + 0.5);
    else snapped += 0.5 * (floor(at.x + at.y + 0.5) - (at.x + at.y));
    if (length(snapped - at) > 0.25) snapped = at;
    vec2 joint = floor(snapped + 0.5);
    vec2 delta = snapped - joint;
    if (max(n.x, n.y) > 0.9 && max(abs(delta.x), abs(delta.y)) < ROOM_BLEND_RADIUS) {
        ivec2 cell = ivec2(joint);
        ivec2 face = ivec2(round(n));
        float base0 = wallBase(maskCatAt(cell, 1, 0), maskCatAt(cell - face, 1, 0));
        int row = clamp(int(floor((shifted.z - base0) / STORY_HEIGHT)), 0, indoorStories() - 1);
        const int LOW_XY_WALLS = 0x01 | 0x04;
        if ((maskCatAt(cell, 3, row) & LOW_XY_WALLS) == LOW_XY_WALLS)
            snapped += (ROOM_BLEND_RADIUS - delta) * vec2(face.yx);
    }
    return vec3(snapped + n * 0.035 - ambient.frame.w, shifted.z);
}

float foundationFenceAO(vec3 here, vec2 normal, float groundZ) {
    vec2 at = here.xy + ambient.frame.w;
    ivec2 post = ivec2(floor(at + 0.5));
    vec2 delta = at - vec2(post);
    float depthShift = dot(delta, normal) / (normal.x + normal.y);
    vec2 offset = delta - depthShift;
    float dist = length(offset);
    const float REACH = 0.26;
    if (dist >= REACH) return 0.0;

    bool diagonal = min(normal.x, normal.y) > 0.5;
    int outward = diagonal ? 0x05 : normal.x > 0.5 ? 0x04 : 0x01;
    int fences = maskCatAt(post, 4, 0);
    if ((fences & (outward | 0x10)) == 0) return 0.0;
    ivec2 slab = ivec2(floor(vec2(post) + offset - normal * 0.04));
    if ((maskCatAt(slab, 2, 0) & 0x08) == 0) return 0.0;
    float z = here.z - 0.8 * depthShift;
    if (z > floorAt(slab, 0, groundZ) + 0.02) return 0.0;

    float base = floorAt(post, 0, groundZ);
    float height = z - base;
    float coverage = smoothstep(-0.06, 0.02, height) * (1.0 - smoothstep(1.02, 1.18, height));
    float soft = 1.0 - dist / REACH;
    return coverage * (0.36 * exp(-dist / 0.055) + 0.24 * soft * soft) * (1.0 - smoothstep(0.16, REACH, dist));
}

float indoors(vec3 lot) {
    ivec2 mSize = textureSize(indoorMap, 0);
    int bandH = indoorBandH(mSize);
    int stories = indoorStories(mSize, bandH);
    vec2 cell = lot.xy + ambient.frame.w - 0.5;
    ivec2 base = ivec2(floor(cell));
    vec2 f = clamp((fract(cell) - 0.5) / (2.0 * ROOM_BLEND_RADIUS) + 0.5, 0.0, 1.0);
    float sum = 0.0;
    for (int i = 0; i < 4; i++) {
        float weight = ((i & 1) == 1 ? f.x : 1.0 - f.x) * ((i >> 1) == 1 ? f.y : 1.0 - f.y);
        ivec2 at = base + ivec2(i & 1, i >> 1);
        ivec4 data = indoorData(at, 0, mSize.x, bandH);
        if (i == 0 && structureDistance(data) >= 2) return 0.0;
        int baseCode = data.g;
        if (baseCode == 0 || (data.a & HAS_ROOM) == 0) continue;
        float ground = ambient.contact.w + float(baseCode - 1) / 8.0;
        if (lot.z > ground + float(stories) * STORY_HEIGHT - 0.1) continue;
        if (lot.z < ground - 0.12) continue;
        int row = clamp(int(floor((lot.z - ground + 0.0999) / STORY_HEIGHT)), 0, stories - 1);
        if (row > 0) data = indoorData(at, row, mSize.x, bandH);
        if (data.r < 2) continue;
        int part = data.b & 7;
        if (part == 0) { sum += weight; continue; }
        vec2 toward = part == 1 ? vec2(1.0, -1.0) : part == 2 ? vec2(-1.0, 1.0) : part == 3 ? vec2(-1.0) : vec2(1.0);
        sum += weight * smoothstep(-0.06, 0.06, dot(lot.xy + ambient.frame.w - vec2(at) - 0.5, toward));
    }
    return sum;
}

// Lights what a tall indoor object raises past its ceiling as part of its room. LotRenderer.SurfaceInfo marks it.
vec3 roomPoint(vec3 lot, vec4 built) {
    if (built.a > 0.1 || built.r < 0.5) return lot;
    int row = int(built.g * 255.0 + 0.5);
    float base = floorAt(ivec2(floor(lot.xy + ambient.frame.w)), 0, ambient.contact.w);
    return vec3(lot.xy, min(lot.z, base + float(row + 1) * STORY_HEIGHT - 0.15));
}

// Smooth value noise over unit cells.
float valueNoise(vec2 q) {
    vec2 i = floor(q), f = fract(q);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash12(i), hash12(i + vec2(1, 0)), f.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), f.x), f.y);
}
// Camera tiles back to the lot's own tiles, so what is fixed to the lot (clouds, puddles) stays put when the camera turns.
vec2 lotSource(vec2 camera) {
    vec2 size = ambient.drift.zw;
    int orientation = int(ambient.clouds.z + 0.5);
    return orientation == 1 ? vec2(camera.y, size.y - camera.x)
         : orientation == 2 ? size - camera
         : orientation == 3 ? vec2(size.x - camera.y, camera.x) : camera;
}

bool inCellPart(int part, vec2 localU) {
    if (part == 0) return true;
    vec2 toward = part == 1 ? vec2(1.0, -1.0) : part == 2 ? vec2(-1.0, 1.0) : part == 3 ? vec2(-1.0) : vec2(1.0);
    return dot(localU - 0.5, toward) >= 0.0;
}
