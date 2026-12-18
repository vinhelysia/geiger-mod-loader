local ModAPI = ...
local MOD_ID = "world_terrain_blend"
local unpack = table.unpack or unpack

local ASSETS = {
    ["image/world_terrain_blend/urban_lot.png"] = "assets/urban_lot.png",
    ["image/world_terrain_blend/earth_lot.png"] = "assets/earth_lot.png",
    ["image/world_terrain_blend/moss_lot.png"] = "assets/moss_lot.png",
    ["image/world_terrain_blend/road_verge.png"] = "assets/road_verge.png",
}

if ModAPI and type(ModAPI.registerAssets) == "function" then
    ModAPI.registerAssets(MOD_ID, ASSETS)
end

local function detectAutoQuality()
    local platform = ""
    local renderer = ""
    if type(system) == "table" and type(system.getInfo) == "function" then
        local okP, pname = pcall(system.getInfo, "platformName")
        if okP and type(pname) == "string" then
            platform = string.lower(pname)
        end
        local okR, gl = pcall(system.getInfo, "GL_RENDERER")
        if okR and type(gl) == "string" then
            renderer = string.lower(gl)
        end
    end
    if string.find(platform, "android", 1, true) ~= nil
        or string.find(platform, "ios", 1, true) ~= nil
        or platform == "iphone os"
    then
        return "lite"
    end
    if string.find(renderer, "intel", 1, true) ~= nil
        or string.find(renderer, "mali", 1, true) ~= nil
        or string.find(renderer, "adreno", 1, true) ~= nil
        or string.find(renderer, "powervr", 1, true) ~= nil
    then
        return "lite"
    end
    return "high"
end

local QUALITY_SOURCE = "default"

local function resolveQualityTier()
    local requested = "auto"
    if type(os) == "table" and type(os.getenv) == "function" then
        local okEnv, envQ = pcall(os.getenv, "DAYR_WTB_QUALITY")
        if okEnv and type(envQ) == "string" then
            envQ = string.lower(envQ)
            if envQ == "auto" or envQ == "high" or envQ == "lite" or envQ == "vanilla" then
                QUALITY_SOURCE = "env"
                if envQ ~= "auto" then
                    return envQ, envQ
                end
                return detectAutoQuality(), envQ
            end
        end
    end
    if type(ModAPI) == "table" and type(ModAPI.loadData) == "function" then
        local okData, data = pcall(ModAPI.loadData, MOD_ID, { quality = "auto" })
        if okData and type(data) == "table" and type(data.quality) == "string" then
            local q = string.lower(data.quality)
            if q == "auto" or q == "high" or q == "lite" or q == "vanilla" then
                requested = q
                QUALITY_SOURCE = "moddata"
            end
        end
    end
    if requested ~= "auto" then
        return requested, requested
    end
    return detectAutoQuality(), requested
end

local QUALITY_TIER, QUALITY_REQUESTED = resolveQualityTier()

local state = {
    version = "1.0.2",
    quality = QUALITY_TIER,
    qualityRequested = QUALITY_REQUESTED,
    shadersRegistered = false,
    tileShaderError = nil,
    liteShaderError = nil,
    cityShaderError = nil,
    activeTileQuads = 0,
    activeCityGrounds = 0,
    activeMinilocSkirts = 0,
}

if type(ModAPI) == "table" and type(ModAPI.log) == "function" then
    pcall(ModAPI.log, string.format("world_terrain_blend: quality=%s (requested=%s, source=%s)", QUALITY_TIER, QUALITY_REQUESTED, QUALITY_SOURCE))
end

