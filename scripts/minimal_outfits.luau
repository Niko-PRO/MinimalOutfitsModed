-- Minimal Outfits v3.7 para VISE (GTA VI 1.0.2.1)
-- Controles:
--   F12         : Solo NPCs desnudos (el personaje protagonista y pareja quedan vestidos)
--   Shift + F12 : NPCs + Personajes protagonistas desnudos
--   Ctrl + F12  : Todos vuelven la ropa original y limpieza de NPCs
--   F11         : Modo peatones ON / OFF
--   Alt + F12   : Spawnear modelo de vista previa [1..9]

local ok_nd, NpcDirector = pcall(require, "npc_director")
local has_director = (ok_nd and type(NpcDirector) == "table" and NpcDirector.Director ~= nil)
local nudist_cast = has_director
    and NpcDirector.Director.new({ auto_cleanup_on_unload = true, default_cleanup_mode = "delete" })
    or nil
local street_cast = has_director
    and NpcDirector.Director.new({ auto_cleanup_on_unload = true, default_cleanup_mode = "delete" })
    or nil
local anchor_cast = has_director
    and NpcDirector.Director.new({ auto_cleanup_on_unload = true, default_cleanup_mode = "delete" })
    or nil

local VK_F11   = 0x7A
local VK_F12   = 0x7B
local VK_SHIFT = 0x10
local VK_CTRL  = 0x11
local VK_ALT   = 0x12
local VK_LALT  = 0xA4
local VK_RALT  = 0xA5

local ZERO_HANDLE = string.rep("\0", 16)
local ZERO_REQ_12 = string.rep("\0", 12)
local MAX_NPCS_PER_SWEEP = 24
local MAX_ACTIVE_JOBS = 4
local MAX_JOB_QUEUE = 64
-- 0 = unlimited automatic re-strips. GTA re-adds default shirt/pants when an
-- accessory is equipped on a fully bare ped; direct-only stripping is cheap and
-- safe, so the watchdog must keep removing those clothes instead of giving up
-- after a couple of passes.
local MAX_AUTO_RESTRIPS = 0
-- Keeping a fallback garment (socks/shoes) as an anchor leaves visible clothes
-- on the ped. Disabled so stripping is complete; holsters/jewellery/belts still
-- act as natural anchors when present.
local ENABLE_FALLBACK_STABILIZER = false
local INVALID_COLLECTION_SLOT = 65535
local WATCHDOG_INTERVAL = 0.55
local NPC_SCAN_INTERVAL = 2.2
local ANCHOR_CHECK_INTERVAL = 2.5

local MAX_STREET_ANAT_NPCS = 12
local MAX_CONCURRENT_SWAPS = 2
local STREET_SWAP_INTERVAL = 1.35
local STREET_SWAP_MIN_DIST = 2.5
local STREET_SWAP_MAX_DIST = 26.0
local STREET_PRUNE_DIST    = 55.0

local JASON_HASH = 0x072B3FF4
local LUCIA_HASH = 0xD058819F
local DEFAULT_PERSCHAR_OUTFIT = 0x9D26590D
local BASE_STATE_HASH = 0x44E21C90
local GENITAL_VISIBLE_STATE = 0x339EBDBA
local GENITAL_HIDDEN_STATE  = 0x6E40CCF6

-- Estados escultoricos 3D nativos de `bodygenitalsgen_fr1_008` (cat 0xC8BC4E01)
local DETAIL_STATE_ALT02 = 0xC152FDC0 -- Variante malla 3D prominentes
local DETAIL_STATE_ALT01 = 0x8F1D1955 -- Variante malla 3D medios
local DETAIL_STATE_ALT00 = 0x9D90363B -- Variante malla 3D naturales asimetricos

-- Categorias MetaPed nativas de RAGE 9
local CAT_SKINTONE       = 0x2B7F9BC8
local CAT_BODYSHAPE      = 0x1E047664
local CAT_HEADS          = 0x378AD10C
local CAT_EYES           = 0xEA24B45E
local CAT_TEETH          = 0x96EDAE5C
local CAT_MOUTH_GUMS     = 0xF87BA513
local CAT_HAIR           = 0x864B03AE
local CAT_BROWS          = 0x7C50AD43
local CAT_LASHES         = 0x83A664E7
local CAT_BEARD          = 0x44D2709F
local CAT_FINGERNAILS    = 0xB7F3ECA1
local CAT_LEGHAIR        = 0x904BB7CE
local CAT_HEAD_MORPH_A   = 0xBC5D1108
local CAT_HEAD_MORPH_B   = 0xBB5A1E47
local CAT_HEAD_SKIN_DET  = 0x83BC550A
local CAT_BODYUPPERS     = 0x3817131D
local CAT_BODYLOWERS     = 0x44925BFD
local CAT_BODYGENITALS   = 0x2A7A13A4
local CAT_GENITALHAIR    = 0x8C8F5410
local CAT_BODYHAIR       = 0xA228CC57
local CAT_BODYNIPPLES    = 0x560BFB65
local CAT_BODYNIPPLES2   = 0xDC6B933B
local CAT_FEM_DETAIL_3D   = 0xC8BC4E01
local CAT_FEM_DETAIL_MASK = 0x88F6A116
local CAT_FEM_DETAIL_SUB  = 0x0458B227

-- Categorias anatomicas esenciales (cabeza, cara, ojos, dientes, pelo, cejas, pestanas, piel, manos/unas y cuerpo):
-- NUNCA deben eliminarse y SIEMPRE se re-anclan en la coleccion por si un sub-outfit compuesto (`cat=0`) las arrastraba!
local PROTECTED_ANATOMY_CATEGORIES = {
    [CAT_HEADS]         = true,
    [CAT_EYES]          = true,
    [CAT_TEETH]         = true,
    [CAT_MOUTH_GUMS]    = true,
    [CAT_HAIR]          = true,
    [CAT_BROWS]         = true,
    [CAT_LASHES]        = true,
    [CAT_BEARD]         = true,
    [CAT_FINGERNAILS]   = true,
    [CAT_LEGHAIR]       = true,
    [CAT_HEAD_MORPH_A]  = true,
    [CAT_HEAD_MORPH_B]  = true,
    [CAT_HEAD_SKIN_DET] = true,
    [CAT_SKINTONE]      = true,
    [CAT_BODYSHAPE]     = true,
    [CAT_BODYUPPERS]    = true,
    [CAT_BODYLOWERS]    = true,
    -- Overlays de maquillaje, pecas, tatuajes y morfologia facial/corporal verificados en los .#kit
    [0x1A6F9D53] = true, [0x9F7CE58F] = true, [0x6DD0C267] = true, [0x767601EE] = true,
    [0x7BEA1930] = true, [0x5CD3731A] = true, [0x2F4A4518] = true, [0xE740422F] = true,
    [0xFC5DB08D] = true, [0xAF401FA6] = true, [0xB9CB66E9] = true, [0xE6DDD8D7] = true,
    [0x6A110F78] = true, [0xBD8B3095] = true, [0x06ACE83B] = true, [0xE52A2D00] = true,
    [0x424F80A0] = true, [0x8CBFFD53] = true, [0x435C1AA9] = true,
}

local ANATOMY_CATEGORY_NAMES = {
    "head", "heads", "face", "faces", "headSkin", "faceskin", "skull", "neck",
    "eyes", "eye", "eyeballs", "eyeball", "teeth", "tooth", "mouth", "tongue", "jaw", "ears", "ear",
    "hair", "hairs", "headHair", "hairOverlay", "haircap", "hairCap", "shavedHair",
    "eyebrows", "eyebrow", "brows", "eyelashes", "eyelash", "lashes",
    "beard", "beards", "facialHair", "mustache", "stubble", "sideburns",
    "makeup", "lipstick", "eyeshadow", "eyeliner", "blush", "freckles", "moles", "blemishes", "scars", "wrinkles", "aging",
    "tattoos", "tattoo", "bodyTattoos", "headTattoos", "armTattoos", "legTattoos", "torsoTattoos",
    "skintone", "skinTone", "skin", "bodyshape", "bodyShape", "bodyshapeoverride", "bodyShapeOverride",
    "body", "bodyuppers", "bodyUppers", "bodylowers", "bodyLowers", "hands", "hand", "feet", "foot", "nails", "fingernails", "toenails",
    "chestHair", "armHair", "legHair",
}

-- Categorias reales de vello pubico femenino (NUNCA incluir 0xC8BC4E01 ni 0x88F6A116 que son la malla 3D vulvar!)
local FEMALE_PUBIC_HAIR_CATS = {
    [CAT_GENITALHAIR] = true,
    [CAT_BODYHAIR]    = true,
}

local FEMALE_PUBIC_HAIR_KITS = {
    [0xC2F009E2] = true,
    [0xF05464AA] = true,
    [0x3ABED547] = true,
    [0x7E843F4D] = true,
    [0xFB4EB459] = true,
    [0x87F58D72] = true,
    [0x99FFE38D] = true,
    [0x1058A252] = true,
}

-- Estilos de vello pubico femenino nativos residentes en `001536.#kit` (`kit_anchor_fem`) para el ~50% "con pelo"
local FEMALE_PUBIC_HAIR_STYLES = {
    -- Estilo 1: Linea fina / landing strip
    { { kit = 0x3ABED547, state = BASE_STATE_HASH }, { kit = 0xC2F009E2, state = BASE_STATE_HASH } },
    -- Estilo 2: Triangulo recortado
    { { kit = 0x7E843F4D, state = BASE_STATE_HASH }, { kit = 0xF05464AA, state = BASE_STATE_HASH } },
    -- Estilo 3: Vello natural completo
    { { kit = 0x87F58D72, state = BASE_STATE_HASH }, { kit = 0xFB4EB459, state = BASE_STATE_HASH } },
}

-- Kits exclusivos de protagonista con piel clara horneada que NUNCA deben quedar puestos en un NPC generico
local HERO_LIGHT_ONLY_FEM_KITS = {
    [0x49400CA6] = true, -- Lucia bodynipples2 (parche circular rosa claro)
    [0xC4A50FF5] = true, -- Lucia bodynipples hero
    [0x9DF06B83] = true, -- Lucia vulva det hero
    [0x5BA5864B] = true, -- Lucia vulva 3D hero (textura exclusiva de Lucia)
}

local LEGACY_SWAPPED_LOWERS = {
    [0x09A9D095] = true,
    [0xEBA01E6E] = true,
}

-- Mapeo 1:1 verificado en los 2.714 `.#kit` entre `CAT_BODYLOWERS` (`fr1`, `fb1` curvy y `fo1` mature = 70 kits!) y su kit 3D `0xC8BC4E01` con la MISMA textura difusa exacta
local FR1_LOWERS_TO_3D_DETAIL = {
    -- diff_fair_fr1 (0x613A80072ABE54C4, 38 kits) -> 0x1EE1EFB2
    [0x02506232] = 0x1EE1EFB2, [0x085575A3] = 0x1EE1EFB2, [0x117E020C] = 0x1EE1EFB2, [0x1A0A7F6C] = 0x1EE1EFB2,
    [0x2D338191] = 0x1EE1EFB2, [0x31A2CFA7] = 0x1EE1EFB2, [0x31AC978D] = 0x1EE1EFB2, [0x322B75C7] = 0x1EE1EFB2,
    [0x3A8A6095] = 0x1EE1EFB2, [0x49CB9EEE] = 0x1EE1EFB2, [0x4B891809] = 0x1EE1EFB2, [0x54B23226] = 0x1EE1EFB2,
    [0x5AD90258] = 0x1EE1EFB2, [0x5F6A7308] = 0x1EE1EFB2, [0x5FE60723] = 0x1EE1EFB2, [0x60170E12] = 0x1EE1EFB2,
    [0x634A1FAF] = 0x1EE1EFB2, [0x6483B111] = 0x1EE1EFB2, [0x6A1D45A7] = 0x1EE1EFB2, [0x6C6B7602] = 0x1EE1EFB2,
    [0x6E4A125F] = 0x1EE1EFB2, [0x7AD0CA24] = 0x1EE1EFB2, [0x8B28959C] = 0x1EE1EFB2, [0x8FAC31B1] = 0x1EE1EFB2,
    [0x91733798] = 0x1EE1EFB2, [0x987EE551] = 0x1EE1EFB2, [0x99F82F55] = 0x1EE1EFB2, [0x9E820110] = 0x1EE1EFB2,
    [0xA1137023] = 0x1EE1EFB2, [0xAA9B62E4] = 0x1EE1EFB2, [0xB7B40577] = 0x1EE1EFB2, [0xC5D39B36] = 0x1EE1EFB2,
    [0xC5DF3398] = 0x1EE1EFB2, [0xC692BC3F] = 0x1EE1EFB2, [0xCD13A1A6] = 0x1EE1EFB2, [0xD1287440] = 0x1EE1EFB2,
    [0xE6CF1BA8] = 0x1EE1EFB2, [0xFF8E3BFA] = 0x1EE1EFB2,
    -- diff_fair_fb1 curvy (0x17D32D189317E6B9, 13 kits) -> 0x30724411
    [0x0EE96377] = 0x30724411, [0x26ED03A6] = 0x30724411, [0x3F8850ED] = 0x30724411, [0x45D060FD] = 0x30724411,
    [0x4B8B68F3] = 0x30724411, [0x60124542] = 0x30724411, [0x6FA197CA] = 0x30724411, [0x72056928] = 0x30724411,
    [0x899EA17F] = 0x30724411, [0xA62011E6] = 0x30724411, [0xB5FA0E99] = 0x30724411, [0xD8D24ECA] = 0x30724411,
    [0xF31D3444] = 0x30724411,
    -- diff_latina_tan (0x53DAAD3CB9E23528, 3 kits) -> 0xF4E0C036
    [0xAB917C53] = 0xF4E0C036, [0xABEAF1C0] = 0xF4E0C036, [0xD1F69B2D] = 0xF4E0C036,
    -- diff_olive_med (0x06C4F867D482A5BF, 5 kits) -> 0x2B55A578
    [0x0182B7AA] = 0x2B55A578, [0x06BED6F8] = 0x2B55A578, [0x09A9D095] = 0x2B55A578,
    [0x88EB74E6] = 0x2B55A578, [0x9AF18562] = 0x2B55A578,
    -- diff_tan_fo1 mature/curvy tan (0xE14FDA608BEF9EF5, 3 kits) -> 0xD187453A
    [0x5B3822D1] = 0xD187453A, [0xE1B598C9] = 0xD187453A, [0xE85B5EFB] = 0xD187453A,
    -- diff_brown_fr1 (0xB5FF690016FC006B, 6 kits) -> 0xCDA1A082
    [0x19C25032] = 0xCDA1A082, [0x19CC4248] = 0xCDA1A082, [0x3634ACA6] = 0xCDA1A082,
    [0xB22555BA] = 0xCDA1A082, [0xB50CEF8A] = 0xCDA1A082, [0xC517BF66] = 0xCDA1A082,
    -- diff_brown_fo1 mature/curvy dark brown (0x343150B3C068636D, 1 kit) -> 0xC8452B46
    [0x05F44112] = 0xC8452B46,
}

local CURVY_VULVA_TARGETS = {
    [0x30724411] = true,
    [0xD187453A] = true,
    [0xC8452B46] = true,
}

local VULVA_3D_FALLBACKS = {
    [0x1EE1EFB2] = { 0x1EE1EFB2, 0x2DD24E78, 0x85011F05, 0x692AEB3F, 0x7F6CD8AD, 0x58124539, 0xA126071C, 0xC20D583C, 0xF5C7C79E, 0x65F9AF47 },
    [0x30724411] = { 0x30724411, 0x23A5A359, 0x14107B68, 0x4916B136, 0x620975B2 },
    [0xF4E0C036] = { 0xF4E0C036, 0x4B78FC1D },
    [0x2B55A578] = { 0x2B55A578, 0xD292A2E0, 0x879FF23D },
    [0xD187453A] = { 0xD187453A, 0xE915F978, 0xD339AC66 },
    [0xCDA1A082] = { 0xCDA1A082, 0xE427873B },
    [0xC8452B46] = { 0xC8452B46, 0xF92B5650 },
}