local MAP_TILE_SHADER_DEF = {
    category = "filter",
    name = "worldTerrainTile",
    vertexData = {
        { name = "x", default = 0, index = 0 },
        { name = "y", default = 0, index = 1 },
        { name = "zoom", default = 1, index = 2 },
        { name = "relief", default = 0.95, index = 3 },
    },
    fragment = [[
#define cv1 0.0625
#define grid_n 128.0
#define inv_grid 0.0078125
#define rand_value 43758.5453
#define pi 3.1416

const P_DEFAULT vec2 rand_vec1 = vec2(12.9898, 78.233);
const P_DEFAULT vec2 rand_vec2 = vec2(78233.0, 12989.0);

highp vec4 wtb_permute(highp vec4 x) {
    return mod(x * (x * 34.0 + 10.0), 289.0);
}

lowp float wtb_noise(highp vec2 P_in) {
    highp vec3 P = vec3(P_in.x * 0.5, P_in.y * 0.5, 1.5);
    highp vec3 Pi0 = floor(P);
    highp vec3 Pi1 = Pi0 + vec3(1.0);
    Pi0 = mod(Pi0, 289.0);
    Pi1 = mod(Pi1, 289.0);
    highp vec3 Pf0 = fract(P);
    highp vec3 Pf1 = Pf0 - vec3(1.0);
    highp vec4 ixy = wtb_permute(wtb_permute(vec4(Pi0.x, Pi1.x, Pi0.x, Pi1.x)) + vec4(Pi0.y, Pi0.y, Pi1.y, Pi1.y));
    highp vec4 gx0 = wtb_permute(ixy + Pi0.zzzz) * (1.0 / 7.0);
    highp vec4 gy0 = fract(floor(gx0) * (1.0 / 7.0)) - 0.5;
    gx0 = fract(gx0);
    highp vec4 gz0 = vec4(0.5) - abs(gx0) - abs(gy0);
    highp vec4 sz0 = step(gz0, vec4(0.0));
    gx0 -= sz0 * (step(0.0, gx0) - 0.5);
    gy0 -= sz0 * (step(0.0, gy0) - 0.5);
    highp vec3 g000 = vec3(gx0.x, gy0.x, gz0.x);
    highp vec3 g100 = vec3(gx0.y, gy0.y, gz0.y);
    highp vec3 g010 = vec3(gx0.z, gy0.z, gz0.z);
    highp vec3 g110 = vec3(gx0.w, gy0.w, gz0.w);
    gx0 = wtb_permute(ixy + Pi1.zzzz) * (1.0 / 7.0);
    gy0 = fract(floor(gx0) * (1.0 / 7.0)) - 0.5;
    gx0 = fract(gx0);
    gz0 = vec4(0.5) - abs(gx0) - abs(gy0);
    sz0 = step(gz0, vec4(0.0));
    gx0 -= sz0 * (step(0.0, gx0) - 0.5);
    gy0 -= sz0 * (step(0.0, gy0) - 0.5);
    highp vec3 g001 = vec3(gx0.x, gy0.x, gz0.x);
    highp vec3 g101 = vec3(gx0.y, gy0.y, gz0.y);
    highp vec3 g011 = vec3(gx0.z, gy0.z, gz0.z);
    highp vec3 g111 = vec3(gx0.w, gy0.w, gz0.w);
    P = Pf0 * Pf0 * Pf0 * (Pf0 * (Pf0 * 6.0 - 15.0) + 10.0);
    highp vec4 n_z = mix(
        vec4(dot(g000, Pf0), dot(g100, vec3(Pf1.x, Pf0.yz)), dot(g010, vec3(Pf0.x, Pf1.y, Pf0.z)), dot(g110, vec3(Pf1.xy, Pf0.z))),
        vec4(dot(g001, vec3(Pf0.xy, Pf1.z)), dot(g101, vec3(Pf1.x, Pf0.y, Pf1.z)), dot(g011, vec3(Pf0.x, Pf1.yz)), dot(g111, Pf1)),
        P.z
    );
    highp vec2 n_yz = mix(n_z.xy, n_z.zw, P.y);
    return mix(n_yz.x, n_yz.y, P.x) * 2.2;
}

lowp vec4 wtb_desaturate(lowp vec3 color, lowp float factor) {
    lowp vec3 lum = vec3(0.299, 0.587, 0.114);
    lowp vec3 gray = vec3(dot(lum, color));
    return vec4(mix(color, gray, factor), 1.0);
}

lowp float wtb_cellClass(lowp vec3 tv3) {
    // Groups continuous mural tilesets vs blendable ground terrains:
    // 1.0 = Forest/Swamp mural, 2.0 = Mountain mural, 3.0 = Water, 4.0 = Road/Urban, 0.0 = Steppe/Soil
    lowp float id = (tv3.x <= 2.0) ? tv3.y : tv3.x;
    if (id >= 80.0 && id <= 141.0) { return 1.0; }
    if (id >= 144.0 && id <= 176.0) { return 1.0; }
    if (id >= 208.0) { return 2.0; }
    if (id >= 192.0 && id <= 207.0) { return 3.0; }
    if ((id >= 177.0 && id <= 191.0) || (id >= 41.0 && id <= 47.0) || id == 19.0 || id == 20.0 || id == 26.0 || id == 27.0) { return 4.0; }
    return 0.0;
}

highp vec2 wtb_tri01(highp vec2 v) {
    return vec2(1.0) - abs(mod(v, 2.0) - vec2(1.0));
}

lowp vec4 wtb_sampleCell(highp vec2 cellCoord, highp vec2 gridExact, lowp float zoom2) {
    highp vec2 cellUV = clamp((cellCoord + vec2(0.5)) * inv_grid, 0.00390625, 0.99609375);
    highp vec2 tv1 = clamp(wtb_tri01(gridExact - cellCoord) * cv1, 0.0008, cv1 - 0.0008);
    highp vec2 rand_coord = cellCoord;
    lowp vec4 tv2 = texture2D(CoronaSampler0, cellUV);
    lowp vec3 tv3 = ceil(tv2.rgb * 255.0) + 1.0;
    tv3.xyz = min(tv3.xyz, 256.0);
    lowp vec3 tv4 = tv3.rgb * cv1;
    lowp float cls = wtb_cellClass(tv3);
    lowp vec3 col;
    if (tv3.x <= 2.0) {
        lowp vec4 decor = texture2D(CoronaSampler1, vec2(
            ((tv3.z - 16.0 * floor(tv4.z - cv1)) * cv1 + abs((tv3.x - 1.0) * cv1 - tv1.x)) - cv1,
            ceil(tv4.z) * cv1 + tv1.y - cv1
        ));
        lowp vec4 base = texture2D(CoronaSampler1, vec2(
            ((tv3.y - 16.0 * floor(tv4.y - cv1)) * cv1 + tv1.x) - cv1,
            ceil(tv4.y) * cv1 + tv1.y - cv1
        ));
        col = decor.rgb * zoom2 + base.rgb * (1.0 - decor.a * zoom2);
    } else {
        col = texture2D(CoronaSampler1, vec2(
            ((tv3.x - 16.0 * floor(tv4.x - cv1)) * cv1 + tv1.x) - cv1,
            ceil(tv4.x) * cv1 + tv1.y - cv1
        )).rgb;
        if (tv2.y < 1.0) {
            lowp float rX = ceil(fract(sin(dot(rand_coord, rand_vec1)) * rand_value) - 0.5);
            lowp float rY = ceil(fract(sin(dot(rand_coord, rand_vec2)) * rand_value) - 0.5);
            col = mix(
                col,
                texture2D(CoronaSampler1, vec2(ceil(tv4.y) * cv1 + tv1.x - cv1, tv1.y + cv1)).rgb,
                texture2D(CoronaSampler1, vec2(
                    (tv3.y - 16.0 * floor(tv4.y - cv1)) * cv1 + tv1.x * 0.5 + cv1 * 0.5 * rX - cv1,
                    tv1.y * 0.5 + cv1 * 0.5 * rY
                )).r
            );
            if (tv2.z < 1.0) {
                col = mix(
                    col,
                    texture2D(CoronaSampler1, vec2(ceil(tv4.z) * cv1 + tv1.x - cv1, tv1.y + cv1)).rgb,
                    texture2D(CoronaSampler1, vec2(
                        (tv3.z - 16.0 * floor(tv4.z - cv1)) * cv1 + tv1.x * 0.5 + cv1 * 0.5 * rX - cv1,
                        tv1.y * 0.5 + cv1 * 0.5 * rY
                    )).r
                );
            }
        }
    }
    return vec4(col, cls);
}

P_COLOR vec4 FragmentKernel(P_UV vec2 texCoord) {
    highp vec2 worldPos = vec2(CoronaVertexUserData.x, CoronaVertexUserData.y) + texCoord;
    lowp float zoom = CoronaVertexUserData.z;
    lowp float zoom2 = zoom * zoom;

    lowp float nCoarse = wtb_noise(worldPos * 140.0);
    lowp float nDetail = wtb_noise(worldPos * 360.0 + vec2(17.3, 41.7));
    lowp float fbmWarp = clamp(nCoarse * 0.65 + nDetail * 0.35, -1.0, 1.0);

    // Taper noise displacement right at tile-quad outer 1-cell border so adjacent quads lock cleanly
    lowp float bDist = min(min(texCoord.x, 1.0 - texCoord.x), min(texCoord.y, 1.0 - texCoord.y));
    lowp float edgeFade = smoothstep(0.0, 0.015625, bDist);

    highp vec2 gridExact = texCoord * grid_n;

    // Domain-warped sample grid for 4-neighbor organic terrain boundaries
    highp vec2 noiseVec = vec2(fbmWarp, wtb_noise(worldPos * 175.0 + vec2(53.1, 19.7))) * (0.42 * edgeFade);
    highp vec2 gCenter = gridExact - vec2(0.5) + noiseVec;
    highp vec2 i0 = floor(gCenter);
    highp vec2 f = clamp(gCenter - i0, 0.0, 1.0);

    highp vec2 i1 = i0 + vec2(1.0);
    highp vec2 i00 = i0;
    highp vec2 i10 = vec2(i1.x, i0.y);
    highp vec2 i01 = vec2(i0.x, i1.y);
    highp vec2 i11 = i1;

    lowp vec4 s00 = wtb_sampleCell(i00, gridExact, zoom2);
    lowp vec4 s10 = wtb_sampleCell(i10, gridExact, zoom2);
    lowp vec4 s01 = wtb_sampleCell(i01, gridExact, zoom2);
    lowp vec4 s11 = wtb_sampleCell(i11, gridExact, zoom2);

    // Keep continuous forest/mountain mural cells intact without ghost-blending neighboring tree paintings
    lowp vec4 selfRaw = wtb_sampleCell(floor(gridExact), gridExact, zoom2);
    lowp float allSameMural = step(0.5, selfRaw.a) * step(selfRaw.a, 2.5);
    if (allSameMural > 0.5 && abs(s00.a - s10.a) < 0.25 && abs(s00.a - s01.a) < 0.25 && abs(s00.a - s11.a) < 0.25) {
        s00.rgb = selfRaw.rgb;
        s10.rgb = selfRaw.rgb;
        s01.rgb = selfRaw.rgb;
        s11.rgb = selfRaw.rgb;
    }

    lowp float wx = smoothstep(0.08, 0.92, f.x);
    lowp float wy = smoothstep(0.08, 0.92, f.y);

    lowp vec3 topMix = mix(s00.rgb, s10.rgb, wx);
    lowp vec3 botMix = mix(s01.rgb, s11.rgb, wx);
    lowp vec3 blended = mix(topMix, botMix, wy);

    // Subtle olive-moss verge dust where urban pavement / roads meet outer soil or woodland
    lowp float hasUrban = max(
        max((abs(s00.a - 4.0) < 0.25) ? 1.0 : 0.0, (abs(s10.a - 4.0) < 0.25) ? 1.0 : 0.0),
        max((abs(s01.a - 4.0) < 0.25) ? 1.0 : 0.0, (abs(s11.a - 4.0) < 0.25) ? 1.0 : 0.0)
    );
    lowp float hasWild = max(
        max(step(s00.a, 2.5), step(s10.a, 2.5)),
        max(step(s01.a, 2.5), step(s11.a, 2.5))
    );
    lowp float vergeMask = hasUrban * hasWild * smoothstep(0.15, 0.85, abs(fbmWarp));
    blended = mix(blended, vec3(0.41, 0.39, 0.30), vergeMask * 0.14);

    lowp float noiseAbs = abs(nCoarse);
    lowp vec4 tex_1 = wtb_desaturate(
        blended + (1.0 - noiseAbs) * max(0.05 * zoom - 0.015, 0.005),
        noiseAbs * 0.18 + 0.14 * (1.0 - zoom2)
    );
    tex_1.rgb = mix(tex_1.rgb, tex_1.rgb * (1.0 + tex_1.rgb), noiseAbs * 0.24) * 0.92;
    tex_1.rgb *= CoronaVertexUserData.w + (1.0 - zoom) * (1.0 - CoronaVertexUserData.w)
        + abs(sin((noiseAbs + nCoarse * 0.5) * pi)) * (1.0 - CoronaVertexUserData.w) * zoom;

    return CoronaColorScale(tex_1);
}
]],
}

local MAP_TILE_LITE_SHADER_DEF = {
    category = "filter",
    name = "worldTerrainTileLite",
    vertexData = {
        { name = "x", default = 0, index = 0 },
        { name = "y", default = 0, index = 1 },
        { name = "zoom", default = 1, index = 2 },
        { name = "relief", default = 0.95, index = 3 },
    },
    fragment = [[
#define cv1 0.0625
#define grid_n 128.0
#define inv_grid 0.0078125
#define rand_value 43758.5453
#define pi 3.1416

const P_DEFAULT vec2 rand_vec1 = vec2(12.9898, 78.233);
const P_DEFAULT vec2 rand_vec2 = vec2(78233.0, 12989.0);

highp vec4 wtb_permute(highp vec4 x) {
    return mod(x * (x * 34.0 + 10.0), 289.0);
}

lowp float wtb_noise(highp vec2 P_in) {
    highp vec3 P = vec3(P_in.x * 0.5, P_in.y * 0.5, 1.5);
    highp vec3 Pi0 = floor(P);
    highp vec3 Pi1 = Pi0 + vec3(1.0);
    Pi0 = mod(Pi0, 289.0);
    Pi1 = mod(Pi1, 289.0);
    highp vec3 Pf0 = fract(P);
    highp vec3 Pf1 = Pf0 - vec3(1.0);
    highp vec4 ixy = wtb_permute(wtb_permute(vec4(Pi0.x, Pi1.x, Pi0.x, Pi1.x)) + vec4(Pi0.y, Pi0.y, Pi1.y, Pi1.y));
    highp vec4 gx0 = wtb_permute(ixy + Pi0.zzzz) * (1.0 / 7.0);
    highp vec4 gy0 = fract(floor(gx0) * (1.0 / 7.0)) - 0.5;
    gx0 = fract(gx0);
    highp vec4 gz0 = vec4(0.5) - abs(gx0) - abs(gy0);
    highp vec4 sz0 = step(gz0, vec4(0.0));
    gx0 -= sz0 * (step(0.0, gx0) - 0.5);
    gy0 -= sz0 * (step(0.0, gy0) - 0.5);
    highp vec3 g000 = vec3(gx0.x, gy0.x, gz0.x);
    highp vec3 g100 = vec3(gx0.y, gy0.y, gz0.y);
    highp vec3 g010 = vec3(gx0.z, gy0.z, gz0.z);
    highp vec3 g110 = vec3(gx0.w, gy0.w, gz0.w);
    gx0 = wtb_permute(ixy + Pi1.zzzz) * (1.0 / 7.0);
    gy0 = fract(floor(gx0) * (1.0 / 7.0)) - 0.5;
    gx0 = fract(gx0);
    gz0 = vec4(0.5) - abs(gx0) - abs(gy0);
    sz0 = step(gz0, vec4(0.0));
    gx0 -= sz0 * (step(0.0, gx0) - 0.5);
    gy0 -= sz0 * (step(0.0, gy0) - 0.5);
    highp vec3 g001 = vec3(gx0.x, gy0.x, gz0.x);
    highp vec3 g101 = vec3(gx0.y, gy0.y, gz0.y);
    highp vec3 g011 = vec3(gx0.z, gy0.z, gz0.z);
    highp vec3 g111 = vec3(gx0.w, gy0.w, gz0.w);
    P = Pf0 * Pf0 * Pf0 * (Pf0 * (Pf0 * 6.0 - 15.0) + 10.0);
    highp vec4 n_z = mix(
        vec4(dot(g000, Pf0), dot(g100, vec3(Pf1.x, Pf0.yz)), dot(g010, vec3(Pf0.x, Pf1.y, Pf0.z)), dot(g110, vec3(Pf1.xy, Pf0.z))),
        vec4(dot(g001, vec3(Pf0.xy, Pf1.z)), dot(g101, vec3(Pf1.x, Pf0.y, Pf1.z)), dot(g011, vec3(Pf0.x, Pf1.yz)), dot(g111, Pf1)),
        P.z
    );
    highp vec2 n_yz = mix(n_z.xy, n_z.zw, P.y);
    return mix(n_yz.x, n_yz.y, P.x) * 2.2;
}

lowp vec4 wtb_desaturate(lowp vec3 color, lowp float factor) {
    lowp vec3 lum = vec3(0.299, 0.587, 0.114);
    lowp vec3 gray = vec3(dot(lum, color));
    return vec4(mix(color, gray, factor), 1.0);
}

lowp float wtb_cellClass(lowp vec3 tv3) {
    lowp float id = (tv3.x <= 2.0) ? tv3.y : tv3.x;
    if (id >= 80.0 && id <= 141.0) { return 1.0; }
    if (id >= 144.0 && id <= 176.0) { return 1.0; }
    if (id >= 208.0) { return 2.0; }
    if (id >= 192.0 && id <= 207.0) { return 3.0; }
    if ((id >= 177.0 && id <= 191.0) || (id >= 41.0 && id <= 47.0) || id == 19.0 || id == 20.0 || id == 26.0 || id == 27.0) { return 4.0; }
    return 0.0;
}

highp vec2 wtb_tri01(highp vec2 v) {
    return vec2(1.0) - abs(mod(v, 2.0) - vec2(1.0));
}

lowp vec4 wtb_sampleCell(highp vec2 cellCoord, highp vec2 gridExact, lowp float zoom2) {
    highp vec2 cellUV = clamp((cellCoord + vec2(0.5)) * inv_grid, 0.00390625, 0.99609375);
    highp vec2 tv1 = clamp(wtb_tri01(gridExact - cellCoord) * cv1, 0.0008, cv1 - 0.0008);
    highp vec2 rand_coord = cellCoord;
    lowp vec4 tv2 = texture2D(CoronaSampler0, cellUV);
    lowp vec3 tv3 = ceil(tv2.rgb * 255.0) + 1.0;
    tv3.xyz = min(tv3.xyz, 256.0);
    lowp vec3 tv4 = tv3.rgb * cv1;
    lowp float cls = wtb_cellClass(tv3);
    lowp vec3 col;
    if (tv3.x <= 2.0) {
        lowp vec4 decor = texture2D(CoronaSampler1, vec2(
            ((tv3.z - 16.0 * floor(tv4.z - cv1)) * cv1 + abs((tv3.x - 1.0) * cv1 - tv1.x)) - cv1,
            ceil(tv4.z) * cv1 + tv1.y - cv1
        ));
        lowp vec4 base = texture2D(CoronaSampler1, vec2(
            ((tv3.y - 16.0 * floor(tv4.y - cv1)) * cv1 + tv1.x) - cv1,
            ceil(tv4.y) * cv1 + tv1.y - cv1
        ));
        col = decor.rgb * zoom2 + base.rgb * (1.0 - decor.a * zoom2);
    } else {
        col = texture2D(CoronaSampler1, vec2(
            ((tv3.x - 16.0 * floor(tv4.x - cv1)) * cv1 + tv1.x) - cv1,
            ceil(tv4.x) * cv1 + tv1.y - cv1
        )).rgb;
        if (tv2.y < 1.0) {
            lowp float rX = ceil(fract(sin(dot(rand_coord, rand_vec1)) * rand_value) - 0.5);
            lowp float rY = ceil(fract(sin(dot(rand_coord, rand_vec2)) * rand_value) - 0.5);
            col = mix(
                col,
                texture2D(CoronaSampler1, vec2(ceil(tv4.y) * cv1 + tv1.x - cv1, tv1.y + cv1)).rgb,
                texture2D(CoronaSampler1, vec2(
                    (tv3.y - 16.0 * floor(tv4.y - cv1)) * cv1 + tv1.x * 0.5 + cv1 * 0.5 * rX - cv1,
                    tv1.y * 0.5 + cv1 * 0.5 * rY
                )).r
            );
            if (tv2.z < 1.0) {
                col = mix(
                    col,
                    texture2D(CoronaSampler1, vec2(ceil(tv4.z) * cv1 + tv1.x - cv1, tv1.y + cv1)).rgb,
                    texture2D(CoronaSampler1, vec2(
                        (tv3.z - 16.0 * floor(tv4.z - cv1)) * cv1 + tv1.x * 0.5 + cv1 * 0.5 * rX - cv1,
                        tv1.y * 0.5 + cv1 * 0.5 * rY
                    )).r
                );
            }
        }
    }
    return vec4(col, cls);
}

P_COLOR vec4 FragmentKernel(P_UV vec2 texCoord) {
    highp vec2 worldPos = vec2(CoronaVertexUserData.x, CoronaVertexUserData.y) + texCoord;
    lowp float zoom = CoronaVertexUserData.z;
    lowp float zoom2 = zoom * zoom;

    // One noise call; the second warp axis is derived from world position and the sample.
    lowp float nCoarse = wtb_noise(worldPos * 140.0);
    lowp float fbmWarp = clamp(nCoarse, -1.0, 1.0);
    lowp float warpY = clamp(sin(worldPos.x * 47.3 + worldPos.y * 91.7 + nCoarse * 2.1), -1.0, 1.0);

    lowp float bDist = min(min(texCoord.x, 1.0 - texCoord.x), min(texCoord.y, 1.0 - texCoord.y));
    lowp float edgeFade = smoothstep(0.0, 0.015625, bDist);

    highp vec2 gridExact = texCoord * grid_n;
    highp vec2 noiseVec = vec2(fbmWarp, warpY) * (0.42 * edgeFade);
    highp vec2 gCenter = gridExact - vec2(0.5) + noiseVec;
    highp vec2 i0 = floor(gCenter);
    highp vec2 f = clamp(gCenter - i0, 0.0, 1.0);

    highp vec2 i1 = i0 + vec2(1.0);
    highp vec2 i00 = i0;
    highp vec2 i10 = vec2(i1.x, i0.y);
    highp vec2 i01 = vec2(i0.x, i1.y);
    highp vec2 i11 = i1;

    lowp vec4 s00 = wtb_sampleCell(i00, gridExact, zoom2);
    lowp vec4 s10 = wtb_sampleCell(i10, gridExact, zoom2);
    lowp vec4 s01 = wtb_sampleCell(i01, gridExact, zoom2);
    lowp vec4 s11 = wtb_sampleCell(i11, gridExact, zoom2);

    lowp float wx = smoothstep(0.08, 0.92, f.x);
    lowp float wy = smoothstep(0.08, 0.92, f.y);
    lowp vec3 topMix = mix(s00.rgb, s10.rgb, wx);
    lowp vec3 botMix = mix(s01.rgb, s11.rgb, wx);
    lowp vec3 blended = mix(topMix, botMix, wy);

    lowp float hasUrban = max(
        max((abs(s00.a - 4.0) < 0.25) ? 1.0 : 0.0, (abs(s10.a - 4.0) < 0.25) ? 1.0 : 0.0),
        max((abs(s01.a - 4.0) < 0.25) ? 1.0 : 0.0, (abs(s11.a - 4.0) < 0.25) ? 1.0 : 0.0)
    );
    lowp float hasWild = max(
        max(step(s00.a, 2.5), step(s10.a, 2.5)),
        max(step(s01.a, 2.5), step(s11.a, 2.5))
    );
    lowp float vergeMask = hasUrban * hasWild * smoothstep(0.15, 0.85, abs(fbmWarp));
    blended = mix(blended, vec3(0.41, 0.39, 0.30), vergeMask * 0.14);

    lowp float noiseAbs = abs(nCoarse);
    lowp vec4 tex_1 = wtb_desaturate(
        blended + (1.0 - noiseAbs) * max(0.05 * zoom - 0.015, 0.005),
        noiseAbs * 0.18 + 0.14 * (1.0 - zoom2)
    );
    tex_1.rgb = mix(tex_1.rgb, tex_1.rgb * (1.0 + tex_1.rgb), noiseAbs * 0.24) * 0.92;
    tex_1.rgb *= CoronaVertexUserData.w + (1.0 - zoom) * (1.0 - CoronaVertexUserData.w)
        + abs(sin((noiseAbs + nCoarse * 0.5) * pi)) * (1.0 - CoronaVertexUserData.w) * zoom;

    return CoronaColorScale(tex_1);
}
]],
}