-- 38 kits `bodyuppers`/`bodylowers` de piel negra / afroamericana (luminancia < 88 en los 2.714 .#kit)
local DARK_BODY_KITS = {
    [0x011D3ED8] = true, [0x05F44112] = true, [0x073A8C85] = true, [0x07F31306] = true,
    [0x0D0FFBAE] = true, [0x18CF22E3] = true, [0x19C25032] = true, [0x19CC4248] = true,
    [0x1B56A917] = true, [0x316CC30D] = true, [0x3634ACA6] = true, [0x41D08DC6] = true,
    [0x5C9871DA] = true, [0x6834C5BA] = true, [0x6A18F72F] = true, [0x70117F90] = true,
    [0x83CC9A1F] = true, [0x8669B4B1] = true, [0x8AB7C48B] = true, [0x8BBC73E1] = true,
    [0x9BADE3EF] = true, [0x9D4B2C81] = true, [0x9F67FF4D] = true, [0xA4B8479A] = true,
    [0xB22555BA] = true, [0xB50CEF8A] = true, [0xB54C5B99] = true, [0xC517BF66] = true,
    [0xC842DDD5] = true, [0xC9EFA29B] = true, [0xCC6385EE] = true, [0xCED9D89F] = true,
    [0xD16402D4] = true, [0xD62AE4A6] = true, [0xE38C4EE7] = true, [0xEC2EFB45] = true,
    [0xED4BD41E] = true, [0xEF539B45] = true,
}

-- 31 kits `bodyuppers`/`bodylowers` de piel morena / mulata / latina (luminancia 88..125 en los 2.714 .#kit)
local TAN_BODY_KITS = {
    [0x0182B7AA] = true, [0x021208C8] = true, [0x06BED6F8] = true, [0x07D27AF3] = true,
    [0x09A9D095] = true, [0x0EAFAD52] = true, [0x32B4FA79] = true, [0x3CD54088] = true,
    [0x480E73DF] = true, [0x4845169D] = true, [0x48F70771] = true, [0x492EEE75] = true,
    [0x49BEC1E7] = true, [0x566682C8] = true, [0x5B3822D1] = true, [0x6219B6A2] = true,
    [0x6229FA4A] = true, [0x692AA56E] = true, [0x6BFCCADA] = true, [0x74B2EBCC] = true,
    [0x88EB74E6] = true, [0x96956FAA] = true, [0x9AF18562] = true, [0xBD301170] = true,
    [0xC148FEF2] = true, [0xCBF26F3A] = true, [0xD2D31D4A] = true, [0xD908929B] = true,
    [0xE1B598C9] = true, [0xE85B5EFB] = true, [0xFD44DB9A] = true,
}

local DARK_SKINTONES = {
    [0x10DB4714] = true, [0x56AF6BB5] = true, [0x7758EDC8] = true, [0x83C31C3E] = true,
    [0x8FFE3BE2] = true, [0x9F6B4AD7] = true, [0xDB09B58A] = true, [0xE50FEC1A] = true,
    [0xE7178B07] = true,
}

local TAN_SKINTONES = {
    [0x23AD16B8] = true, [0x2E2AE59F] = true, [0x6E32D0BA] = true, [0x98605114] = true,
    [0xA856FDAD] = true, [0xC132B33B] = true, [0xDA9A45CF] = true, [0xF9B17643] = true,
}

local MALE_DARK_GEN_KITS  = { [0x557EEA34] = true }
local MALE_TAN_GEN_KITS   = { [0x1D30F999] = true }
local MALE_LIGHT_GEN_KITS = { [0xF0B420A0] = true, [0x0E675C06] = true, [0x7D49E472] = true }

local FEMALE_RIG_ANATOMY_MAP = {
    [0xD16402D4] = { nipples = { 0x42D6759A, 0x768F20FB } },
    [0x4A597A36] = { nipples = { 0x1E0360B1, 0x768F20FB } },
    [0x6675A3A8] = { nipples = { 0xC13281A0, 0x768F20FB } },
    [0x499DA9B2] = { nipples = { 0xC13281A0, 0x768F20FB } },
}

local DEFAULT_FEMALE_NIPPLES_DARK  = { 0x768F20FB, 0x42D6759A, 0x1E0360B1 }
local DEFAULT_FEMALE_NIPPLES_LIGHT = { 0x768F20FB, 0xC13281A0, 0x42D6759A, 0x1E0360B1 }

local ALL_INJECTABLE_KITS = {
    -- Pezones femeninos `fr1`/`fb1`/`fo1` adaptativos a `skintone`
    [0x768F20FB] = true, [0x42D6759A] = true, [0x1E0360B1] = true, [0xC13281A0] = true,
    -- Mallas 3D vulvares multi-tono (`0xC8BC4E01`: fr1 + fb1 curvy + fo1 mature), mascaras `0x88F6A116` y detalles `0x0458B227`
    [0x1EE1EFB2] = true, [0x2DD24E78] = true, [0x85011F05] = true, [0xF4E0C036] = true,
    [0x4B78FC1D] = true, [0x2B55A578] = true, [0xCDA1A082] = true, [0xE427873B] = true,
    [0x30724411] = true, [0x23A5A359] = true, [0x14107B68] = true, [0x4916B136] = true,
    [0x620975B2] = true, [0xD187453A] = true, [0xE915F978] = true, [0xD339AC66] = true,
    [0xC8452B46] = true, [0xF92B5650] = true, [0xF5C7C79E] = true, [0x65F9AF47] = true,
    [0xD292A2E0] = true, [0x879FF23D] = true,
    [0x7F6CD8AD] = true, [0x58124539] = true, [0xA126071C] = true, [0x692AEB3F] = true, [0xC20D583C] = true,
    [0x20150FF9] = true, [0x32A23513] = true, [0x446B58A5] = true, [0x0E356C3A] = true,
    [0x67169DEF] = true, [0x00670EFD] = true,
    [0xBA216314] = true, [0xB6EB5CA8] = true, [0x7998A2D4] = true, [0xB3339615] = true,
    [0xB3ACD627] = true, [0xC66BFBA5] = true, [0x5B0D65BE] = true,
    -- Vello pubico femenino inyectable (~50% aleatorio)
    [0x3ABED547] = true, [0xC2F009E2] = true, [0x7E843F4D] = true, [0xF05464AA] = true,
    [0x87F58D72] = true, [0xFB4EB459] = true,
    -- Genitales y vello masculinos multi-tono
    [0x557EEA34] = true, [0x1D30F999] = true, [0xF0B420A0] = true, [0x0E675C06] = true,
    [0x0695510F] = true, [0x7D49E472] = true, [0xAB811A72] = true, [0x5A0A328B] = true,
    [0x76978833] = true,
}

local NUDIST_MODELS = {
    { model = "a_f_y_aa_nudist_nude_mixed_mid_00", label = "Modelo 1", male = false },
    { model = "a_m_x_aa_nudistswinger_nude_mixed_mid_00", label = "Modelo 2", male = true },
    { model = "a_f_y_aa_nudistswingersexy_nude_mixed_mid_00", label = "Modelo 3", male = false },
    { model = "a_m_o_aa_nudist_nude_mixed_mid_00", label = "Modelo 4", male = true },
    { model = "ie_nkdjn_f_00", label = "Modelo 5", male = false },
    { model = "a_m_y_aa_nudistswingersexy_nude_mixed_mid_00", label = "Modelo 6", male = true },
    { model = "a_f_x_aa_nudistswinger_nude_mixed_mid_00", label = "Modelo 7", male = false },
    { model = "a_m_o_aa_nudisthippie_nude_mixed_mid_00", label = "Modelo 8", male = true },
    { model = "a_f_o_aa_nudist_nude_mixed_mid_00", label = "Modelo 9", male = false },
}

local MALE_ANCHOR_MODELS = {
    "a_m_x_aa_nudistswinger_nude_mixed_mid_00",
    "a_m_y_aa_nudistswingersexy_nude_mixed_mid_00",
}
local male_anchor_try_idx = 0

local MALE_NUDIST_POOL = {}
local FEMALE_NUDIST_POOL = {}
for _, item in ipairs(NUDIST_MODELS) do
    if item.male then
        MALE_NUDIST_POOL[#MALE_NUDIST_POOL + 1] = item.model
    else
        FEMALE_NUDIST_POOL[#FEMALE_NUDIST_POOL + 1] = item.model
    end
end

local nudist_idx = 0
local preview_slot_idx = 0
local male_pool_idx = 0
local female_pool_idx = 0
local NUDIST_MODEL_HASHES = {}

local PROTECTED_PED_MODEL_NAMES = {
    "s_m_y_cop_01", "s_f_y_cop_01", "s_m_y_sheriff_01", "s_f_y_sheriff_01",
    "s_m_y_swat_01", "s_m_y_hwaycop_01", "s_m_m_security_01", "s_m_m_armoured_01",
    "player_zero", "player_one",
}
local PROTECTED_MODEL_HASHES = {}

local PROTECTED_KITS = {
    [0x00000000] = true,
    [0x28B9713F] = true, -- BODY_MALE_HASH
    [0xF31883A7] = true, -- BODY_FEMALE_HASH
    [0x154286CD] = true, -- bodyshapeoverride (male)
    [0xE3213548] = true, -- bodyshapeoverride (Lucia)
    [0x07D27AF3] = true, -- Lucia bodylowers 3D
    [0x25789079] = true, -- Jason bodylowers 3D
}
for k, _ in pairs(ALL_INJECTABLE_KITS) do
    PROTECTED_KITS[k] = true
end
-- Nota: los 6 kits de vello femenino deben poder eliminarse cuando `has_hair == false`, asi que NO van en PROTECTED_KITS!
for k, _ in pairs(FEMALE_PUBIC_HAIR_KITS) do
    PROTECTED_KITS[k] = nil
end

if type(vise) ~= "table" or type(vise.native) ~= "table" or not vise.native.available() then
    if type(vise) == "table" and type(vise.log) == "function" then
        vise.log("minimal_outfits: natives unavailable; script idle")
    end
    return
end

local function native_present(name)
    local ok, res = pcall(vise.native.resolve, name)
    return ok and type(res) == "string" and res ~= ""
end

local function can_read_memory()
    return type(vise.memory) == "table" and type(vise.memory.read) == "function"
end

local function has_storage()
    return type(vise.storage) == "table"
        and type(vise.storage.get) == "function"
        and type(vise.storage.set) == "function"
end

local function normalize_hash64(v)
    if type(v) == "string" then
        if string.match(v, "^0[xX][0-9A-Fa-f]+$") ~= nil then
            return string.format("0x%016s", string.upper(string.sub(v, 3))):gsub(" ", "0")
        end
    elseif type(v) == "number" and v == v then
        return string.format("0x%016X", math.floor(v))
    end
    return nil
end

if type(vise.mm3_64) == "function" then
    for _, entry in ipairs(NUDIST_MODELS) do
        local ok_h, h = pcall(vise.mm3_64, string.lower(entry.model))
        local norm = ok_h and normalize_hash64(h) or nil
        if norm then
            NUDIST_MODEL_HASHES[norm] = true
        end
    end
    for _, name in ipairs(PROTECTED_PED_MODEL_NAMES) do
        local ok_h, h = pcall(vise.mm3_64, string.lower(name))
        local norm = ok_h and normalize_hash64(h) or nil
        if norm then
            PROTECTED_MODEL_HASHES[norm] = true
        end
    end
end

local CLOTHING_CATEGORY_NAMES = {
    "shoes", "boots", "sneakers", "sandals", "heels", "highHeels", "high_heels",
    "flipFlops", "loafers", "slippers", "socks", "footwear",
    "pants", "jeans", "shorts", "skirts", "dresses", "leggings", "sweatpants",
    "cargoPants", "trousers", "bottoms", "swimShorts", "swimTrunks",
    "shirts", "tShirts", "tshirts", "tankTops", "tops", "blouses", "cropTops",
    "poloShirts", "buttonUp", "buttonUps", "jackets", "coats", "hoodies",
    "sweaters", "vests", "blazers", "suits", "overalls", "jumpsuits", "rompers",
    "outerwear", "innerwear", "underwear", "bras", "bra", "panties", "boxers",
    "briefs", "lingerie", "swimwear", "swimsuits", "swimsuit", "bikini",
    "bikinis", "bikiniTop", "bikiniBottom", "robes", "robe", "towels", "towel",
    "outfits", "uniforms", "costumes", "aprons", "ties", "armor", "armour",
    "hats", "caps", "baseballCaps", "beanies", "helmets", "bandanas", "headwear",
    "glasses", "sunglasses", "eyewear", "masks", "gloves", "scarves", "belts",
    "bags", "backpacks", "purses", "watches", "bracelets", "necklaces", "chains",
    "earrings", "rings", "jewelry", "accessories", "headphones", "camera",
}

-- Equipment that must never be stripped: holsters are required for weapon
-- holstering/drawing, and the small accessories double as outfit anchors that
-- keep the game from re-dressing a nearly bare ped in a loop.
local PROTECTED_EQUIPMENT_CATEGORY_NAMES = {
    "holsters", "legHolsters", "leg_holsters", "shoulderHolsters", "shoulder_holsters",
    "armor", "armour", "bodyArmor", "body_armor", "bodyarmor", "vests",
    "hats", "caps", "baseballCaps", "beanies", "headwear", "helmets", "bandanas",
    "glasses", "sunglasses", "eyewear", "shades", "goggles",
    "masks", "mask",
    "headphones",
    "watches", "bracelets", "necklaces", "chains", "rings", "earrings", "jewelry", "belts",
}
-- Exact GTA VI 1.0.2.1 MetaPed category hashes for equipment/accessories that
-- must stay on the ped: base, alt and proxy variants (category names alone are
-- not enough: glasses are "shades"/"goggles", caps are "hats", etc.).
local PROTECTED_EQUIPMENT_KIND_HASHES = {
    -- holsters
    [0xE193801E] = true, [0xF6C29CF8] = true, [0x423D8367] = true, -- leg
    [0x9BD332FB] = true, [0x2BEF17A5] = true, [0x3EFBF17A] = true, -- shoulder
    [0xECA1A362] = true, [0x95C392B3] = true, [0x813B3D06] = true, -- arm
    -- hats / caps / helmets / bandanas
    [0x9925C067] = true, [0x1D79B81C] = true, [0xF9C3EB12] = true, -- hats
    [0x119F1244] = true, [0xFC12C26E] = true, [0x6AA98185] = true, -- helmets
    [0xB8F8D0AE] = true, [0x2406AF37] = true, [0x5519B61A] = true, -- bandanas
    -- glasses / goggles / masks / headphones
    [0xD49A5421] = true, [0xBE054C73] = true, [0x1C1DD8CE] = true, -- shades
    [0x7A4CDFC3] = true, [0xBD36AE49] = true, [0x3599A872] = true, -- goggles
    [0x7505EF42] = true, [0xAD29236E] = true, [0xD06BD5B2] = true, -- masks
    [0xBCC9A791] = true, [0xC721C2AB] = true, [0x29972BF5] = true, -- headphones
    -- armor / vest
    [0xF8BB65BE] = true, [0xD61925EE] = true, [0x67C09EC8] = true, -- torso armor
    [0x8E88BCDE] = true, [0xF31023B4] = true, [0xD8814344] = true, -- leg armor
    [0x23858DCE] = true, [0xDF2C8300] = true, [0x12805080] = true, -- arm armor
    [0x485EE834] = true, [0x52B16A2E] = true, [0x995B4F19] = true, -- vests
    -- jewellery / belts
    [0x7FE84E9E] = true, [0xFA35111F] = true, [0x5B72184A] = true, -- watches
    [0x284F1925] = true, [0xC9789984] = true, [0x357638EA] = true, -- necklaces
    [0x7939AA29] = true, [0x804BC50D] = true, [0x7B434C9A] = true, -- rings
    [0xE42FA6F7] = true, -- bracelets
}
-- Lower rank = preferred item to keep when a ped has no holster/accessory anchor.
-- Face-worn items are never used as the fallback anchor: leaving half-handled
-- glasses/masks on a stripped head can leave visible lines across the face.
local STABILIZER_CATEGORY_RANK = {
    socks = 1, gloves = 2, ties = 3, scarves = 4,
    shoes = 12, sneakers = 13, sandals = 14, slippers = 15, flipFlops = 16,
    loafers = 17, boots = 18, heels = 19, highHeels = 20, high_heels = 20, footwear = 21,
}
local STABILIZER_EXCLUDED_CATEGORIES = {
    hats = true, caps = true, baseballCaps = true, beanies = true, headwear = true,
    helmets = true, bandanas = true, glasses = true, sunglasses = true, eyewear = true,
    masks = true, headphones = true, camera = true, accessories = true,
}

local function u32(v)
    return (tonumber(v) or 0) % 0x100000000
end

local function hex32(v)
    return string.format("0x%08X", u32(v))
end

local CLOTHING_CATEGORY_HASHES = {}
local PROTECTED_EQUIPMENT_CATEGORIES = {}
for k, _ in pairs(PROTECTED_EQUIPMENT_KIND_HASHES) do
    PROTECTED_EQUIPMENT_CATEGORIES[k] = true
end
if type(vise.joaat) == "function" then
    for _, name in ipairs(CLOTHING_CATEGORY_NAMES) do
        local ok, h = pcall(vise.joaat, name)
        if ok and type(h) == "number" and h ~= 0 then
            CLOTHING_CATEGORY_HASHES[u32(h)] = name
        end
    end
    for _, name in ipairs(PROTECTED_EQUIPMENT_CATEGORY_NAMES) do
        local ok, h = pcall(vise.joaat, name)
        if ok and type(h) == "number" and h ~= 0 then
            PROTECTED_EQUIPMENT_CATEGORIES[u32(h)] = true
        end
    end
    for _, name in ipairs(ANATOMY_CATEGORY_NAMES) do
        local ok, h = pcall(vise.joaat, name)
        if ok and type(h) == "number" and h ~= 0 then
            PROTECTED_ANATOMY_CATEGORIES[u32(h)] = true
        end
    end
end

local key_down = {}
local elapsed = 0.0
local toast_text = ""
local toast_until = 0.0

local strip_mode = false
local include_npcs = false
local strip_protagonists = false
local anatomic_street_mode = false
local next_watchdog = 0.0
local next_npc_scan = 0.0
local next_street_swap = 0.0
local next_anchor_check = 0.0
local probed_nearby = false
local donors_requested = false
local donor_hashes = {}

local kit_anchor_fem = nil
local kit_anchor_fem_spawning = false
local kit_anchor_fem_ready = false
local fem_logged_ready = false

local kit_anchor_fem_curvy = nil
local kit_anchor_fem_curvy_spawning = false
local kit_anchor_fem_curvy_ready = false
local fem_curvy_logged_ready = false

local kit_anchor_male = nil
local kit_anchor_male_spawning = false
local kit_anchor_male_ready = false
local male_logged_ready = false

local function is_anchor_ped(ped)
    return ped ~= nil and (ped == kit_anchor_fem or ped == kit_anchor_fem_curvy or ped == kit_anchor_male)
end

local saved_outfits = {}
local anatomy_done = {}
local anatomy_attempts = {}
local pending_verifies = {}
local tracked_npcs = {}
local oc_strip_cooldown = {}
local stabilizer_kits = {}
local auto_restrip_count = {}
local auto_restrip_blocked = {}
local guard_checked_ped = nil

-- Eleccion aleatoria estable por mujer (~50% con vello pubico / ~50% depilada + variante 3D de malla 3D)
local ped_hair_choice = {}
local hair_session_salt = 137

local street_spawned = {}
local swap_in_flight = {}
local active_swap_count = 0
local swap_skip_peds = {}

local job_queue = {}
local active_jobs = {}

local function get_female_random_profile(ped)
    local prof = ped_hair_choice[ped]
    if prof then
        return prof
    end
    local h = u32(2166136261 + hair_session_salt * 16777619)
    if type(ped) == "string" then
        for i = 1, #ped do
            h = u32((h + string.byte(ped, i) * (i * 131 + 17)) * 1103515245 + 12345)
        end
    end
    local r1 = math.floor(h / 65536) % 100
    local r2 = math.floor(h / 1024) % 3
    local r3 = h % 100
    -- Estados 3D naturales y delicados calibrados a anatomia real (sin el estado colgante exagerado alt_02):
    -- 45% base (compacta compacta natural), 35% alt_00 (pliegues finos delicados), 20% alt_01 (petalos medios suaves)
    local vstate = BASE_STATE_HASH
    if r3 < 35 then
        vstate = DETAIL_STATE_ALT00
    elseif r3 < 55 then
        vstate = DETAIL_STATE_ALT01
    end
    prof = {
        has_hair = (r1 >= 50), -- 50% sin pelo, 50% con pelo
        hair_style = r2 + 1,   -- 1=linea fina, 2=triangulo recortado, 3=natural
        detail_state = vstate,
    }
    ped_hair_choice[ped] = prof
    return prof
end

local function ptr_from_buf(b)
    local lo = buffer.readu32(b, 0)
    local hi = buffer.readu32(b, 4)
    return lo + hi * 4294967296
end

local function handle_ok(h)
    return type(h) == "string" and #h == 16 and h ~= ZERO_HANDLE and vise.native.handle_valid(h)
end

local function ped_alive(h)
    if not handle_ok(h) then
        return false
    end
    if native_present("ENTITY::DOES_ENTITY_EXIST") then
        local ok, ex = pcall(vise.native.call, "ENTITY::DOES_ENTITY_EXIST", "h->b", h)
        if not ok or ex ~= true then
            return false
        end
    end
    if native_present("ENTITY::IS_ENTITY_DEAD") then
        local ok_d, dead = pcall(vise.native.call, "ENTITY::IS_ENTITY_DEAD", "h->b", h)
        if ok_d and dead == true then
            return false
        end
    end
    return true
end

local function get_player_ped()
    local ok, ped = pcall(vise.native.call, "PLAYER::PLAYER_PED_ID", "->h")
    if ok and handle_ok(ped) then
        return ped
    end
    return nil
end

local function get_partner_ped()
    local ok, ped = pcall(vise.native.call, "PLAYER::_GET_PARTNER_PED", "->h")
    if ok and ped_alive(ped) then
        return ped
    end
    return nil
end

local function read_script_array(ptr, expected_stride, max_count)
    if not can_read_memory() then
        return nil, "memory_api_missing"
    end
    ptr = tonumber(ptr) or 0
    if ptr < 0x10000 then
        return nil, "null_ptr"
    end
    local ok_h, hdr = pcall(vise.memory.read, ptr, 0x30)
    if not ok_h or not hdr then
        return nil, "hdr_unreadable"
    end

    local count = buffer.readu32(hdr, 0x08)
    local cap = buffer.readu32(hdr, 0x0C)
    local stride = buffer.readu32(hdr, 0x10)
    local sane = (stride == expected_stride) and (cap >= count) and (cap <= 8192) and (count <= max_count)
    if not sane then
        local c2 = buffer.readu32(hdr, 0x10)
        local cap2 = buffer.readu32(hdr, 0x14)
        local s2 = buffer.readu32(hdr, 0x18)
        if s2 == expected_stride and cap2 >= c2 and cap2 <= 8192 and c2 <= max_count then
            count, cap, stride, sane = c2, cap2, s2, true
        end
    end
    if not sane then
        return nil, string.format("bad_hdr(c=%d cap=%d s=%d)", count, cap, stride)
    end
    if count == 0 then
        return { count = 0, stride = stride, mem = nil }, nil
    end
    local ok_m, mem = pcall(vise.memory.read, ptr, 0x28 + count * stride)
    if not ok_m or not mem then
        return nil, "data_unreadable"
    end
    return { count = count, stride = stride, mem = mem }, nil
end

-- Escaneo multi-ped para NpcDirector (`async_candidates`) que evita al 100% el bloqueo de `GET_CLOSEST_PED` cuando hay varios NPCs cerca
local function collect_spawn_candidates(x, y, z, radius)
    local list = {}
    local seen = {}
    local pped = get_player_ped()
    if pped then
        seen[pped] = true
    end

    local out_ped = buffer.create(16)
    local ok_c, hit = pcall(
        vise.native.call,
        "PED::GET_CLOSEST_PED",
        "v3,f32,b,b,buf,b,b,b,b->b",
        x, y, z, radius or 14.0,
        true, true, out_ped,
        false, false, false, false
    )
    if ok_c and hit == true then
        local c0 = buffer.readstring(out_ped, 0, 16)
        if handle_ok(c0) and not seen[c0] then
            seen[c0] = true
            list[#list + 1] = c0
        end
    end

    if pped and can_read_memory() and native_present("PED::GET_PED_NEARBY_PEDS") then
        local buf = buffer.create(2048)
        buffer.writei32(buf, 0, 48)
        local ok_n = pcall(vise.native.call, "PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", pped, buf, -1)
        if ok_n then
            local ptr = ptr_from_buf(buf)
            local arr = read_script_array(ptr, 16, 128)
            if arr and arr.mem then
                for i = 0, arr.count - 1 do
                    local cand = buffer.readstring(arr.mem, 0x28 + i * 16, 16)
                    if handle_ok(cand) and not seen[cand] then
                        seen[cand] = true
                        list[#list + 1] = cand
                    end
                end
            end
        end
    end
    return list
end

local function ensure_donor_models_streamed()
    if donors_requested then
        return
    end
    donors_requested = true
    if type(vise.mm3_64) ~= "function" or not native_present("STREAMING::REQUEST_MODEL") then
        return
    end
    for _, item in ipairs(NUDIST_MODELS) do
        local ok_h, h64 = pcall(vise.mm3_64, string.lower(item.model))
        if ok_h and type(h64) == "string" and #h64 > 0 then
            donor_hashes[#donor_hashes + 1] = h64
            pcall(vise.native.call, "STREAMING::REQUEST_MODEL", "u64->", h64)
        end
    end
end

local function release_donor_models()
    if not native_present("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED") then
        return
    end
    for _, h64 in ipairs(donor_hashes) do
        pcall(vise.native.call, "STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED", "u64->", h64)
    end
    donor_hashes = {}
end

local function silence_and_hide_anchor(ped)
    pcall(vise.native.call, "ENTITY::FREEZE_ENTITY_POSITION", "h,b->", ped, true)
    pcall(vise.native.call, "ENTITY::SET_ENTITY_COLLISION", "h,b,b->", ped, false, false)
    pcall(vise.native.call, "ENTITY::SET_ENTITY_ALPHA", "h,i32,b->", ped, 0, false)
    pcall(vise.native.call, "ENTITY::SET_ENTITY_VISIBLE", "h,b->", ped, false)
    pcall(vise.native.call, "ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", ped, true)
    pcall(vise.native.call, "PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", ped, true)
    if native_present("AUDIO::STOP_PED_SPEAKING") then
        pcall(vise.native.call, "AUDIO::STOP_PED_SPEAKING", "h,b->", ped, true)
    end
    if native_present("AUDIO::DISABLE_PED_PAIN_AUDIO") then
        pcall(vise.native.call, "AUDIO::DISABLE_PED_PAIN_AUDIO", "h,b->", ped, true)
    end
end

local function is_kit_warm_in_store(packed_u64_hex)
    if not native_present("MISC::_REQUEST_OUTFIT_COLLECTION")
        or not native_present("MISC::_INSERT_OUTFIT_COLLECTION_ITEM")
        or not native_present("MISC::_RELEASE_OUTFIT_COLLECTION") then
        return false
    end
    local ok_r, coll = pcall(vise.native.call, "MISC::_REQUEST_OUTFIT_COLLECTION", "->u32")
    if not ok_r or type(coll) ~= "number" or (coll % 65536) == INVALID_COLLECTION_SLOT then
        return false
    end
    local ok_i, ins = pcall(vise.native.call, "MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "u32,u64->b", coll, packed_u64_hex)
    pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
    return ok_i and ins == true
end

local function is_fr1_kit_store_warm()
    return is_kit_warm_in_store("0x44E21C90768F20FB") -- vise-validate: model-hash
end

local function is_fb1_kit_store_warm()
    return is_kit_warm_in_store("0x9D90363B30724411") or is_kit_warm_in_store("0x44E21C9014107B68") -- vise-validate: model-hash
end

local function is_mr1_kit_store_warm()
    return is_kit_warm_in_store("0x339EBDBA557EEA34") or is_kit_warm_in_store("0x44E21C90557EEA34") -- vise-validate: model-hash
end

local function keep_anchor_in_sky(aped, px, py, pz, ox, oy)
    silence_and_hide_anchor(aped)
    local ok_a, ax, ay, az = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", aped, true)
    if ok_a and type(ax) == "number" then
        local dx, dy, dz = ax - px, ay - py, az - (pz + 42.0)
        if (dx * dx + dy * dy > 62.0 * 62.0 or math.abs(dz) > 35.0) and native_present("ENTITY::SET_ENTITY_COORDS_NO_OFFSET") then
            pcall(
                vise.native.call,
                "ENTITY::SET_ENTITY_COORDS_NO_OFFSET",
                "h,v3,b,b,b->",
                aped, px + ox, py + oy, pz + 42.0, false, false, false
            )
            silence_and_hide_anchor(aped)
        end
    end
end

-- Mantiene las 2 anclas invisibles en el aire (z + 42m, separadas 51m entre si: nunca bajo el nivel del mar ni solapadas)
local function maintain_kit_anchor(player_ped)
    if not anchor_cast or not player_ped then
        return
    end
    local ok_p, px, py, pz = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", player_ped, true)
    if not ok_p or type(px) ~= "number" then
        return
    end

    -- 1. Ancla femenina `fr1` (`001536.#kit`: pezones multi-tono, vulvas 3D `0xC8BC4E01` y 3 estilos de vello pubico)
    if kit_anchor_fem and ped_alive(kit_anchor_fem) then
        keep_anchor_in_sky(kit_anchor_fem, px, py, pz, 18.0, 18.0)
        if not kit_anchor_fem_ready and is_fr1_kit_store_warm() then
            kit_anchor_fem_ready = true
            if not fem_logged_ready then
                fem_logged_ready = true
                vise.log("minimal_outfits: kit_anchor_fem lista en cielo (fr1=true)")
            end
        end
    else
        kit_anchor_fem = nil
        kit_anchor_fem_ready = is_fr1_kit_store_warm()
        if not kit_anchor_fem_spawning then
            kit_anchor_fem_spawning = true
            anchor_cast:spawn_async({
                model = "a_f_y_aa_nudist_nude_mixed_mid_00",
                x = px + 18.0,
                y = py + 18.0,
                z = pz + 42.0,
                heading = 0.0,
                search_radius = 16.0,
                async_candidates = collect_spawn_candidates,
                visible = false,
                snap_ground = false,
                invincible = true,
                mission_entity = true,
                block_non_temp_events = true,
                behavior = "none",
                timeout_ms = 8000,
            }, function(aped, _)
                kit_anchor_fem_spawning = false
                if aped and ped_alive(aped) then
                    kit_anchor_fem = aped
                    silence_and_hide_anchor(aped)
                    if is_fr1_kit_store_warm() then
                        kit_anchor_fem_ready = true
                        if not fem_logged_ready then
                            fem_logged_ready = true
                            vise.log("minimal_outfits: kit_anchor_fem lista en cielo (fr1=true)")
                        end
                    end
                end
            end)
        end
    end

    -- 2. Ancla femenina curvy/mature `fb1`/`fo1` (`001060.#kit`: vulvas 3D `0x30724411`, `0xD187453A`, `0xC8452B46` con deformacion de huesos)
    if kit_anchor_fem_curvy and ped_alive(kit_anchor_fem_curvy) then
        keep_anchor_in_sky(kit_anchor_fem_curvy, px, py, pz, -18.0, 22.0)
        if not kit_anchor_fem_curvy_ready and is_fb1_kit_store_warm() then
            kit_anchor_fem_curvy_ready = true
            if not fem_curvy_logged_ready then
                fem_curvy_logged_ready = true
                vise.log("minimal_outfits: kit_anchor_fem_curvy lista en cielo (fb1/fo1=true)")
            end
        end
    else
        kit_anchor_fem_curvy = nil
        kit_anchor_fem_curvy_ready = is_fb1_kit_store_warm()
        if not kit_anchor_fem_curvy_spawning then
            kit_anchor_fem_curvy_spawning = true
            anchor_cast:spawn_async({
                model = "a_f_o_aa_nudist_nude_mixed_mid_00",
                x = px - 18.0,
                y = py + 22.0,
                z = pz + 42.0,
                heading = 0.0,
                search_radius = 16.0,
                async_candidates = collect_spawn_candidates,
                visible = false,
                snap_ground = false,
                invincible = true,
                mission_entity = true,
                block_non_temp_events = true,
                behavior = "none",
                timeout_ms = 8000,
            }, function(aped, _)
                kit_anchor_fem_curvy_spawning = false
                if aped and ped_alive(aped) then
                    kit_anchor_fem_curvy = aped
                    silence_and_hide_anchor(aped)
                    if is_fb1_kit_store_warm() then
                        kit_anchor_fem_curvy_ready = true
                        if not fem_curvy_logged_ready then
                            fem_curvy_logged_ready = true
                            vise.log("minimal_outfits: kit_anchor_fem_curvy lista en cielo (fb1/fo1=true)")
                        end
                    end
                end
            end)
        end
    end

    -- 3. Ancla masculina `mr1` (`001687`/`001940`: penes 3D negro 0x557EEA34, moreno/latino 0x1D30F999 y blanco 0xF0B420A0/0x0E675C06)
    if kit_anchor_male and ped_alive(kit_anchor_male) then
        keep_anchor_in_sky(kit_anchor_male, px, py, pz, -18.0, -18.0)
        if not kit_anchor_male_ready and is_mr1_kit_store_warm() then
            kit_anchor_male_ready = true
            if not male_logged_ready then
                male_logged_ready = true
                vise.log("minimal_outfits: kit_anchor_male lista en cielo (mr1=true)")
            end
        end
    else
        kit_anchor_male = nil
        kit_anchor_male_ready = is_mr1_kit_store_warm()
        if not kit_anchor_male_spawning then
            kit_anchor_male_spawning = true
            male_anchor_try_idx = (male_anchor_try_idx % #MALE_ANCHOR_MODELS) + 1
            local male_mdl = MALE_ANCHOR_MODELS[male_anchor_try_idx]
            anchor_cast:spawn_async({
                model = male_mdl,
                x = px - 18.0,
                y = py - 18.0,
                z = pz + 42.0,
                heading = 0.0,
                search_radius = 16.0,
                async_candidates = collect_spawn_candidates,
                visible = false,
                snap_ground = false,
                invincible = true,
                mission_entity = true,
                block_non_temp_events = true,
                behavior = "none",
                timeout_ms = 8000,
            }, function(aped, err)
                kit_anchor_male_spawning = false
                if aped and ped_alive(aped) then
                    kit_anchor_male = aped
                    silence_and_hide_anchor(aped)
                    if is_mr1_kit_store_warm() then
                        kit_anchor_male_ready = true
                        if not male_logged_ready then
                            male_logged_ready = true
                            vise.log("minimal_outfits: kit_anchor_male lista en cielo (mr1=true, mdl=" .. male_mdl .. ")")
                        end
                    end
                else
                    vise.log("minimal_outfits: reintentando kit_anchor_male (" .. tostring(err) .. ")")
                end
            end)
        end
    end
end

local function clear_kit_anchor()
    kit_anchor_fem = nil
    kit_anchor_fem_spawning = false
    kit_anchor_fem_ready = false
    fem_logged_ready = false
    kit_anchor_fem_curvy = nil
    kit_anchor_fem_curvy_spawning = false
    kit_anchor_fem_curvy_ready = false
    fem_curvy_logged_ready = false
    kit_anchor_male = nil
    kit_anchor_male_spawning = false
    kit_anchor_male_ready = false
    male_logged_ready = false
    if anchor_cast then
        pcall(function()
            anchor_cast:cleanup("delete")
        end)
    end
end

local function key_pressed(vk)
    local down = vise.input.is_key_down(vk)
    local was_down = key_down[vk] == true
    key_down[vk] = down
    return down and not was_down
end

local function show_toast(msg)
    toast_text = msg
    toast_until = elapsed + 2.4
    vise.log("minimal_outfits: " .. msg)
end

local function is_ped_male(ped)
    if native_present("PED::IS_PED_MALE") then
        local ok, m = pcall(vise.native.call, "PED::IS_PED_MALE", "h->b", ped)
        if ok and type(m) == "boolean" then
            return m
        end
    end
    return true
end

local function delete_ambient_ped(ped)
    if not handle_ok(ped) then
        return
    end
    if native_present("ENTITY::DOES_ENTITY_EXIST") then
        local ok_e, ex = pcall(vise.native.call, "ENTITY::DOES_ENTITY_EXIST", "h->b", ped)
        if not ok_e or ex ~= true then
            return
        end
    end
    pcall(vise.native.call, "ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", ped, true, true)
    local b = buffer.create(16)
    buffer.writestring(b, 0, ped, 16)
    local ok = pcall(vise.native.call, "PED::DELETE_PED", "buf->", b)
    if not ok then
        local b2 = buffer.create(16)
        buffer.writestring(b2, 0, ped, 16)
        pcall(vise.native.call, "ENTITY::DELETE_ENTITY", "buf->", b2)
    end
end

local function get_player_char_hash()
    if not native_present("PLAYER::_GET_PLAYER_CHARACTER_HASH") then
        return nil
    end
    local ok, ch = pcall(vise.native.call, "PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", 0)
    if ok and type(ch) == "number" and ch ~= 0 then
        return u32(ch)
    end
    return nil
end

local function get_partner_char_hash(player_ch)
    if player_ch == JASON_HASH then
        return LUCIA_HASH
    elseif player_ch == LUCIA_HASH then
        return JASON_HASH
    end
    return nil
end

local function is_character_swap_active()
    if not native_present("PLAYER::_GET_PLAYER_CHARACTER_SWAP_ACTIVE") then
        return false
    end
    local ok, active = pcall(vise.native.call, "PLAYER::_GET_PLAYER_CHARACTER_SWAP_ACTIVE", "->b")
    return ok and active == true
end

-- Returns true only when `ped` is really the requested protagonist right now.
-- During a Jason/Lucia swap (including mission swaps) the character hash can
-- lag behind the live player ped for a few frames; applying Lucia's guard or
-- syncing PERSCHAR with the wrong hash would put her clothes on Jason.
local function ped_matches_char(ped, char_hash)
    if ped == nil or char_hash == nil or is_character_swap_active() then
        return false
    end
    local pch = get_player_char_hash()
    if pch == nil then
        return false
    end
    if char_hash == pch then
        local me = get_player_ped()
        return me ~= nil and ped == me
    end
    if char_hash == get_partner_char_hash(pch) then
        local partner = get_partner_ped()
        return partner ~= nil and ped == partner
    end
    return false
end

local function serialize_kits(kits)
    local parts = {}
    for _, item in ipairs(kits) do
        if item.kit and item.kit ~= 0 and not PROTECTED_KITS[item.kit] then
            parts[#parts + 1] = string.format("%08X:%08X", u32(item.kit), u32(item.state or BASE_STATE_HASH))
        end
    end
    return table.concat(parts, ",")
end

local function deserialize_kits(raw)
    local out = {}
    if type(raw) ~= "string" or raw == "" then
        return out
    end
    for k_hex, s_hex in string.gmatch(raw, "([0-9A-Fa-f]+):([0-9A-Fa-f]+)") do
        local k = tonumber(k_hex, 16)
        local s = tonumber(s_hex, 16)
        if k and k ~= 0 and not PROTECTED_KITS[k] then
            out[#out + 1] = { kit = k, state = (s and s ~= 0) and s or BASE_STATE_HASH }
        end
    end
    return out
end

local function save_char_kits_to_storage(char_hash, kits)
    if not char_hash or not has_storage() or #kits == 0 then
        return
    end
    local key = "saved_char_" .. hex32(char_hash)
    local ok_g, existing = pcall(vise.storage.get, key)
    if ok_g and type(existing) == "string" and existing ~= "" then
        return
    end
    pcall(vise.storage.set, key, serialize_kits(kits))
end

local function load_char_kits_from_storage(char_hash)
    if not char_hash or not has_storage() then
        return {}
    end
    local key = "saved_char_" .. hex32(char_hash)
    local ok_g, raw = pcall(vise.storage.get, key)
    if ok_g and type(raw) == "string" and raw ~= "" then
        return deserialize_kits(raw)
    end
    return {}
end

local function clear_char_kits_in_storage(char_hash)
    if not char_hash or not has_storage() then
        return
    end
    local key = "saved_char_" .. hex32(char_hash)
    pcall(vise.storage.set, key, "")
end

-- Guard snapshot: remembers what was removed from each protagonist. It survives
-- a session restart so the next load can repair clothes if the player exited
-- before an autosave/manual save wrote the restored look to disk.
local function save_guard_kits(char_hash, kits)
    if not char_hash or not has_storage() or #kits == 0 then
        return
    end
    local key = "guard_" .. hex32(char_hash)
    pcall(vise.storage.set, key, serialize_kits(kits))
end

local function load_guard_kits(char_hash)
    if not char_hash or not has_storage() then
        return {}
    end
    local key = "guard_" .. hex32(char_hash)
    local ok_g, raw = pcall(vise.storage.get, key)
    if ok_g and type(raw) == "string" and raw ~= "" then
        return deserialize_kits(raw)
    end
    return {}
end

local function clear_guard_kits(char_hash)
    if not char_hash or not has_storage() then
        return
    end
    local key = "guard_" .. hex32(char_hash)
    pcall(vise.storage.set, key, "")
end

local function sync_perschar_from_ped(ped, char_hash)
    if ped == nil or char_hash == nil then
        return false
    end
    if not ped_matches_char(ped, char_hash) then
        vise.log(string.format(
            "minimal_outfits: perschar sync SKIPPED (ped/hash mismatch) hash=0x%08X swap=%s",
            u32(char_hash), tostring(is_character_swap_active())
        ))
        return false
    end
    if not native_present("PERSCHAR::_QUERY_PERSCHAR_INDEX_FROM_HASH")
        or not native_present("PERSCHAR::_UPDATE_PERSCHAR_FROM_PED") then
        return false
    end
    local ok_q, ps = pcall(vise.native.call, "PERSCHAR::_QUERY_PERSCHAR_INDEX_FROM_HASH", "u32->h", char_hash)
    if not ok_q or not handle_ok(ps) then
        vise.log(string.format("minimal_outfits: perschar handle not found hash=0x%08X", u32(char_hash)))
        return false
    end
    local ok_u = pcall(vise.native.call, "PERSCHAR::_UPDATE_PERSCHAR_FROM_PED", "h->", ps)
    vise.log(string.format("minimal_outfits: perschar sync hash=0x%08X ok=%s", u32(char_hash), tostring(ok_u)))
    return ok_u
end

local function read_elements_from_collection(coll, flags)
    local out = {}
    local arr_buf = buffer.create(24)
    local ok_e, got = pcall(vise.native.call, "MISC::_GET_ELEMENTS_OF_OUTFIT", "u32,buf,i32->b", coll, arr_buf, flags)
    if not ok_e or got ~= true then
        return out, "no_elements"
    end
    local ptr = ptr_from_buf(arr_buf)
    local arr, aerr = read_script_array(ptr, 8, 256)
    if not arr then
        return out, aerr
    end
    for i = 0, arr.count - 1 do
        local off = 0x28 + i * 8
        local kit = buffer.readu32(arr.mem, off)
        local state = buffer.readu32(arr.mem, off + 4)
        if kit ~= 0 then
            out[#out + 1] = { kit = kit, state = state }
        end
    end
    return out, nil
end

local function get_base_outfit_kits(ped)
    local out = {}
    if not can_read_memory()
        or not native_present("MISC::_REQUEST_OUTFIT_COLLECTION")
        or not native_present("MISC::_COPY_PED_BASE_OUTFIT_TO_COLLECTION")
        or not native_present("MISC::_GET_ELEMENTS_OF_OUTFIT")
        or not native_present("MISC::_RELEASE_OUTFIT_COLLECTION") then
        return out, "natives_missing"
    end

    local ok_r, coll = pcall(vise.native.call, "MISC::_REQUEST_OUTFIT_COLLECTION", "->u32")
    if not ok_r or type(coll) ~= "number" or (coll % 65536) == INVALID_COLLECTION_SLOT then
        return out, "request_failed"
    end

    local err = nil
    local ok_c, copied = pcall(vise.native.call, "MISC::_COPY_PED_BASE_OUTFIT_TO_COLLECTION", "h,u32->b", ped, coll)
    if ok_c and copied == true then
        out, err = read_elements_from_collection(coll, 0)
    else
        err = "copy_failed"
    end

    pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
    return out, err
end

local function get_full_outfit_kits(ped)
    local out = {}
    if not can_read_memory()
        or not native_present("MISC::_REQUEST_OUTFIT_COLLECTION")
        or not native_present("MISC::_COPY_PED_OUTFIT_TO_COLLECTION")
        or not native_present("MISC::_GET_ELEMENTS_OF_OUTFIT")
        or not native_present("MISC::_RELEASE_OUTFIT_COLLECTION") then
        return out
    end

    local ok_r, coll = pcall(vise.native.call, "MISC::_REQUEST_OUTFIT_COLLECTION", "->u32")
    if not ok_r or type(coll) ~= "number" or (coll % 65536) == INVALID_COLLECTION_SLOT then
        return out
    end

    local ok_c, copied = pcall(vise.native.call, "MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,u32->b", ped, coll)
    if ok_c and copied == true then
        out = read_elements_from_collection(coll, 1)
    end

    pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
    return out
end

local function get_equipped_kits(ped)
    local out = {}
    if not can_read_memory() or not native_present("PED::_GET_EQUIPPED_ITEM_KIT_DATA_FOR_PED") then
        return out, "native_missing"
    end
    local ok, ptr = pcall(vise.native.call, "PED::_GET_EQUIPPED_ITEM_KIT_DATA_FOR_PED", "h->u64", ped)
    if not ok then
        return out, "call_failed"
    end
    local arr, aerr = read_script_array(ptr, 16, 256)
    if not arr then
        return out, aerr
    end
    for i = 0, arr.count - 1 do
        local off = 0x28 + i * 16
        local kit = buffer.readu32(arr.mem, off)
        local state = buffer.readu32(arr.mem, off + 4)
        local cat = buffer.readu32(arr.mem, off + 8)
        if kit ~= 0 then
            out[#out + 1] = { kit = kit, state = state, cat = cat }
        end
    end
    return out, nil
end

local function inspect_ped_skin_and_rig(eq_kits)
    local uppers = 0
    local lowers = 0
    local skintone = 0
    for _, item in ipairs(eq_kits) do
        local c = u32(item.cat)
        if c == CAT_BODYUPPERS then
            uppers = u32(item.kit)
        elseif c == CAT_BODYLOWERS then
            lowers = u32(item.kit)
        elseif c == CAT_SKINTONE then
            skintone = u32(item.kit)
        end
    end
    local tier = "light"
    if DARK_BODY_KITS[uppers] or DARK_BODY_KITS[lowers] or DARK_SKINTONES[skintone] then
        tier = "dark"
    elseif TAN_BODY_KITS[uppers] or TAN_BODY_KITS[lowers] or TAN_SKINTONES[skintone] then
        tier = "tan"
    end
    return uppers, lowers, skintone, tier
end

local function is_mismatched_male_genital(kit, state, tier)
    kit = u32(kit)
    state = u32(state)
    if tier == "dark" then
        if MALE_LIGHT_GEN_KITS[kit] or MALE_TAN_GEN_KITS[kit] then
            return true
        end
        if kit == 0x0695510F and state ~= 0xA15AE0A2 and state ~= 0x727202D1 then
            return true
        end
    elseif tier == "tan" then
        if MALE_LIGHT_GEN_KITS[kit] then
            return true
        end
        if kit == 0x0695510F and state ~= 0x9311440F and state ~= 0xC68AAAA9 then
            return true
        end
    else
        if MALE_DARK_GEN_KITS[kit] then
            return true
        end
    end
    return false
end

local function ped_has_clean_v35_anatomy(ped, eq_kits, male)
    local _, lowers, _, tier = inspect_ped_skin_and_rig(eq_kits)
    if male then
        local has_visible_gen = false
        for _, item in ipairs(eq_kits) do
            local c = u32(item.cat)
            local k = u32(item.kit)
            local st = u32(item.state)
            if c == CAT_BODYGENITALS and st ~= GENITAL_HIDDEN_STATE then
                if is_mismatched_male_genital(k, st, tier) then
                    -- Si el ancla masculina ya cargo en el cielo, forzar actualizacion al pene de su melanina!
                    if kit_anchor_male_ready or is_mr1_kit_store_warm() then
                        return false
                    end
                end
                has_visible_gen = true
            end
        end
        return has_visible_gen
    else
        local prof = get_female_random_profile(ped)
        local has_nip = false
        local has_bush = false
        local has_vulva3d = false
        for _, item in ipairs(eq_kits) do
            local c = u32(item.cat)
            local k = u32(item.kit)
            local st = u32(item.state)
            if HERO_LIGHT_ONLY_FEM_KITS[k] then
                return false
            end
            if (FEMALE_PUBIC_HAIR_CATS[c] or FEMALE_PUBIC_HAIR_KITS[k]) and st ~= GENITAL_HIDDEN_STATE then
                has_bush = true
            end
            if c == CAT_BODYNIPPLES then
                has_nip = true
            end
            if c == CAT_FEM_DETAIL_3D then
                has_vulva3d = true
            end
        end
        if (not prof.has_hair) and has_bush then
            return false
        end
        if prof.has_hair and (not has_bush) and kit_anchor_fem_ready then
            return false
        end
        local target_v = FR1_LOWERS_TO_3D_DETAIL[lowers]
        if target_v and (not has_vulva3d) then
            local v_anchor_ok = CURVY_VULVA_TARGETS[target_v] and kit_anchor_fem_curvy_ready or ((not CURVY_VULVA_TARGETS[target_v]) and kit_anchor_fem_ready)
            if v_anchor_ok then
                return false
            end
        end
        return has_nip
    end
end

local function get_perschar_stored_kits(char_hash)
    if not char_hash
        or not can_read_memory()
        or not native_present("PERSCHAR::_GET_HANDLE_OF_PERSCHAR_OUTFIT")
        or not native_present("MISC::_GET_ELEMENTS_OF_OUTFIT") then
        return {}
    end

    local candidates = {}
    if native_present("PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH") then
        local ok1, h1 = pcall(vise.native.call, "PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH", "u32,b->u32", char_hash, false)
        if ok1 and type(h1) == "number" and u32(h1) ~= 0 then
            candidates[#candidates + 1] = u32(h1)
        end
        local ok2, h2 = pcall(vise.native.call, "PERSCHAR::_GET_ACTIVE_PERSCHAR_OUTFIT_HASH", "u32,b->u32", char_hash, true)
        if ok2 and type(h2) == "number" and u32(h2) ~= 0 then
            candidates[#candidates + 1] = u32(h2)
        end
    end
    candidates[#candidates + 1] = DEFAULT_PERSCHAR_OUTFIT

    local tried = {}
    for _, outfit_hash in ipairs(candidates) do
        if not tried[outfit_hash] then
            tried[outfit_hash] = true
            local ok_h, pcoll = pcall(
                vise.native.call,
                "PERSCHAR::_GET_HANDLE_OF_PERSCHAR_OUTFIT",
                "u32,u32->u32",
                char_hash, outfit_hash
            )
            if ok_h and type(pcoll) == "number" and pcoll ~= 0 and (pcoll % 65536) ~= INVALID_COLLECTION_SLOT then
                local kits = read_elements_from_collection(pcoll, 0)
                if #kits > 0 then
                    return kits
                end
            end
        end
    end
    return {}
end

local function ensure_saved_entry(ped, full_kits, char_hash)
    local entry = saved_outfits[ped]
    if not entry then
        entry = {
            ped = ped,
            kits = {},
            full_kits = full_kits or {},
            anatomy_pin = {},
            anatomy_pin_seen = {},
            injected = {},
            seen = {},
            char_hash = char_hash,
        }
        saved_outfits[ped] = entry
    else
        if char_hash and not entry.char_hash then
            entry.char_hash = char_hash
        end
        if (#entry.full_kits == 0) and full_kits and #full_kits > 0 then
            entry.full_kits = full_kits
        end
    end
    return entry
end

local function capture_ped_anatomy_pin(ped, eq_kits, char_hash)
    local entry = ensure_saved_entry(ped, nil, char_hash)
    for _, it in ipairs(eq_kits) do
        local c = u32(it.cat)
        local k = u32(it.kit)
        if k ~= 0 and PROTECTED_ANATOMY_CATEGORIES[c] and not entry.anatomy_pin_seen[k] then
            entry.anatomy_pin_seen[k] = true
            entry.anatomy_pin[#entry.anatomy_pin + 1] = {
                kit = k,
                state = (type(it.state) == "number" and it.state ~= 0) and u32(it.state) or BASE_STATE_HASH,
                cat = c,
            }
        end
    end
    return entry.anatomy_pin
end

local function save_ped_snapshot(ped, kit_list, full_kits, char_hash)
    local entry = ensure_saved_entry(ped, full_kits, char_hash)
    local is_npc = (char_hash == nil)
    for _, item in ipairs(kit_list) do
        local k = u32(item.kit)
        local bad_hero = is_npc and HERO_LIGHT_ONLY_FEM_KITS[k]
        if k ~= 0
            and not entry.seen[k]
            and not PROTECTED_KITS[k]
            and not bad_hero
            and not LEGACY_SWAPPED_LOWERS[k] then
            entry.seen[k] = true
            entry.kits[#entry.kits + 1] = { kit = k, state = item.state or BASE_STATE_HASH }
        end
    end
    if char_hash and #entry.kits > 0 then
        save_char_kits_to_storage(char_hash, entry.kits)
        save_guard_kits(char_hash, entry.kits)
    end
end

local function cancel_all_active_jobs()
    for _, job in ipairs(active_jobs) do
        if job.collection then
            pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", job.collection)
        end
    end
    active_jobs = {}
end

local function enqueue_job(kind, ped, kits, full_kits, label, char_hash, front, inject_anatomy, male)
    for _, aj in ipairs(active_jobs) do
        if aj.kind == kind and aj.ped == ped then
            return false
        end
    end
    for _, j in ipairs(job_queue) do
        if j.kind == kind and j.ped == ped then
            return false
        end
    end
    if not front and #job_queue >= MAX_JOB_QUEUE then
        return false
    end
    local item = {
        kind = kind,
        ped = ped,
        kits = kits or {},
        full_kits = full_kits or {},
        label = label,
        char_hash = char_hash,
        inject_anatomy = inject_anatomy == true,
        male = male == true,
    }
    if front then
        table.insert(job_queue, 1, item)
    else
        job_queue[#job_queue + 1] = item
    end
    return true
end

local function try_insert_first_valid(coll, cands, entry)
    for _, cand in ipairs(cands) do
        local packed = string.format("0x%08X%08X", u32(cand.state), u32(cand.kit))
        local ok_i, ins = pcall(vise.native.call, "MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "u32,u64->b", coll, packed)
        if ok_i and ins == true then
            if entry then
                entry.injected[cand.kit] = true
            end
            return true, cand.kit
        end
    end
    return false, 0
end

local function insert_kits_into_collection(coll, kits)
    local inserted = 0
    for _, item in ipairs(kits) do
        if item.kit and item.kit ~= 0 then
            local st = (type(item.state) == "number" and item.state ~= 0) and item.state or BASE_STATE_HASH
            local packed = string.format("0x%08X%08X", u32(st), u32(item.kit))
            local ok_i, ins = pcall(vise.native.call, "MISC::_INSERT_OUTFIT_COLLECTION_ITEM", "u32,u64->b", coll, packed)
            if ok_i and ins == true then
                inserted += 1
            end
        end
    end
    return inserted
end

local function inject_anatomy_into_collection(coll, ped, male, eq_before)
    local entry = ensure_saved_entry(ped, nil, nil)
    local uppers, lowers, _, tier = inspect_ped_skin_and_rig(eq_before)
    local added = 0

    if male then
        local mr1_warm = kit_anchor_male_ready or is_mr1_kit_store_warm()
        if mr1_warm then
            kit_anchor_male_ready = true
        end

        -- Solo retirar un pene desajustado si `mr1_warm == true` (para que NINGUN hombre pierda jamas su pene)
        for _, eq_it in ipairs(eq_before) do
            local c = u32(eq_it.cat)
            local k = u32(eq_it.kit)
            local st = u32(eq_it.state)
            local remove_it = false
            if c == CAT_BODYGENITALS then
                if st == GENITAL_HIDDEN_STATE or (mr1_warm and is_mismatched_male_genital(k, st, tier)) then
                    if not ALL_INJECTABLE_KITS[k] then
                        save_ped_snapshot(ped, { { kit = k, state = eq_it.state } }, nil, nil)
                    end
                    remove_it = true
                end
            elseif c == CAT_GENITALHAIR and not ALL_INJECTABLE_KITS[k] then
                save_ped_snapshot(ped, { { kit = k, state = eq_it.state } }, nil, nil)
                remove_it = true
            end
            if remove_it then
                pcall(vise.native.call, "MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "u32,u32->b", coll, k)
                if native_present("PED::_REMOVE_OUTFIT_KIT_FROM_PED") then
                    pcall(vise.native.call, "PED::_REMOVE_OUTFIT_KIT_FROM_PED", "h,u32->", ped, k)
                end
            end
        end

        local gen_cands
        local ghair_cands
        if tier == "dark" then
            gen_cands = {
                { kit = 0x557EEA34, state = GENITAL_VISIBLE_STATE },
                { kit = 0x557EEA34, state = BASE_STATE_HASH },
                { kit = 0x0695510F, state = 0xA15AE0A2 },
                { kit = 0x0695510F, state = 0x727202D1 },
                -- Fallback temporal de emergencia solo durante el primer ~0.4s si el ancla aun no llego (luego el watchdog lo cambia a 0x557EEA34!)
                { kit = 0x7D49E472, state = GENITAL_VISIBLE_STATE },
                { kit = 0x7D49E472, state = BASE_STATE_HASH },
            }
            ghair_cands = {
                { kit = 0xAB811A72, state = BASE_STATE_HASH },
                { kit = 0x5A0A328B, state = BASE_STATE_HASH },
                { kit = 0x76978833, state = BASE_STATE_HASH },
            }
        elseif tier == "tan" then
            gen_cands = {
                { kit = 0x1D30F999, state = GENITAL_VISIBLE_STATE },
                { kit = 0x1D30F999, state = BASE_STATE_HASH },
                { kit = 0x0695510F, state = 0x9311440F },
                { kit = 0x0695510F, state = 0xC68AAAA9 },
                { kit = 0x7D49E472, state = GENITAL_VISIBLE_STATE },
                { kit = 0x7D49E472, state = BASE_STATE_HASH },
            }
            ghair_cands = {
                { kit = 0xAB811A72, state = BASE_STATE_HASH },
                { kit = 0x5A0A328B, state = BASE_STATE_HASH },
                { kit = 0x76978833, state = BASE_STATE_HASH },
            }
        else
            gen_cands = {
                { kit = 0xF0B420A0, state = GENITAL_VISIBLE_STATE },
                { kit = 0xF0B420A0, state = BASE_STATE_HASH },
                { kit = 0x0E675C06, state = GENITAL_VISIBLE_STATE },
                { kit = 0x0E675C06, state = BASE_STATE_HASH },
                { kit = 0x7D49E472, state = GENITAL_VISIBLE_STATE },
                { kit = 0x7D49E472, state = BASE_STATE_HASH },
                { kit = 0x0695510F, state = 0xBCD99747 },
            }
            ghair_cands = {
                { kit = 0x5A0A328B, state = BASE_STATE_HASH },
                { kit = 0xAB811A72, state = BASE_STATE_HASH },
                { kit = 0x76978833, state = BASE_STATE_HASH },
            }
        end

        local ok_g = try_insert_first_valid(coll, gen_cands, entry)
        if ok_g then
            added += 1
        end
        local ok_h = try_insert_first_valid(coll, ghair_cands, entry)
        if ok_h then
            added += 1
        end
        return added
    else
        -- Mujer NPC: pezones multi-tono + vulva 3D hiperrealista (`0xC8BC4E01` + `.dgtex`) + ~50% con pelo / ~50% sin pelo
        local prof = get_female_random_profile(ped)
        local existing_vulva3d = 0
        local existing_bush = 0

        for _, eq_it in ipairs(eq_before) do
            local c = u32(eq_it.cat)
            local k = u32(eq_it.kit)
            if HERO_LIGHT_ONLY_FEM_KITS[k] or c == CAT_BODYNIPPLES2 then
                pcall(vise.native.call, "MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "u32,u32->b", coll, k)
                if native_present("PED::_REMOVE_OUTFIT_KIT_FROM_PED") then
                    pcall(vise.native.call, "PED::_REMOVE_OUTFIT_KIT_FROM_PED", "h,u32->", ped, k)
                end
            elseif c == CAT_FEM_DETAIL_3D then
                existing_vulva3d = k
            elseif FEMALE_PUBIC_HAIR_CATS[c] or FEMALE_PUBIC_HAIR_KITS[k] then
                if not prof.has_hair then
                    if not entry.injected[k] then
                        save_ped_snapshot(ped, { { kit = k, state = eq_it.state } }, nil, nil)
                    end
                    pcall(vise.native.call, "MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "u32,u32->b", coll, k)
                    if native_present("PED::_REMOVE_OUTFIT_KIT_FROM_PED") then
                        pcall(vise.native.call, "PED::_REMOVE_OUTFIT_KIT_FROM_PED", "h,u32->", ped, k)
                    end
                    -- Fallback a estado oculto 0x6E40CCF6 por si el kit base del rig no acepta borrado
                    try_insert_first_valid(coll, { { kit = k, state = GENITAL_HIDDEN_STATE } }, nil)
                else
                    existing_bush = k
                end
            elseif c == CAT_BODYNIPPLES and not ALL_INJECTABLE_KITS[k] then
                save_ped_snapshot(ped, { { kit = k, state = eq_it.state } }, nil, nil)
                pcall(vise.native.call, "MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "u32,u32->b", coll, k)
            end
        end

        -- 1. Pezones `fr1` adaptativos al `skintone`
        local rig_cfg = FEMALE_RIG_ANATOMY_MAP[uppers]
        local nip_list = rig_cfg and rig_cfg.nipples or ((tier == "light") and DEFAULT_FEMALE_NIPPLES_LIGHT or DEFAULT_FEMALE_NIPPLES_DARK)
        local nip_cands = {}
        for _, k in ipairs(nip_list) do
            nip_cands[#nip_cands + 1] = { kit = k, state = BASE_STATE_HASH }
        end
        if try_insert_first_valid(coll, nip_cands, entry) then
            added += 1
        end

        -- 2. Malla 3D de vulva y labios menores de 267 vertices (`0xC8BC4E01`) cuando hay match 1:1 de textura
        local vulva_mounted = false
        if existing_vulva3d ~= 0 then
            vulva_mounted = try_insert_first_valid(coll, {
                { kit = existing_vulva3d, state = prof.detail_state },
                { kit = existing_vulva3d, state = DETAIL_STATE_ALT00 },
                { kit = existing_vulva3d, state = BASE_STATE_HASH },
            }, nil)
        else
            local target_v3d = FR1_LOWERS_TO_3D_DETAIL[lowers]
            if target_v3d then
                local v_kits = VULVA_3D_FALLBACKS[target_v3d] or { target_v3d }
                local v_cands = {}
                for _, vk in ipairs(v_kits) do
                    v_cands[#v_cands + 1] = { kit = vk, state = prof.detail_state }
                    v_cands[#v_cands + 1] = { kit = vk, state = DETAIL_STATE_ALT00 }
                    v_cands[#v_cands + 1] = { kit = vk, state = BASE_STATE_HASH }
                end
                vulva_mounted = try_insert_first_valid(coll, v_cands, entry)
            end
        end

        -- Solo activar la mascara `0x88F6A116` si la malla vulvar 3D `0xC8BC4E01` monto con exito!
        if vulva_mounted then
            added += 1
            try_insert_first_valid(coll, {
                { kit = 0x32A23513, state = BASE_STATE_HASH },
                { kit = 0x20150FF9, state = BASE_STATE_HASH },
                { kit = 0x0E356C3A, state = BASE_STATE_HASH },
                { kit = 0x446B58A5, state = BASE_STATE_HASH },
                { kit = 0x67169DEF, state = BASE_STATE_HASH },
                { kit = 0x00670EFD, state = BASE_STATE_HASH },
            }, entry)
            try_insert_first_valid(coll, {
                { kit = 0x5B0D65BE, state = BASE_STATE_HASH },
                { kit = 0xB3ACD627, state = BASE_STATE_HASH },
                { kit = 0xBA216314, state = BASE_STATE_HASH },
                { kit = 0xB6EB5CA8, state = BASE_STATE_HASH },
                { kit = 0x7998A2D4, state = BASE_STATE_HASH },
                { kit = 0xB3339615, state = BASE_STATE_HASH },
            }, entry)
        end

        -- 3. Vello pubico aleatorio (~50% "con pelo" con 3 estilos reales, ~50% "sin pelo" depilada)
        if prof.has_hair and existing_bush == 0 then
            local style_cands = FEMALE_PUBIC_HAIR_STYLES[prof.hair_style] or FEMALE_PUBIC_HAIR_STYLES[1]
            if try_insert_first_valid(coll, style_cands, entry) then
                added += 1
            end
        end

        return added
    end
end

local function start_next_job(j)
    if not ped_alive(j.ped) then
        return false, "ped_gone"
    end
    if not native_present("MISC::_REQUEST_OUTFIT_COLLECTION")
        or not native_present("VISE::_LOAD_OUTFIT_COLLECTION")
        or not native_present("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION")
        or not native_present("MISC::_HAS_OUTFIT_REQUEST_LOADED")
        or not native_present("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED") then
        return false, "oc_natives_missing"
    end

    local ok_r, coll = pcall(vise.native.call, "MISC::_REQUEST_OUTFIT_COLLECTION", "->u32")
    if not ok_r or type(coll) ~= "number" or (coll % 65536) == INVALID_COLLECTION_SLOT then
        return false, "request_failed"
    end

    local changed = 0
    local anat_added = 0
    local mode_used = "outfit"

    if j.char_hash ~= nil and not ped_matches_char(j.ped, j.char_hash) then
        pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
        return false, "ped_mismatch"
    end

    if j.kind == "strip" then
        local eq_before = get_equipped_kits(j.ped)
        local pin_kits = capture_ped_anatomy_pin(j.ped, eq_before, j.char_hash)
        local ok_c, copied = pcall(vise.native.call, "MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,u32->b", j.ped, coll)
        if ok_c and copied == true then
            for _, item in ipairs(j.kits) do
                if not PROTECTED_KITS[item.kit] then
                    local ok_rm, did = pcall(vise.native.call, "MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "u32,u32->b", coll, item.kit)
                    if ok_rm and did == true then
                        changed += 1
                    end
                end
            end
        elseif native_present("MISC::_COPY_APPEARANCE_OF_PED_TO_OUTFIT_COLLECTION") then
            local ok_a, app_copied = pcall(vise.native.call, "MISC::_COPY_APPEARANCE_OF_PED_TO_OUTFIT_COLLECTION", "h,u32->b", j.ped, coll)
            if ok_a and app_copied == true then
                mode_used = "appearance_only"
                for _, item in ipairs(j.kits) do
                    if not PROTECTED_KITS[item.kit] then
                        pcall(vise.native.call, "MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "u32,u32->b", coll, item.kit)
                    end
                end
                changed = #j.kits
            else
                pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
                return false, "copy_failed"
            end
        else
            pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
            return false, "copy_failed"
        end

        -- Re-anclar SIEMPRE cabeza, cara, ojos, dientes, pelo, cejas, pestanas y piel originales antes de cargar la coleccion!
        -- Esto garantiza al 100% que si un sub-outfit compuesto (`cat=0`, p.ej. en NPCs de restaurantes/interiores) agrupaba la cabeza con la ropa, su cara jamas desaparezca!
        if #pin_kits > 0 and native_present("MISC::_INSERT_OUTFIT_COLLECTION_ITEM") then
            insert_kits_into_collection(coll, pin_kits)
        end

        -- Lucia: mantener y potenciar su malla vulvar 3D nativa `0x5BA5864B` con labios 3D + vello aleatorio 50/50 (estilos variados)
        if j.char_hash == LUCIA_HASH and native_present("MISC::_INSERT_OUTFIT_COLLECTION_ITEM") then
            local entry = ensure_saved_entry(j.ped, nil, j.char_hash)
            local prof = get_female_random_profile(j.ped)
            local lucia_has_bush = false
            for _, eq_it in ipairs(eq_before) do
                local c = u32(eq_it.cat)
                local k = u32(eq_it.kit)
                if FEMALE_PUBIC_HAIR_CATS[c] or FEMALE_PUBIC_HAIR_KITS[k] then
                    if not prof.has_hair then
                        save_ped_snapshot(j.ped, { { kit = k, state = eq_it.state } }, nil, j.char_hash)
                        local ok_rm, did = pcall(vise.native.call, "MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "u32,u32->b", coll, k)
                        if ok_rm and did == true then
                            changed += 1
                        end
                        try_insert_first_valid(coll, { { kit = k, state = GENITAL_HIDDEN_STATE } }, nil)
                    else
                        lucia_has_bush = true
                    end
                end
            end
            if prof.has_hair and not lucia_has_bush then
                local style_cands = FEMALE_PUBIC_HAIR_STYLES[prof.hair_style] or FEMALE_PUBIC_HAIR_STYLES[1]
                if try_insert_first_valid(coll, style_cands, entry) then
                    changed += 1
                end
            end
            if try_insert_first_valid(coll, {
                { kit = 0x5BA5864B, state = prof.detail_state },
                { kit = 0x5BA5864B, state = DETAIL_STATE_ALT00 },
                { kit = 0x5BA5864B, state = BASE_STATE_HASH },
            }, nil) then
                try_insert_first_valid(coll, { { kit = 0x446B58A5, state = BASE_STATE_HASH } }, nil)
                changed += 1
            end
        end

        if j.inject_anatomy and native_present("MISC::_INSERT_OUTFIT_COLLECTION_ITEM") then
            anat_added = inject_anatomy_into_collection(coll, j.ped, j.male, eq_before)
        end
    elseif j.kind == "restore" then
        local entry = saved_outfits[j.ped]
        if native_present("PED::_REMOVE_OUTFIT_KIT_FROM_PED") then
            if entry and entry.injected then
                for k, _ in pairs(entry.injected) do
                    pcall(vise.native.call, "PED::_REMOVE_OUTFIT_KIT_FROM_PED", "h,u32->", j.ped, k)
                end
            end
            if j.char_hash == nil then
                for k, _ in pairs(HERO_LIGHT_ONLY_FEM_KITS) do
                    pcall(vise.native.call, "PED::_REMOVE_OUTFIT_KIT_FROM_PED", "h,u32->", j.ped, k)
                end
            end
        end

        -- Preferred restore: rebuild the complete look captured BEFORE stripping.
        -- This re-applies face/composite kits too, instead of patching the stripped
        -- ped and risking partial head/accessory meshes.
        local full = nil
        if entry and entry.full_kits and #entry.full_kits > 0 then
            full = entry.full_kits
        elseif j.full_kits and #j.full_kits > 0 then
            full = j.full_kits
        end
        if full then
            changed = insert_kits_into_collection(coll, full)
            mode_used = "full_snapshot"
        end

        if changed == 0 then
            -- Fallback for snapshots that could not be re-inserted: copy what the
            -- ped wears now and add the saved removed kits (or PERSCHAR outfit).
            local copied = false
            if native_present("MISC::_COPY_PED_OUTFIT_TO_COLLECTION") then
                local ok_c, res_c = pcall(vise.native.call, "MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,u32->b", j.ped, coll)
                copied = (ok_c and res_c == true)
            end
            if not copied and native_present("MISC::_COPY_APPEARANCE_OF_PED_TO_OUTFIT_COLLECTION") then
                local ok_a, res_a = pcall(vise.native.call, "MISC::_COPY_APPEARANCE_OF_PED_TO_OUTFIT_COLLECTION", "h,u32->b", j.ped, coll)
                if ok_a and res_a == true then
                    copied = true
                    mode_used = "appearance+kits"
                end
            end

            if copied then
                if entry and entry.injected then
                    for k, _ in pairs(entry.injected) do
                        pcall(vise.native.call, "MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "u32,u32->b", coll, k)
                    end
                end
                if j.char_hash == nil then
                    for k, _ in pairs(HERO_LIGHT_ONLY_FEM_KITS) do
                        pcall(vise.native.call, "MISC::_REMOVE_OUTFIT_COLLECTION_ITEM", "u32,u32->b", coll, k)
                    end
                end
                changed += insert_kits_into_collection(coll, j.kits)
                if changed > 0 and mode_used == "outfit" then
                    mode_used = "copy+kits"
                end
                if changed == 0 and j.char_hash then
                    local pk = get_perschar_stored_kits(j.char_hash)
                    if #pk > 0 then
                        changed = insert_kits_into_collection(coll, pk)
                        mode_used = "appearance+perschar"
                    end
                end
            else
                if #j.kits > 0 then
                    changed += insert_kits_into_collection(coll, j.kits)
                    mode_used = "kits_rebuild"
                end
                if changed == 0 and j.char_hash then
                    local pk = get_perschar_stored_kits(j.char_hash)
                    if #pk > 0 then
                        changed = insert_kits_into_collection(coll, pk)
                        mode_used = "perschar_rebuild"
                    end
                end
            end
        end

        if changed == 0 then
            pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
            return false, "nothing_inserted"
        end
    elseif j.kind == "guard" then
        if not ped_matches_char(j.ped, j.char_hash) then
            pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
            return false, "guard_mismatch"
        end
        local copied = false
        if native_present("MISC::_COPY_PED_OUTFIT_TO_COLLECTION") then
            local ok_c, res_c = pcall(vise.native.call, "MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,u32->b", j.ped, coll)
            copied = (ok_c and res_c == true)
        end
        if copied then
            changed += insert_kits_into_collection(coll, j.kits)
            mode_used = "guard_repair"
        end
        if changed == 0 then
            pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
            vise.log(string.format("minimal_outfits: guard clean %s (clothes already present)", tostring(j.label)))
            if j.char_hash then
                clear_guard_kits(j.char_hash)
            end
            return false, "guard_clean"
        end
    end

    -- Collection handles have the high bit set (0x9xxxxxxx), so they must be passed
    -- as u32 even though the validator's catalog labels this native i32->b.
    local ok_l, loaded = pcall(vise.native.call, "VISE::_LOAD_OUTFIT_COLLECTION", "u32->b", coll) -- vise-validate: ignore
    if not ok_l or loaded ~= true then
        vise.log(string.format(
            "minimal_outfits: load_failed %s %s mode=%s inserted=%d pcall=%s result=%s coll=0x%08X",
            tostring(j.kind), tostring(j.label), tostring(mode_used), changed, tostring(ok_l), tostring(loaded), u32(coll)
        ))
        -- Restore fallback: apply the already-built collection immediately instead
        -- of leaving the ped stripped when the async outfit loader refuses it.
        if j.kind == "restore" and native_present("MISC::_FORCE_APPLY_OUTFIT_FROM_COLLECTION_TO_PED") then
            local ok_f, applied = pcall(
                vise.native.call,
                "MISC::_FORCE_APPLY_OUTFIT_FROM_COLLECTION_TO_PED",
                "u32,u64,h,u32->b",
                coll, "0x0000000000000000", j.ped, 0
            )
            if ok_f and applied == true then
                vise.log(string.format("minimal_outfits: restore force-applied %s (inserted=%d)", tostring(j.label), changed))
                pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
                saved_outfits[j.ped] = nil
                anatomy_done[j.ped] = nil
                anatomy_attempts[j.ped] = nil
                stabilizer_kits[j.ped] = nil
                auto_restrip_count[j.ped] = nil
                auto_restrip_blocked[j.ped] = nil
                oc_strip_cooldown[j.ped] = nil
                if j.char_hash then
                    sync_perschar_from_ped(j.ped, j.char_hash)
                    clear_char_kits_in_storage(j.char_hash)
                end
                return false, "restored_force"
            end
            vise.log(string.format("minimal_outfits: force-apply failed %s pcall=%s result=%s", tostring(j.label), tostring(ok_f), tostring(applied)))
        end
        pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", coll)
        return false, "load_failed"
    end

    active_jobs[#active_jobs + 1] = {
        kind = j.kind,
        ped = j.ped,
        label = j.label,
        char_hash = j.char_hash,
        collection = coll,
        elapsed = 0.0,
        changed = changed,
        anat_added = anat_added,
        inject_anatomy = j.inject_anatomy,
        male = j.male,
        mode = mode_used,
    }
    return true, nil
end

local function tick_jobs(dt)
    local idx = 1
    while idx <= #active_jobs do
        local job = active_jobs[idx]
        job.elapsed += dt
        local done = false

        if not ped_alive(job.ped) then
            pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", job.collection)
            done = true
        else
            local ok_a, req = pcall(vise.native.call, "MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "u32->h", job.collection)
            if ok_a and req ~= nil and req ~= 0 and req ~= ZERO_HANDLE and req ~= ZERO_REQ_12 then
                local ok_h, ready = pcall(vise.native.call, "MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", req)
                if ok_h and ready == true then
                    local ok_ap, applied = pcall(
                        vise.native.call,
                        "INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED",
                        "h,h,b->b",
                        job.ped, req, false
                    )
                    if ok_ap and applied == true and native_present("PED::_SET_PRESET_OUTFIT_FOR_PED") then
                        pcall(vise.native.call, "PED::_SET_PRESET_OUTFIT_FOR_PED", "h,u32->b", job.ped, 0)
                    end
                    local success = (ok_ap and applied == true)
                    if job.kind == "strip" and success and (job.inject_anatomy or (job.anat_added or 0) > 0) then
                        local tries = (anatomy_attempts[job.ped] or 0) + 1
                        anatomy_attempts[job.ped] = tries
                        anatomy_done[job.ped] = true
                        pending_verifies[#pending_verifies + 1] = {
                            ped = job.ped,
                            label = job.label,
                            male = job.male,
                            tries = tries,
                            at = elapsed + 0.50,
                        }
                    end
                    vise.log(string.format(
                        "minimal_outfits: OC %s %s (%s) aplicada=%s kits=%d anat_ins=%d",
                        job.kind, job.label, job.mode, tostring(success), job.changed, job.anat_added or 0
                    ))
                    if job.kind == "restore" and success then
                        saved_outfits[job.ped] = nil
                        anatomy_done[job.ped] = nil
                        anatomy_attempts[job.ped] = nil
                        stabilizer_kits[job.ped] = nil
                        auto_restrip_count[job.ped] = nil
                        auto_restrip_blocked[job.ped] = nil
                        oc_strip_cooldown[job.ped] = nil
                        if job.char_hash then
                            sync_perschar_from_ped(job.ped, job.char_hash)
                            clear_char_kits_in_storage(job.char_hash)
                        end
                    end
                    if job.kind == "guard" and success then
                        vise.log(string.format("minimal_outfits: guard repaired %s kits=%d", job.label, job.changed))
                        if job.char_hash then
                            sync_perschar_from_ped(job.ped, job.char_hash)
                        end
                    end
                    pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", job.collection)
                    done = true
                end
            end
        end

        if not done and job.elapsed >= 4.0 then
            vise.log(string.format("minimal_outfits: OC timeout %s %s", job.kind, job.label))
            pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", job.collection)
            done = true
        end

        if done then
            table.remove(active_jobs, idx)
        else
            idx += 1
        end
    end

    while #active_jobs < MAX_ACTIVE_JOBS and #job_queue > 0 do
        local j = table.remove(job_queue, 1)
        if ped_alive(j.ped) then
            local ok, err = start_next_job(j)
            if not ok and err ~= "ped_gone" and err ~= "restored_force" and err ~= "guard_clean" and err ~= "guard_mismatch" and err ~= "ped_mismatch" then
                vise.log(string.format("minimal_outfits: OC fallo %s %s (%s)", j.kind, j.label, tostring(err)))
            end
        else
            saved_outfits[j.ped] = nil
            anatomy_done[j.ped] = nil
            anatomy_attempts[j.ped] = nil
            stabilizer_kits[j.ped] = nil
            auto_restrip_count[j.ped] = nil
            auto_restrip_blocked[j.ped] = nil
            oc_strip_cooldown[j.ped] = nil
        end
    end
end

local function is_protected_equipment(kit, cat)
    if cat ~= nil and PROTECTED_EQUIPMENT_CATEGORIES[u32(cat)] then
        return true
    end
    if kit ~= nil and PROTECTED_EQUIPMENT_CATEGORIES[u32(kit)] then
        return true
    end
    return false
end

local function is_protected_skin_category(cat)
    local c = u32(cat)
    return PROTECTED_ANATOMY_CATEGORIES[c] == true
        or c == CAT_BODYNIPPLES
        or c == CAT_BODYNIPPLES2
        or c == CAT_BODYGENITALS
        or c == CAT_GENITALHAIR
        or c == CAT_BODYHAIR
        or c == CAT_FEM_DETAIL_3D
        or c == CAT_FEM_DETAIL_MASK
        or c == CAT_FEM_DETAIL_SUB
end

local function strip_ped(ped, label, is_watchdog, use_oc, char_hash)
    -- NPC undressing is disabled completely. Only Jason/Lucia (which always
    -- carry their protagonist char hash) may pass this point.
    if char_hash == nil then
        return 0
    end
    if not ped_alive(ped) or is_anchor_ped(ped) then
        return 0
    end
    if is_watchdog and auto_restrip_blocked[ped] then
        return 0
    end
    if not is_watchdog then
        auto_restrip_count[ped] = nil
        auto_restrip_blocked[ped] = nil
    end

    -- Cheap state read first: the maintenance pass must never allocate/copy an
    -- outfit collection unless the ped is actually wearing something to remove.
    local eq_kits = get_equipped_kits(ped)
    local is_npc = (char_hash == nil)
    local male = is_ped_male(ped)
    local prof = (not male) and get_female_random_profile(ped) or nil
    local existing_stab = stabilizer_kits[ped]
    local eq_cat_by_kit = {}
    local eq_item_by_kit = {}
    local has_anchor = false
    local eq_unwanted = 0

    for _, it in ipairs(eq_kits) do
        local c = u32(it.cat)
        local k = u32(it.kit)
        local is_stab = existing_stab ~= nil and existing_stab[k] == true
        if k ~= 0 then
            eq_cat_by_kit[k] = c
            eq_item_by_kit[k] = it
        end
        local is_prot_eq = is_protected_equipment(k, c)
        if is_prot_eq or is_stab then
            has_anchor = true
        end
        if k ~= 0
            and CLOTHING_CATEGORY_HASHES[c] ~= nil
            and not PROTECTED_KITS[k]
            and not PROTECTED_ANATOMY_CATEGORIES[c]
            and not is_prot_eq
            and not is_stab then
            eq_unwanted += 1
        end
    end

    local lucia_needs_update = false
    if char_hash == LUCIA_HASH and prof then
        local has_v3d_prom = false
        for _, it in ipairs(eq_kits) do
            local c = u32(it.cat)
            local k = u32(it.kit)
            local st = u32(it.state)
            if (not prof.has_hair) and (FEMALE_PUBIC_HAIR_CATS[c] or FEMALE_PUBIC_HAIR_KITS[k]) and st ~= GENITAL_HIDDEN_STATE then
                lucia_needs_update = true
            end
            if k == 0x5BA5864B and st == prof.detail_state then
                has_v3d_prom = true
            end
        end
        if not has_v3d_prom and not is_watchdog then
            lucia_needs_update = true
        end
    end

    -- Watchdog no-op: no clothing on the ped and no anatomy work pending.
    if is_watchdog and eq_unwanted == 0 and not lucia_needs_update
        and (not is_npc or anatomy_done[ped] or (anatomy_attempts[ped] or 0) >= 3) then
        return 0
    end

    ensure_donor_models_streamed()
    pcall(vise.native.call, "PED::_REQUEST_PED_ALL_PROPS_VISIBILITY", "h,b->", ped, false)

    local base_kits = get_base_outfit_kits(ped)
    capture_ped_anatomy_pin(ped, eq_kits, char_hash)
    local _, _, _, tier = inspect_ped_skin_and_rig(eq_kits)
    local mr1_warm = male and (kit_anchor_male_ready or is_mr1_kit_store_warm())
    if mr1_warm then
        kit_anchor_male_ready = true
    end

    local already_v35 = is_npc and ped_has_clean_v35_anatomy(ped, eq_kits, male)
    if already_v35 then
        anatomy_done[ped] = true
    elseif is_npc and ((not is_watchdog) or ((anatomy_attempts[ped] or 0) < 3)) then
        anatomy_done[ped] = nil
    end
    local needs_anatomy = is_npc and (not anatomy_done[ped]) and (not already_v35)

    if not is_watchdog then
        pcall(vise.native.call, "PED::KNOCK_OFF_PED_PROP", "h,b,b,b,b->", ped, true, true, true, true)
    end

    -- Read the ped's actual current outfit items. Apart from the restore snapshot
    -- this lets us catch clothing whose category is not in the known list yet.
    local current_items = get_full_outfit_kits(ped)
    if #current_items == 0 and #eq_kits > 0 then
        current_items = eq_kits
    end
    local full_kits = nil
    if saved_outfits[ped] == nil then
        full_kits = current_items
    end

    local to_remove = {}
    local direct_leaf_remove = {}
    local seen = {}
    for _, item in ipairs(base_kits) do
        local k = u32(item.kit)
        local c_eq = eq_cat_by_kit[k]
        local is_protected_anat = (c_eq ~= nil) and (
            PROTECTED_ANATOMY_CATEGORIES[c_eq] == true
            or c_eq == CAT_BODYNIPPLES
            or c_eq == CAT_BODYGENITALS
            or c_eq == CAT_FEM_DETAIL_3D
            or c_eq == CAT_FEM_DETAIL_MASK
            or c_eq == CAT_FEM_DETAIL_SUB
        )
        local keep_bush = (not male) and prof and prof.has_hair and (FEMALE_PUBIC_HAIR_KITS[k] or (c_eq ~= nil and FEMALE_PUBIC_HAIR_CATS[c_eq]))
        local keep_lucia_v3d = (char_hash == LUCIA_HASH) and (k == 0x5BA5864B or k == 0x446B58A5 or k == 0x9DF06B83)
        local is_stab = existing_stab ~= nil and existing_stab[k] == true
        local is_prot_eq = is_protected_equipment(k, c_eq)
        -- Only currently equipped, categorised clothing may be removed. Unknown
        -- composite/base kits (c_eq == nil) are left alone for every call: the base
        -- outfit copy also lists default pieces and can group face/head kits. This
        -- avoids both the old watchdog reapply loop and partial face mesh damage.
        local is_current_cloth = c_eq ~= nil and CLOTHING_CATEGORY_HASHES[c_eq] ~= nil
        if not PROTECTED_KITS[k] and not is_protected_anat and not is_stab and not is_prot_eq
            and not keep_bush and not keep_lucia_v3d and not seen[k]
            and is_current_cloth then
            seen[k] = true
            to_remove[#to_remove + 1] = item
            if (not use_oc) or is_current_cloth then
                direct_leaf_remove[#direct_leaf_remove + 1] = item
            end
        end
    end

    for _, item in ipairs(eq_kits) do
        local c = u32(item.cat)
        local k = u32(item.kit)
        local st = u32(item.state)
        local is_stab = existing_stab ~= nil and existing_stab[k] == true
        local is_prot_eq = is_protected_equipment(k, c)
        local is_cloth = (CLOTHING_CATEGORY_HASHES[c] ~= nil)
            and (not PROTECTED_ANATOMY_CATEGORIES[c])
            and (not is_prot_eq)
            and (not is_stab)
        local is_fem_bush = (not male) and prof and (not prof.has_hair)
            and (FEMALE_PUBIC_HAIR_CATS[c] or FEMALE_PUBIC_HAIR_KITS[k]) and (st ~= GENITAL_HIDDEN_STATE)
        local is_bad_hero = is_npc and (not male) and HERO_LIGHT_ONLY_FEM_KITS[k]
        local is_bad_male_gen = is_npc and male and mr1_warm and (c == CAT_BODYGENITALS) and is_mismatched_male_genital(k, st, tier)
        if is_bad_male_gen and not seen[k] then
            seen[k] = true
            to_remove[#to_remove + 1] = item
        elseif not PROTECTED_KITS[k] and not PROTECTED_ANATOMY_CATEGORIES[c]
            and (not is_prot_eq) and (not is_stab)
            and not seen[k] and (is_cloth or is_fem_bush or is_bad_hero) then
            seen[k] = true
            to_remove[#to_remove + 1] = item
            if (not use_oc) or is_cloth or is_bad_hero then
                direct_leaf_remove[#direct_leaf_remove + 1] = item
            end
        end
    end

    -- Fallback for clothing the known-category list did not name (for example
    -- outfit-specific shirts/boots). Only items that are present in the ped's
    -- actual outfit AND have an equipped category that is not protected skin or
    -- equipment are considered, so head/beard/body kits remain untouched.
    local extra_count = 0
    local unmapped_count = 0
    for _, item in ipairs(current_items) do
        local k = u32(item.kit)
        local eq = eq_item_by_kit[k]
        if eq ~= nil then
            if not seen[k] and not PROTECTED_KITS[k] then
                local c = u32(eq.cat)
                local is_stab = existing_stab ~= nil and existing_stab[k] == true
                local is_prot_eq = is_protected_equipment(k, c)
                if (not is_protected_skin_category(c)) and (not is_prot_eq) and (not is_stab) then
                    seen[k] = true
                    to_remove[#to_remove + 1] = item
                    direct_leaf_remove[#direct_leaf_remove + 1] = item
                    extra_count += 1
                end
            end
        else
            unmapped_count += 1
        end
    end
    if extra_count > 0 then
        vise.log(string.format("minimal_outfits: extra strip %s kits=%d", label, extra_count))
    end
    if unmapped_count > 0 and not is_watchdog then
        vise.log(string.format("minimal_outfits: unmapped current items %s count=%d", label, unmapped_count))
    end

    -- No holster/accessory anchor on this ped: keep one low-visibility garment
    -- instead of stripping the outfit completely empty. That stops the game
    -- from auto-dressing the ped and avoids a strip/re-dress loop.
    if ENABLE_FALLBACK_STABILIZER and not has_anchor and #to_remove > 0 then
        local function has_kit(list, kit)
            for _, v in ipairs(list) do
                if u32(v.kit) == kit then
                    return true
                end
            end
            return false
        end

        local best_kit = nil
        local best_rank = nil
        for _, item in ipairs(eq_kits) do
            local c = u32(item.cat)
            local k = u32(item.kit)
            local cname = CLOTHING_CATEGORY_HASHES[c]
            if k ~= 0
                and cname ~= nil
                and not PROTECTED_KITS[k]
                and not PROTECTED_ANATOMY_CATEGORIES[c]
                and not is_protected_equipment(k, c)
                and not STABILIZER_EXCLUDED_CATEGORIES[cname]
                and has_kit(to_remove, k) then
                local rank = STABILIZER_CATEGORY_RANK[cname] or 60
                if best_rank == nil or rank < best_rank then
                    best_rank = rank
                    best_kit = k
                end
            end
        end

        if best_kit ~= nil then
            local stab = stabilizer_kits[ped]
            if stab == nil then
                stab = {}
                stabilizer_kits[ped] = stab
            end
            stab[best_kit] = true
            has_anchor = true

            local function without_kit(list, kit)
                local out = {}
                for _, v in ipairs(list) do
                    if u32(v.kit) ~= kit then
                        out[#out + 1] = v
                    end
                end
                return out
            end

            to_remove = without_kit(to_remove, best_kit)
            direct_leaf_remove = without_kit(direct_leaf_remove, best_kit)
            vise.log(string.format("minimal_outfits: stabilizer kept for %s (kit=0x%08X)", label, best_kit))
        end
    end

    if #to_remove == 0 and (not needs_anatomy) and (not lucia_needs_update) then
        return 0
    end

    if is_watchdog then
        local cnt = (auto_restrip_count[ped] or 0) + 1
        auto_restrip_count[ped] = cnt
        if MAX_AUTO_RESTRIPS > 0 and cnt > MAX_AUTO_RESTRIPS then
            auto_restrip_blocked[ped] = true
            vise.log(string.format("minimal_outfits: auto-restrip limit reached for %s; leaving it alone", label))
            return 0
        end
    end

    save_ped_snapshot(ped, to_remove, full_kits, char_hash)

    if #direct_leaf_remove > 0 then
        if native_present("PED::_REMOVE_OUTFIT_KIT_FROM_PED") then
            for _, item in ipairs(direct_leaf_remove) do
                pcall(vise.native.call, "PED::_REMOVE_OUTFIT_KIT_FROM_PED", "h,u32->", ped, item.kit)
            end
        end
        vise.log(string.format("minimal_outfits: direct strip %s kits=%d", label, #direct_leaf_remove))
    end

    -- Stripping is intentionally direct per-item only (_REMOVE_OUTFIT_KIT_FROM_PED).
    -- The old outfit-collection strip job re-copied the ped, removed kits and
    -- re-inserted anatomy pins; that reapplication could corrupt composite facial
    -- kits (beard/moustache lines). Restore still uses one collection apply.
    return #to_remove
end

local function get_nearby_peds_array(player_ped, partner_ped)
    local out = {}
    if not can_read_memory() or not native_present("PED::GET_PED_NEARBY_PEDS") then
        return out, "missing"
    end
    local buf = buffer.create(2048)
    buffer.writei32(buf, 0, 32)
    local ok = pcall(vise.native.call, "PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", player_ped, buf, -1)
    if not ok then
        return out, "call_failed"
    end
    local ptr = ptr_from_buf(buf)
    if ptr < 0x10000 then
        return out, "null_ptr"
    end

    local arr, err = read_script_array(ptr, 16, 128)
    if not arr then
        return out, err
    end

    if not probed_nearby then
        probed_nearby = true
        vise.log(string.format("minimal_outfits: nearby array OK ptr=0x%X count=%d stride=16", ptr, arr.count))
    end

    local has_human = native_present("PED::IS_PED_HUMAN")
    local seen = { [player_ped] = true }
    if partner_ped then
        seen[partner_ped] = true
    end
    if kit_anchor_fem then
        seen[kit_anchor_fem] = true
    end
    if kit_anchor_fem_curvy then
        seen[kit_anchor_fem_curvy] = true
    end
    if kit_anchor_male then
        seen[kit_anchor_male] = true
    end
    for i = 0, arr.count - 1 do
        if #out >= MAX_NPCS_PER_SWEEP then
            break
        end
        local cand = buffer.readstring(arr.mem, 0x28 + i * 16, 16)
        if ped_alive(cand) and not seen[cand] then
            seen[cand] = true
            local is_human = true
            if has_human then
                local ok_h, hres = pcall(vise.native.call, "PED::IS_PED_HUMAN", "h->b", cand)
                if ok_h then
                    is_human = (hres == true)
                end
            end
            if is_human then
                out[#out + 1] = cand
            end
        end
    end
    return out, nil
end

local function find_nearby_npcs(player_ped, partner_ped, dense)
    local found = {}
    local seen = { [player_ped] = true }
    if partner_ped then
        seen[partner_ped] = true
    end
    if kit_anchor_fem then
        seen[kit_anchor_fem] = true
    end
    if kit_anchor_fem_curvy then
        seen[kit_anchor_fem_curvy] = true
    end
    if kit_anchor_male then
        seen[kit_anchor_male] = true
    end

    local near_arr = get_nearby_peds_array(player_ped, partner_ped)
    for _, cand in ipairs(near_arr) do
        if not seen[cand] and #found < MAX_NPCS_PER_SWEEP then
            seen[cand] = true
            found[#found + 1] = cand
        end
    end

    if #found >= MAX_NPCS_PER_SWEEP then
        return found
    end

    local ok_pos, px, py, pz = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", player_ped, true)
    if not ok_pos or type(px) ~= "number" then
        return found
    end

    local probes = {}
    if dense then
        probes[#probes + 1] = { x = px, y = py, z = pz, r = 18.0 }
        for i = 0, 7 do
            local ang = (i * math.pi) / 4.0
            probes[#probes + 1] = { x = px + math.cos(ang) * 4.0, y = py + math.sin(ang) * 4.0, z = pz, r = 4.0 }
            probes[#probes + 1] = { x = px + math.cos(ang) * 10.0, y = py + math.sin(ang) * 10.0, z = pz, r = 6.5 }
        end
    else
        probes[#probes + 1] = { x = px, y = py, z = pz, r = 14.0 }
    end

    local has_human = native_present("PED::IS_PED_HUMAN")
    local out_ped = buffer.create(16)
    for _, pr in ipairs(probes) do
        if #found >= MAX_NPCS_PER_SWEEP then
            break
        end
        buffer.fill(out_ped, 0, 0, 16)
        local ok, hit = pcall(
            vise.native.call,
            "PED::GET_CLOSEST_PED",
            "v3,f32,b,b,buf,b,b,b,b->b",
            pr.x, pr.y, pr.z, pr.r,
            true, true, out_ped,
            false, false, false, false
        )
        if ok and hit == true then
            local cand = buffer.readstring(out_ped, 0, 16)
            if ped_alive(cand) and not seen[cand] then
                seen[cand] = true
                local is_human = true
                if has_human then
                    local ok_h, hres = pcall(vise.native.call, "PED::IS_PED_HUMAN", "h->b", cand)
                    if ok_h then
                        is_human = (hres == true)
                    end
                end
                if is_human then
                    found[#found + 1] = cand
                end
            end
        end
    end
    return found
end

local function is_safe_ambient_ped_to_swap(cand, player_ped, partner_ped)
    if cand == player_ped or cand == partner_ped or is_anchor_ped(cand) then
        return false
    end
    if street_spawned[cand] or swap_in_flight[cand] or swap_skip_peds[cand] then
        return false
    end
    if native_present("PED::IS_PED_A_PLAYER") then
        local ok_p, is_p = pcall(vise.native.call, "PED::IS_PED_A_PLAYER", "h->b", cand)
        if ok_p and is_p == true then
            swap_skip_peds[cand] = true
            return false
        end
    end
    if native_present("ENTITY::IS_ENTITY_A_MISSION_ENTITY") then
        local ok_m, is_m = pcall(vise.native.call, "ENTITY::IS_ENTITY_A_MISSION_ENTITY", "h->b", cand)
        if ok_m and is_m == true then
            swap_skip_peds[cand] = true
            return false
        end
    end
    if native_present("PED::IS_PED_IN_ANY_VEHICLE") then
        local ok_v, in_v = pcall(vise.native.call, "PED::IS_PED_IN_ANY_VEHICLE", "h,b->b", cand, true)
        if ok_v and in_v == true then
            return false
        end
    end
    if native_present("PED::IS_PED_IN_COMBAT") then
        local ok_c, in_c = pcall(vise.native.call, "PED::IS_PED_IN_COMBAT", "h,h->b", cand, player_ped)
        if ok_c and in_c == true then
            swap_skip_peds[cand] = true
            return false
        end
    end
    if native_present("WEAPON::IS_PED_ARMED") then
        local ok_w, armed = pcall(vise.native.call, "WEAPON::IS_PED_ARMED", "h,i32->b", cand, 4)
        if ok_w and armed == true then
            swap_skip_peds[cand] = true
            return false
        end
    end
    if native_present("ENTITY::GET_ENTITY_MODEL") then
        local ok_md, mh = pcall(vise.native.call, "ENTITY::GET_ENTITY_MODEL", "h->u64", cand)
        if ok_md then
            local norm = normalize_hash64(mh)
            if norm and (NUDIST_MODEL_HASHES[norm] or PROTECTED_MODEL_HASHES[norm]) then
                swap_skip_peds[cand] = true
                return false
            end
        end
    end
    return true
end

local function prune_street_spawned(px, py, pz)
    local count = 0
    for npc, _ in pairs(street_spawned) do
        if not ped_alive(npc) then
            street_spawned[npc] = nil
            if street_cast then
                pcall(function() street_cast:untrack(npc) end)
            end
        else
            local ok_c, nx, ny, nz = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", npc, true)
            if ok_c and type(nx) == "number" then
                local dx, dy, dz = nx - px, ny - py, nz - pz
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                if dist > STREET_PRUNE_DIST then
                    street_spawned[npc] = nil
                    if street_cast then
                        pcall(function() street_cast:untrack(npc) end)
                    end
                    delete_ambient_ped(npc)
                else
                    count += 1
                end
            else
                count += 1
            end
        end
    end
    return count
end

local function run_street_anatomy_sweep(player_ped, partner_ped)
    if not street_cast then
        return 0
    end
    local ok_pos, px, py, pz = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", player_ped, true)
    if not ok_pos or type(px) ~= "number" then
        return 0
    end

    local live_count = prune_street_spawned(px, py, pz)
    if live_count >= MAX_STREET_ANAT_NPCS or active_swap_count >= MAX_CONCURRENT_SWAPS then
        return 0
    end

    local near = find_nearby_npcs(player_ped, partner_ped, false)
    local started = 0

    for _, cand in ipairs(near) do
        if (live_count + active_swap_count) >= MAX_STREET_ANAT_NPCS or active_swap_count >= MAX_CONCURRENT_SWAPS then
            break
        end
        if is_safe_ambient_ped_to_swap(cand, player_ped, partner_ped) then
            local ok_c, cx, cy, cz = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", cand, true)
            if ok_c and type(cx) == "number" then
                local dx, dy, dz = cx - px, cy - py, cz - pz
                local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
                if dist >= STREET_SWAP_MIN_DIST and dist <= STREET_SWAP_MAX_DIST then
                    local hdg_deg = 0.0
                    if native_present("ENTITY::GET_ENTITY_HEADING") then
                        local ok_h, hd = pcall(vise.native.call, "ENTITY::GET_ENTITY_HEADING", "h->f32", cand)
                        if ok_h and type(hd) == "number" then
                            hdg_deg = hd
                        end
                    end
                    local male = is_ped_male(cand)
                    local model_name
                    if male then
                        male_pool_idx = (male_pool_idx % #MALE_NUDIST_POOL) + 1
                        model_name = MALE_NUDIST_POOL[male_pool_idx]
                    else
                        female_pool_idx = (female_pool_idx % #FEMALE_NUDIST_POOL) + 1
                        model_name = FEMALE_NUDIST_POOL[female_pool_idx]
                    end

                    swap_in_flight[cand] = true
                    active_swap_count += 1
                    started += 1

                    street_cast:spawn_async({
                        model = model_name,
                        x = cx,
                        y = cy,
                        z = cz,
                        heading = math.rad(hdg_deg),
                        search_radius = 12.0,
                        async_candidates = collect_spawn_candidates,
                        snap_ground = true,
                        mission_entity = true,
                        block_non_temp_events = false,
                        behavior = "wander",
                        wander_radius = 40.0,
                        timeout_ms = 6500,
                    }, function(new_npc, _)
                        swap_in_flight[cand] = nil
                        active_swap_count = math.max(0, active_swap_count - 1)

                        if not anatomic_street_mode then
                            if new_npc and ped_alive(new_npc) then
                                delete_ambient_ped(new_npc)
                            end
                            return
                        end

                        if new_npc and ped_alive(new_npc) then
                            if native_present("ENTITY::SET_ENTITY_HEADING") then
                                pcall(vise.native.call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", new_npc, hdg_deg)
                            end
                            saved_outfits[cand] = nil
                            tracked_npcs[cand] = nil
                            ped_hair_choice[cand] = nil
                            delete_ambient_ped(cand)

                            street_spawned[new_npc] = true
                            tracked_npcs[new_npc] = true
                            strip_ped(new_npc, "street_3d", false, true, nil)
                        else
                            swap_skip_peds[cand] = true
                        end
                    end)
                end
            end
        end
    end
    return started
end

local function clear_street_anatomy_npcs()
    anatomic_street_mode = false
    swap_in_flight = {}
    active_swap_count = 0
    swap_skip_peds = {}
    for npc, _ in pairs(street_spawned) do
        saved_outfits[npc] = nil
        tracked_npcs[npc] = nil
        ped_hair_choice[npc] = nil
    end
    street_spawned = {}
    if street_cast then
        pcall(function()
            street_cast:cleanup("delete")
        end)
    end
end

local function resolve_protagonist_restore_kits(ped, char_hash)
    local entry = saved_outfits[ped]
    if entry and #entry.kits > 0 then
        return entry.kits, entry.full_kits
    end
    local from_store = load_char_kits_from_storage(char_hash)
    if #from_store > 0 then
        return from_store, {}
    end
    local from_perschar = get_perschar_stored_kits(char_hash)
    if #from_perschar > 0 then
        return from_perschar, {}
    end
    return {}, {}
end

local function cancel_jobs_for_ped(ped, kind_filter)
    if not ped then
        return
    end
    local q_idx = 1
    while q_idx <= #job_queue do
        local j = job_queue[q_idx]
        if j.ped == ped and (kind_filter == nil or j.kind == kind_filter) then
            table.remove(job_queue, q_idx)
        else
            q_idx += 1
        end
    end
    local a_idx = 1
    while a_idx <= #active_jobs do
        local aj = active_jobs[a_idx]
        if aj.ped == ped and (kind_filter == nil or aj.kind == kind_filter) then
            if aj.collection then
                pcall(vise.native.call, "MISC::_RELEASE_OUTFIT_COLLECTION", "u32->", aj.collection)
            end
            table.remove(active_jobs, a_idx)
        else
            a_idx += 1
        end
    end
end

local function restore_protagonists_only(player_ped, partner)
    local player_ch = get_player_char_hash()
    local partner_ch = get_partner_char_hash(player_ch)

    cancel_jobs_for_ped(player_ped, "strip")
    pcall(vise.native.call, "PED::_RESET_ALL_PED_PROPS_VISIBILITY", "h->", player_ped)
    pcall(vise.native.call, "PED::_REQUEST_PED_ALL_PROPS_VISIBILITY", "h,b->", player_ped, true)
    local p_kits, p_full = resolve_protagonist_restore_kits(player_ped, player_ch)
    if saved_outfits[player_ped] ~= nil or #p_kits > 0 or #p_full > 0 then
        enqueue_job("restore", player_ped, p_kits, p_full, "player", player_ch, true, false, false)
    end

    if partner then
        cancel_jobs_for_ped(partner, "strip")
        pcall(vise.native.call, "PED::_RESET_ALL_PED_PROPS_VISIBILITY", "h->", partner)
        pcall(vise.native.call, "PED::_REQUEST_PED_ALL_PROPS_VISIBILITY", "h,b->", partner, true)
        local pt_kits, pt_full = resolve_protagonist_restore_kits(partner, partner_ch)
        if saved_outfits[partner] ~= nil or #pt_kits > 0 or #pt_full > 0 then
            enqueue_job("restore", partner, pt_kits, pt_full, "partner", partner_ch, true, false, false)
        end
    end
end

local function restore_all_saved(player_ped, partner)
    strip_mode = false
    strip_protagonists = false
    clear_street_anatomy_npcs()
    job_queue = {}
    cancel_all_active_jobs()
    pending_verifies = {}
    tracked_npcs = {}
    anatomy_done = {}
    anatomy_attempts = {}
    oc_strip_cooldown = {}
    stabilizer_kits = {}
    auto_restrip_count = {}
    auto_restrip_blocked = {}
    ped_hair_choice = {}

    local player_ch = get_player_char_hash()
    local partner_ch = get_partner_char_hash(player_ch)

    pcall(vise.native.call, "PED::_RESET_ALL_PED_PROPS_VISIBILITY", "h->", player_ped)
    pcall(vise.native.call, "PED::_REQUEST_PED_ALL_PROPS_VISIBILITY", "h,b->", player_ped, true)
    if partner then
        pcall(vise.native.call, "PED::_RESET_ALL_PED_PROPS_VISIBILITY", "h->", partner)
        pcall(vise.native.call, "PED::_REQUEST_PED_ALL_PROPS_VISIBILITY", "h,b->", partner, true)
    end

    local queued = 0
    local handled = { [player_ped] = true }
    if kit_anchor_fem then
        handled[kit_anchor_fem] = true
    end
    if kit_anchor_fem_curvy then
        handled[kit_anchor_fem_curvy] = true
    end
    if kit_anchor_male then
        handled[kit_anchor_male] = true
    end

    local p_kits, p_full = resolve_protagonist_restore_kits(player_ped, player_ch)
    if #p_kits > 0 or #p_full > 0 then
        if enqueue_job("restore", player_ped, p_kits, p_full, "player", player_ch, false, false, false) then
            queued += 1
        end
    end

    if partner then
        local pt_kits, pt_full = resolve_protagonist_restore_kits(partner, partner_ch)
        if #pt_kits > 0 or #pt_full > 0 then
            if enqueue_job("restore", partner, pt_kits, pt_full, "partner", partner_ch, false, false, false) then
                queued += 1
            end
        end
        handled[partner] = true
    end

    for ped, entry in pairs(saved_outfits) do
        if not handled[ped] then
            local has_inj = (entry.injected and next(entry.injected) ~= nil)
            if ped_alive(ped) and (#entry.kits > 0 or #entry.full_kits > 0 or has_inj) then
                pcall(vise.native.call, "PED::_RESET_ALL_PED_PROPS_VISIBILITY", "h->", ped)
                pcall(vise.native.call, "PED::_REQUEST_PED_ALL_PROPS_VISIBILITY", "h,b->", ped, true)
                if enqueue_job("restore", ped, entry.kits, entry.full_kits, "npc#" .. tostring(queued + 1), nil, false, false, false) then
                    queued += 1
                end
            else
                saved_outfits[ped] = nil
            end
        end
    end

    if nudist_cast then
        pcall(function()
            nudist_cast:cleanup("delete")
        end)
    end
    return queued
end

local function spawn_next_nudist_npc(player_ped)
    if not nudist_cast then
        show_toast("Director NPC no disponible")
        return
    end
    local ok_pos, px, py, pz = pcall(vise.native.call, "ENTITY::GET_ENTITY_COORDS", "h,b->v3", player_ped, true)
    if not ok_pos or type(px) ~= "number" then
        return
    end
    local hdg_deg = 0.0
    if native_present("ENTITY::GET_ENTITY_HEADING") then
        local ok_h, hd = pcall(vise.native.call, "ENTITY::GET_ENTITY_HEADING", "h->f32", player_ped)
        if ok_h and type(hd) == "number" then
            hdg_deg = hd
        end
    end

    nudist_idx = (nudist_idx % #NUDIST_MODELS) + 1
    preview_slot_idx = (preview_slot_idx % 5) + 1
    local slot_deg = (preview_slot_idx - 3) * 19.0
    local entry = NUDIST_MODELS[nudist_idx]
    local cur_idx = nudist_idx
    local rad = math.rad(hdg_deg + slot_deg)
    local dist = 2.4 + (preview_slot_idx % 2) * 0.45
    local sx = px - math.sin(rad) * dist
    local sy = py + math.cos(rad) * dist
    local face_deg = (hdg_deg + slot_deg + 180.0) % 360.0

    show_toast(string.format("Cargando vista previa [%d/%d]...", cur_idx, #NUDIST_MODELS))

    nudist_cast:spawn_async({
        model = entry.model,
        x = sx,
        y = sy,
        z = pz,
        heading = math.rad(face_deg),
        search_radius = 12.0,
        async_candidates = collect_spawn_candidates,
        snap_ground = true,
        block_non_temp_events = true,
        behavior = "none",
        timeout_ms = 8000,
    }, function(npc, err)
        if npc and ped_alive(npc) then
            if native_present("ENTITY::SET_ENTITY_HEADING") then
                pcall(vise.native.call, "ENTITY::SET_ENTITY_HEADING", "h,f32->", npc, face_deg)
            end
            strip_ped(npc, "nudist_preview", false, true, nil)
            show_toast(string.format("Vista previa [%d/%d] lista", cur_idx, #NUDIST_MODELS))
        else
            vise.log(string.format("minimal_outfits: fallo preview [%d/%d] %s: %s", cur_idx, #NUDIST_MODELS, entry.model, tostring(err)))
            show_toast(string.format("Reintenta vista previa [%d/%d]", cur_idx, #NUDIST_MODELS))
        end
    end)
end

-- Protagonist-only strip. NPC stripping is intentionally not reachable here.
local function run_full_strip(player_ped, partner, is_watchdog)
    if is_character_swap_active() then
        return 0
    end
    local player_ch = get_player_char_hash()
    if not ped_matches_char(player_ped, player_ch) then
        return 0
    end
    maintain_kit_anchor(player_ped)
    local sent = 0
    local partner_ch = get_partner_char_hash(player_ch)
    sent += strip_ped(player_ped, "player", is_watchdog, true, player_ch)
    if partner and ped_matches_char(partner, partner_ch) then
        sent += strip_ped(partner, "partner", is_watchdog, true, partner_ch)
    end
    return sent
end

vise.on_tick(function(dt)
    local step = 0.016
    if type(dt) == "number" and dt > 0 and dt < 1.0 then
        step = dt
    end
    elapsed += step

    if nudist_cast then
        pcall(function() nudist_cast:tick(step) end)
    end
    if street_cast then
        pcall(function() street_cast:tick(step) end)
    end
    if anchor_cast then
        pcall(function() anchor_cast:tick(step) end)
    end

    local cur_ped = get_player_ped()
    if cur_ped ~= nil then
        if not donors_requested then
            ensure_donor_models_streamed()
        end
        local need_anchors = (not kit_anchor_fem_ready and not kit_anchor_fem_spawning)
            or (not kit_anchor_fem_curvy_ready and not kit_anchor_fem_curvy_spawning)
            or (not kit_anchor_male_ready and not kit_anchor_male_spawning)
        if elapsed >= next_anchor_check or need_anchors then
            next_anchor_check = elapsed + ANCHOR_CHECK_INTERVAL
            maintain_kit_anchor(cur_ped)
        end
    end

    local v_idx = 1
    while v_idx <= #pending_verifies do
        local pv = pending_verifies[v_idx]
        if elapsed >= pv.at then
            if ped_alive(pv.ped) then
                local eq_v = get_equipped_kits(pv.ped)
                local ok_v = ped_has_clean_v35_anatomy(pv.ped, eq_v, pv.male)
                if not ok_v and pv.tries < 4 then
                    anatomy_done[pv.ped] = nil
                end
                local up_h, low_h, sk_h, tier = inspect_ped_skin_and_rig(eq_v)
                local hair_tag = "m"
                if not pv.male then
                    local pf = get_female_random_profile(pv.ped)
                    hair_tag = pf.has_hair and ("hair#" .. tostring(pf.hair_style)) or "shaved"
                end
                vise.log(string.format(
                    "minimal_outfits: v35_verify %s male=%s tier=%s style=%s ok=%s up=0x%08X low=0x%08X skin=0x%08X",
                    pv.label, tostring(pv.male), tier, hair_tag, tostring(ok_v), up_h, low_h, sk_h
                ))
            end
            table.remove(pending_verifies, v_idx)
        else
            v_idx += 1
        end
    end

    tick_jobs(step)

    -- After game start / save load, check the persistent guard snapshot once per
    -- player ped. If the last session exited before saving the F12 restore, the
    -- missing clothes are put back automatically.
    if cur_ped and not strip_mode and elapsed >= 4.0 and guard_checked_ped ~= cur_ped
        and not is_character_swap_active() then
        local pch = get_player_char_hash()
        if pch and get_player_ped() == cur_ped then
            guard_checked_ped = cur_ped
            local gk = load_guard_kits(pch)
            if #gk > 0 and ped_matches_char(cur_ped, pch) then
                enqueue_job("guard", cur_ped, gk, nil, "guard_player", pch, false, false, false)
            end
            local partner = get_partner_ped()
            local ptch = get_partner_char_hash(pch)
            if partner and ptch and ped_matches_char(partner, ptch) then
                local gk2 = load_guard_kits(ptch)
                if #gk2 > 0 then
                    enqueue_job("guard", partner, gk2, nil, "guard_partner", ptch, false, false, false)
                end
            end
        end
    end

    if key_pressed(VK_F12) then
        if not cur_ped then
            show_toast("Carga una partida primero")
            return
        end

        -- Never act while the game is swapping Jason/Lucia; the player hash can lag
        -- behind the live ped and mix one protagonist's outfit into the other.
        if is_character_swap_active() then
            return
        end

        -- Only plain F12 is active. Modifier combinations no longer trigger NPC
        -- stripping, preview spawning or a separate restore mode.
        local shift = vise.input.is_key_down(VK_SHIFT)
        local ctrl = vise.input.is_key_down(VK_CTRL)
        local alt = vise.input.is_key_down(VK_ALT) or vise.input.is_key_down(VK_LALT) or vise.input.is_key_down(VK_RALT)
        if shift or ctrl or alt then
            return
        end

        local partner = get_partner_ped()
        local was_undressed = strip_protagonists
            or (saved_outfits[cur_ped] ~= nil)
            or (partner ~= nil and saved_outfits[partner] ~= nil)

        if was_undressed then
            restore_all_saved(cur_ped, partner)
            show_toast("Ropa restaurada - guarda antes de salir")
            return
        end

        if not strip_mode then
            hair_session_salt = u32(hair_session_salt + math.floor(elapsed * 997) + 19)
            ped_hair_choice = {}
        end
        cancel_jobs_for_ped(cur_ped, "restore")
        cancel_jobs_for_ped(cur_ped, "guard")
        if partner then
            cancel_jobs_for_ped(partner, "restore")
            cancel_jobs_for_ped(partner, "guard")
        end
        strip_mode = true
        include_npcs = false
        strip_protagonists = true
        auto_restrip_count = {}
        auto_restrip_blocked = {}
        next_watchdog = elapsed + WATCHDOG_INTERVAL
        pcall(vise.native.call, "PED::_SET_PRESET_OUTFIT_FOR_PED", "h,u32->b", cur_ped, 0)
        if partner then
            pcall(vise.native.call, "PED::_SET_PRESET_OUTFIT_FOR_PED", "h,u32->b", partner, 0)
        end
        run_full_strip(cur_ped, partner, false)
        show_toast("GG + pareja")
        return
    end

    if anatomic_street_mode and elapsed >= next_street_swap then
        next_street_swap = elapsed + STREET_SWAP_INTERVAL
        if cur_ped then
            run_street_anatomy_sweep(cur_ped, get_partner_ped())
        end
    end

    if strip_mode and elapsed >= next_watchdog and not is_character_swap_active() then
        next_watchdog = elapsed + WATCHDOG_INTERVAL
        if cur_ped and strip_protagonists then
            local partner = get_partner_ped()
            local player_ch = get_player_char_hash()
            local partner_ch = get_partner_char_hash(player_ch)
            strip_ped(cur_ped, "player_wd", true, true, player_ch)
            if partner then
                strip_ped(partner, "partner_wd", true, true, partner_ch)
            end
        end
    end
end)

-- HUD ultra-sutil: sin cartel permanente en pantalla para no ensuciar capturas; solo aviso discreto de 2.4s al pulsar tecla
vise.ui.on_hud(function()
    if toast_text ~= "" and elapsed < toast_until then
        local remain = toast_until - elapsed
        local fade = math.min(1.0, remain / 0.45)
        local w = math.max(190, math.min(420, 28 + #toast_text * 8))
        vise.ui.draw_rect(22, 22, w, 26, 0.06, 0.07, 0.09, 0.62 * fade, 5.0)
        vise.ui.draw_text(32, 28, "MO · " .. toast_text, 0.86, 0.90, 0.94, 0.92 * fade)
    end
end)

if type(vise.on_unload) == "function" then
    pcall(vise.on_unload, function()
        cancel_all_active_jobs()
        clear_street_anatomy_npcs()
        clear_kit_anchor()
        release_donor_models()
    end)
end

vise.log(string.format(
    "minimal_outfits v3.7 protag-only-r13 cargado OK | mem=%s store=%s nd=%s",
    tostring(can_read_memory()), tostring(has_storage()), tostring(has_director)
))