local CITY_GROUND_SHADER_DEF = {
    category = "filter",
    name = "worldTerrainCity",
    vertexData = {
        { name = "textureSize", default = 10, index = 0 },
        { name = "borderSize", default = 0.5, index = 1 },
    },
    fragment = [[
P_DEFAULT vec3 wtb_olive = vec3(0.46, 0.43, 0.32);
P_DEFAULT vec2 wtb_center = vec2(0.5, 0.5);

P_DEFAULT float wtb_hash(P_DEFAULT vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

P_DEFAULT float wtb_vnoise(P_DEFAULT vec2 p) {
    P_DEFAULT vec2 i = floor(p);
    P_DEFAULT vec2 f = fract(p);
    P_DEFAULT vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(wtb_hash(i), wtb_hash(i + vec2(1.0, 0.0)), u.x),
        mix(wtb_hash(i + vec2(0.0, 1.0)), wtb_hash(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

P_COLOR vec4 FragmentKernel(P_UV vec2 texCoord) {
    P_DEFAULT float textureSize = max(1.0, CoronaVertexUserData.x);
    P_DEFAULT float borderSize = CoronaVertexUserData.y;

    P_DEFAULT float n1 = wtb_vnoise(texCoord * 9.0 + vec2(3.1, 7.4));
    P_DEFAULT float n2 = wtb_vnoise(texCoord * 21.0 + vec2(11.7, 2.3));
    P_DEFAULT float fbm = n1 * 0.65 + n2 * 0.35 - 0.5;

    P_DEFAULT float dist1 = distance(texCoord, wtb_center) * 2.0 + fbm * (0.28 + 0.14 * borderSize);
    P_COLOR vec4 texel = texture2D(CoronaSampler0, fract(texCoord * textureSize));

    // Feather smoothly from city interior into olive steppe soil with zero dark outline ring
    P_DEFAULT float innerMix = 1.0 - smoothstep(0.42, 0.88, dist1);
    P_DEFAULT float outAlpha = 1.0 - smoothstep(0.60, 0.98, dist1);

    P_COLOR vec4 base;
    base.rgb = mix(wtb_olive * (0.94 + fbm * 0.18), texel.rgb, innerMix);
    base.a = outAlpha * 0.88;
    base.rgb *= base.a;
    return CoronaColorScale(base);
}
]],
}

local shaderDefsAttempted = false
local function registerShaders()
    if state.shadersRegistered then
        return true
    end
    if type(graphics) ~= "table" or type(graphics.defineEffect) ~= "function" then
        return false
    end
    if shaderDefsAttempted then
        return false
    end
    shaderDefsAttempted = true
    local ok1, err1 = pcall(graphics.defineEffect, MAP_TILE_SHADER_DEF)
    local ok2, err2 = pcall(graphics.defineEffect, CITY_GROUND_SHADER_DEF)
    local ok3, err3 = pcall(graphics.defineEffect, MAP_TILE_LITE_SHADER_DEF)
    if not ok1 then state.tileShaderError = tostring(err1) end
    if not ok2 then state.cityShaderError = tostring(err2) end
    if not ok3 then state.liteShaderError = tostring(err3) end
    state.shadersRegistered = (ok1 and ok2) == true and (ok3 == true or state.quality ~= "lite")
    return state.shadersRegistered
end

registerShaders()

if type(ModAPI) == "table" and type(ModAPI.onModule) == "function" then
    ModAPI.onModule("lib.interface.filter", function(tbl)
        registerShaders()
        return tbl
    end)
end

local function isRoadMiniloc(area)
    if type(area) ~= "table" then return false end
    local img = tostring(area.image or area.imageId or area.id or "")
    local title = tostring(area.title or area.name or "")
    return img:find("road", 1, true) ~= nil or title:find("road", 1, true) ~= nil or tonumber(area.objId) == 1
end

local function pickLotDecalPath(area)
    if isRoadMiniloc(area) then
        return "image/world_terrain_blend/road_verge.png"
    end
    local img = tostring(area and (area.image or area.imageId or "") or ""):lower()
    if img:find("forest", 1, true) or img:find("park", 1, true) or img:find("camp", 1, true) or img:find("hunter", 1, true) then
        return "image/world_terrain_blend/moss_lot.png"
    end
    if img:find("factory", 1, true) or img:find("zavod", 1, true) or img:find("shop", 1, true)
        or img:find("bank", 1, true) or img:find("hospital", 1, true) or img:find("institute", 1, true)
        or img:find("milit", 1, true) or img:find("garage", 1, true) or img:find("azs", 1, true)
        or img:find("administration", 1, true) or img:find("stock", 1, true) or img:find("bandit", 1, true)
    then
        return "image/world_terrain_blend/urban_lot.png"
    end
    return "image/world_terrain_blend/earth_lot.png"
end

local decalDirCache = {}

local function resolveDecalDir(relPath)
    local cached = decalDirCache[relPath]
    if cached ~= nil then
        return cached
    end
    local mapped = type(ModAPI) == "table" and type(ModAPI._assetMap) == "table" and ModAPI._assetMap[relPath] or nil
    if mapped then
        decalDirCache[relPath] = "default"
        return "default"
    end
    local function readableIn(dir)
        if not dir or type(system) ~= "table" or type(system.pathForFile) ~= "function" then
            return false
        end
        local abs = system.pathForFile(relPath, dir)
        if type(abs) ~= "string" or abs == "" then
            return false
        end
        local fh = io.open(abs, "rb")
        if fh then
            fh:close()
            return true
        end
        return false
    end
    if system and system.DocumentsDirectory and readableIn(system.DocumentsDirectory) then
        decalDirCache[relPath] = "doc"
        return "doc"
    end
    if system and system.ResourceDirectory and readableIn(system.ResourceDirectory) then
        decalDirCache[relPath] = "res"
        return "res"
    end
    decalDirCache[relPath] = "default"
    return "default"
end

local function newDecalRect(parent, relPath, cx, cy, w, h)
    local im = nil
    local which = resolveDecalDir(relPath)
    if which == "default" then
        local okF, objF = pcall(display.newImageRect, parent, relPath, w, h)
        if okF and objF then im = objF end
    elseif which == "doc" and system and system.DocumentsDirectory then
        local okD, objD = pcall(display.newImageRect, parent, relPath, system.DocumentsDirectory, w, h)
        if okD and objD then im = objD end
    elseif which == "res" and system and system.ResourceDirectory then
        local okR, objR = pcall(display.newImageRect, parent, relPath, system.ResourceDirectory, w, h)
        if okR and objR then im = objR end
    end
    if not im then
        if system and system.ResourceDirectory then
            local okR, objR = pcall(display.newImageRect, parent, relPath, system.ResourceDirectory, w, h)
            if okR and objR then im = objR; decalDirCache[relPath] = "res" end
        end
        if not im and system and system.DocumentsDirectory then
            local okD, objD = pcall(display.newImageRect, parent, relPath, system.DocumentsDirectory, w, h)
            if okD and objD then im = objD; decalDirCache[relPath] = "doc" end
        end
        if not im then
            local okF, objF = pcall(display.newImageRect, parent, relPath, w, h)
            if okF and objF then im = objF; decalDirCache[relPath] = "default" end
        end
    end
    if im then
        im.x, im.y = cx, cy
    end
    return im
end

local function removeSkirt(mObj)
    if type(mObj) ~= "table" then return end
    local sk = mObj._wtbSkirt
    if type(sk) == "table" and type(sk.removeSelf) == "function" then
        pcall(sk.removeSelf, sk)
    end
    mObj._wtbSkirt = nil
end

local function clearAllTrackedSkirts()
    local mapObjs = type(main) == "table" and type(main.map) == "table" and type(main.map.obj) == "table" and main.map.obj.obj or nil
    if type(mapObjs) == "table" then
        for _, mObj in pairs(mapObjs) do
            removeSkirt(mObj)
        end
    end
    state.activeMinilocSkirts = 0
end

local function applyCityGroundHarmony(mObj)
    if state.quality == "vanilla" then
        return false
    end
    if type(mObj) ~= "table" or not mObj.groundBg or not mObj.groundBg.fill then
        return false
    end
    if mObj.groundBg.isVisible == false or (tonumber(mObj.groundBg.alpha) or 1) <= 0.01 then
        return false
    end
    if not registerShaders() then
        return false
    end
    if not mObj._wtbCityApplied then
        local okSet = pcall(function()
            local fill = mObj.groundBg.fill
            local curEff = fill.effect
            local oldTexSz = (curEff and tonumber(curEff.textureSize)) or 12
            local oldBorder = (curEff and tonumber(curEff.borderSize)) or 0.5
            fill.effect = "filter.custom.worldTerrainCity"
            local newEff = fill.effect
            if newEff then
                newEff.textureSize = oldTexSz
                newEff.borderSize = oldBorder
            end
        end)
        if not okSet then
            return false
        end
        mObj._wtbCityApplied = true
    end
    return true
end

local function syncMinilocSkirt(area, mObj)
    if type(area) ~= "table" or type(mObj) ~= "table" then return end
    if area.areaType ~= _G.MINILOC then return end
    local layerGround = type(main) == "table" and type(main.map) == "table" and type(main.map.layer) == "table" and main.map.layer.ground or nil
    if not layerGround or type(display) ~= "table" or type(display.newImageRect) ~= "function" then
        return
    end
    local baseW = tonumber(mObj.bgWidth) or tonumber(mObj.width) or 0
    if baseW <= 0.01 then
        local okW, rw = pcall(function() return mObj.contentWidth / math.max(0.001, (main.map.group and main.map.group.xScale or 1)) end)
        if okW and type(rw) == "number" and rw > 0.01 then
            baseW = rw
        end
    end
    if baseW <= 0.01 then
        local ts = (type(main.config) == "table" and main.config.map and type(main.config.map.get) == "function" and tonumber(main.config.map:get("tileSize"))) or 512
        baseW = ts * (tonumber(area.imageSize) or tonumber(area.size) or 0.005) * (tonumber(area.imageScale) or 1)
    end
    local sw = math.max(0.2, baseW * 1.52)
    local sh = math.max(0.2, baseW * 1.08)
    local relPath = pickLotDecalPath(area)
    if mObj._wtbSkirt and (not mObj._wtbSkirt.parent or mObj._wtbSkirtPath ~= relPath) then
        removeSkirt(mObj)
    end
    if not mObj._wtbSkirt then
        local sk = newDecalRect(layerGround, relPath, tonumber(mObj.x) or 0, (tonumber(mObj.y) or 0) + baseW * 0.06, sw, sh)
        if sk then
            sk.alpha = isRoadMiniloc(area) and 0.56 or 0.66
            mObj._wtbSkirt = sk
            mObj._wtbSkirtPath = relPath
            state.activeMinilocSkirts = state.activeMinilocSkirts + 1
        end
    else
        mObj._wtbSkirt.x = tonumber(mObj.x) or mObj._wtbSkirt.x
        mObj._wtbSkirt.y = (tonumber(mObj.y) or mObj._wtbSkirt.y) + baseW * 0.06
        mObj._wtbSkirt.width = sw
        mObj._wtbSkirt.height = sh
    end
end

local function applyTileShaderToPart(part, force)
    if state.quality == "vanilla" then
        return false
    end
    if type(part) ~= "table" or not part.bg or not part.bg.fill then
        return false
    end
    if not registerShaders() then
        return false
    end
    local texId = part.textureId
    if (not force) and part._wtbApplied and part._wtbLastTexId == texId then
        return true
    end
    local effectName = state.quality == "lite" and "filter.custom.worldTerrainTileLite" or "filter.custom.worldTerrainTile"
    local okSet = pcall(function()
        local fill = part.bg.fill
        local curEff = fill.effect
        local oldX = (curEff and tonumber(curEff.x)) or tonumber(fill.x) or 0
        local oldY = (curEff and tonumber(curEff.y)) or tonumber(fill.y) or 0
        local oldZ = (curEff and tonumber(curEff.zoom)) or tonumber(fill.zoom) or 1
        local oldR = (curEff and tonumber(curEff.relief)) or tonumber(fill.relief) or 0.95
        fill.effect = effectName
        local newEff = fill.effect
        if newEff then
            newEff.x = oldX
            newEff.y = oldY
            newEff.zoom = oldZ
            newEff.relief = oldR
        end
    end)
    if okSet then
        part._wtbApplied = true
        part._wtbLastTexId = texId
        return true
    end
    return false
end

local function applyShaderToQuadParts(q, force)
    if type(q) == "table" and type(q.partList) == "table" then
        for _, part in pairs(q.partList) do
            if type(part) == "table" and part.bg and part.bg.fill then
                applyTileShaderToPart(part, force)
            end
        end
    end
end

local mapPrivWrapped = false

local function applyQuadPartCandidate(cand)
    if type(cand) ~= "table" then
        return
    end
    if cand.bg and cand.bg.fill then
        applyTileShaderToPart(cand, not mapPrivWrapped)
    elseif type(cand.partList) == "table" then
        applyShaderToQuadParts(cand, not mapPrivWrapped)
    end
end

local function ensureMapHooks(mapTbl)
    local tbl = mapTbl
        or (type(main) == "table" and type(main.map) == "table" and main.map)
        or (package and type(package.loaded) == "table" and package.loaded["lib.map.map"])
        or nil
    if type(tbl) ~= "table" then
        return
    end
    if not tbl._wtbWrapped then
        tbl._wtbWrapped = true
        if type(tbl.removeAll) == "function" then
            local origRemoveAll = tbl.removeAll
            tbl.removeAll = function(selfObj, ...)
                clearAllTrackedSkirts()
                return origRemoveAll(selfObj, ...)
            end
        end
    end
    if type(tbl.updateQuadPart) == "function" and not tbl._wtbQuadPartWrapped then
        tbl._wtbQuadPartWrapped = true
        local origUpdateQuadPart = tbl.updateQuadPart
        tbl.updateQuadPart = function(selfObj, a1, a2, a3, a4, ...)
            local r1, r2 = origUpdateQuadPart(selfObj, a1, a2, a3, a4, ...)
            applyQuadPartCandidate(r1)
            applyQuadPartCandidate(a1)
            applyQuadPartCandidate(a2)
            applyQuadPartCandidate(a3)
            applyQuadPartCandidate(a4)
            return r1, r2
        end
    end
    for _, qFn in ipairs({ "createQuad", "updateQuad" }) do
        local wrapKey = "_wtbWrapped_" .. qFn
        if type(tbl[qFn]) == "function" and not tbl[wrapKey] then
            tbl[wrapKey] = true
            local origQFn = tbl[qFn]
            tbl[qFn] = function(selfObj, quadId, ...)
                local res = origQFn(selfObj, quadId, ...)
                local q = res or (type(selfObj) == "table" and type(selfObj.quadObj) == "table" and quadId and selfObj.quadObj[quadId]) or nil
                applyShaderToQuadParts(q, not mapPrivWrapped)
                return res
            end
        end
    end
    if not mapPrivWrapped and type(tbl.updateTiles) == "function" and debug and type(debug.getupvalue) == "function" then
        local okUp, _, priv = pcall(debug.getupvalue, tbl.updateTiles, 1)
        if okUp and type(priv) == "table" and type(priv.updateQuadPart) == "function" then
            mapPrivWrapped = true
            local origPrivUpdateQuadPart = priv.updateQuadPart
            priv.updateQuadPart = function(tile, quad, qx, qy, partIdx)
                local res = origPrivUpdateQuadPart(tile, quad, qx, qy, partIdx)
                local part = type(quad) == "table" and type(quad.partList) == "table" and quad.partList[partIdx] or nil
                if part then
                    applyTileShaderToPart(part, true)
                end
                return res
            end
        end
    end
end

function state.getLotDecal(kind)
    local k = tonumber(kind) or 1
    if k == 2 then
        return "image/world_terrain_blend/moss_lot.png"
    elseif k == 1 or k == 3 then
        return "image/world_terrain_blend/urban_lot.png"
    end
    return "image/world_terrain_blend/earth_lot.png"
end

function state.refreshActiveMap()
    registerShaders()
    ensureMapHooks(nil)
    local mapTbl = type(main) == "table" and main.map or nil
    if type(mapTbl) ~= "table" then
        return false
    end
    state.activeTileQuads = 0
    if type(mapTbl.quadObj) == "table" then
        for _, quad in pairs(mapTbl.quadObj) do
            if type(quad) == "table" and type(quad.partList) == "table" then
                for _, part in pairs(quad.partList) do
                    if type(part) == "table" and part.bg and part.bg.fill then
                        if applyTileShaderToPart(part, not mapPrivWrapped) then
                            state.activeTileQuads = state.activeTileQuads + 1
                        end
                    end
                end
            end
        end
    end
    state.activeCityGrounds = 0
    state.activeMinilocSkirts = 0
    if type(mapTbl.obj) == "table" and type(mapTbl.obj.obj) == "table" then
        for objId, mObj in pairs(mapTbl.obj.obj) do
            if type(mObj) == "table" then
                if mObj.groundBg and mObj.groundBg.isVisible ~= false and (tonumber(mObj.groundBg.alpha) or 1) > 0.01 then
                    if applyCityGroundHarmony(mObj) then
                        state.activeCityGrounds = state.activeCityGrounds + 1
                    end
                end
                local area = (type(main.location) == "table" and type(main.location.get) == "function") and main.location:get(objId) or nil
                if area and area.areaType == _G.MINILOC then
                    syncMinilocSkirt(area, mObj)
                    if mObj._wtbSkirt and mObj._wtbSkirt.parent then
                        state.activeMinilocSkirts = state.activeMinilocSkirts + 1
                    end
                end
            end
        end
    end
    return true
end

if type(ModAPI) == "table" and type(ModAPI.onModule) == "function" then
    ModAPI.onModule("lib.map.map", function(tbl)
        ensureMapHooks(tbl)
        return tbl
    end)

    ModAPI.onModule("lib.map.map_obj", function(tbl)
        if type(tbl) ~= "table" then return tbl end
        if type(tbl.create) == "function" and not tbl._wtbCreateWrapped then
            tbl._wtbCreateWrapped = true
            local origCreate = tbl.create
            tbl.create = function(selfObj, area, ...)
                local mObj = origCreate(selfObj, area, ...)
                if mObj and area then
                    applyCityGroundHarmony(mObj)
                    syncMinilocSkirt(area, mObj)
                end
                return mObj
            end
        end
        if type(tbl.updateCity) == "function" and not tbl._wtbCityWrapped then
            tbl._wtbCityWrapped = true
            local origUpdateCity = tbl.updateCity
            tbl.updateCity = function(selfObj, area, obj, ...)
                local res = origUpdateCity(selfObj, area, obj, ...)
                local targetObj = obj or (type(selfObj) == "table" and type(selfObj.obj) == "table" and type(area) == "table" and selfObj.obj[area.id]) or nil
                if targetObj then
                    applyCityGroundHarmony(targetObj)
                end
                return res
            end
        end
        if type(tbl.updateMiniloc) == "function" and not tbl._wtbMiniWrapped then
            tbl._wtbMiniWrapped = true
            local origUpdateMiniloc = tbl.updateMiniloc
            tbl.updateMiniloc = function(selfObj, area, obj, ...)
                local res = origUpdateMiniloc(selfObj, area, obj, ...)
                local targetObj = obj or (type(selfObj) == "table" and type(selfObj.obj) == "table" and type(area) == "table" and selfObj.obj[area.id]) or nil
                if area and targetObj then
                    syncMinilocSkirt(area, targetObj)
                end
                return res
            end
        end
        if type(tbl.remove) == "function" and not tbl._wtbRemWrapped then
            tbl._wtbRemWrapped = true
            local origRemove = tbl.remove
            tbl.remove = function(selfObj, id, ...)
                local existing = (type(selfObj) == "table" and type(selfObj.obj) == "table" and id) and selfObj.obj[id] or nil
                if existing then
                    removeSkirt(existing)
                end
                return origRemove(selfObj, id, ...)
            end
        end
        return tbl
    end)
end

if type(ModAPI) == "table" and type(ModAPI.onGameBoot) == "function" then
    ModAPI.onGameBoot(function()
        registerShaders()
        ensureMapHooks(nil)
        state.refreshActiveMap()
    end)
end

_G.WorldTerrainBlend = state
