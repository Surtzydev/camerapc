require 'lib.monetloader'
local imgui   = require 'mimgui'
local fa      = require('fAwesome6')
local ffi     = require 'ffi'
local bit     = require 'bit'
local inicfg  = require 'inicfg'
local memory  = require 'memory'
local SAMemory = require 'SAMemory'
local encoding = require 'encoding'
encoding.default = 'CP1251'
local sc      = pcall(require, 'supericon') and require('supericon')

SAMemory.require('CCamera')
local camera = SAMemory.camera

ffi.cdef[[
    extern float _ZN6CTimer12ms_fTimeStepE;
    void _Z12AND_OpenLinkPKc(const char* link);
    void _ZN7CCamera13SetNewCamModeEi(int mode);
    void _ZN7CCamera35SetParametersForScriptInterpolationEffj(float targetH, float targetV, unsigned int time);
]]
local gta  = ffi.load('GTASA')
local BASE = MONET_GTASA_BASE

local SW, SH           = getScreenResolution()
local DPI              = MONET_DPI_SCALE or 1
local LCRR     = 0.09
local LPED       = 0.09
local SENSICARR  = 0.00064000 / 10.0
local SENSISCREEN    = 0.00064000 / 10.0
local MVM     = 1.2
local MVMX     = 1.6
local LVM   = 8.0
local LVMX   = 360.0

local cfg = inicfg.load({
    CameraEstatica = {
        sensibilidadeveh = 10,
        sensibilidadecamera    = 10,
        smooth   = false,
        idioma     = 0,
        cameraveh   = true
    }
}, '[Câmera Estática 2.1 - By SurtzyX]')

local ativo       = false
local camH        = 0
local camV        = 0
local camPC       = false
local camFix      = false
local angMira     = {h = 0, v = 0}
local estMirando  = false
local mX, mY, mZ = 0, 0, 0

local was_pressed      = false
local skip_first_frame = false

local interImGui   = imgui.new.bool(false)
local slCarro  = imgui.new.int(cfg.CameraEstatica.sensibilidadeveh)
local slPe     = imgui.new.int(cfg.CameraEstatica.sensibilidadecamera)
local remZoom  = imgui.new.bool(cfg.CameraEstatica.smooth)
local lang     = imgui.new.int(cfg.CameraEstatica.idioma)
local tabs      = imgui.new.int(1)
local camVeh    = imgui.new.bool(cfg.CameraEstatica.cameraveh)

local v = {}
v.dpi = MONET_DPI_SCALE or 1.0
v.mds = (MONET_DPI_SCALE or 0.3) * 0.72
v.novo = imgui.new
local v2 = function(x,y) return imgui.ImVec2(x,y) end
local v4 = function(r,g,b,a) return imgui.ImVec4(r,g,b,a) end
local cor = function(r,g,b,a) return imgui.ColorConvertFloat4ToU32(imgui.ImVec4(r,g,b,a)) end

local FONTE_ICO
local interCreditos = true
local InCreditos  = 0
local DCreditos = 60.0
local logado          = false
local compatibilidade = "Armeabi-v7a (32-bit)"

local TEMAS = {
    { nome = "Cyan",       r=0.10, g=0.90, b=0.85 },
    { nome = "Verde",      r=0.20, g=0.85, b=0.35 },
    { nome = "Amarelo",    r=0.95, g=0.80, b=0.10 },
    { nome = "Vermelho",   r=0.90, g=0.25, b=0.25 },
    { nome = "Roxo",       r=0.60, g=0.35, b=0.95 },
    { nome = "Laranja",    r=0.95, g=0.55, b=0.15 },
    { nome = "Branco",     r=0.95, g=0.95, b=0.96 },
    { nome = "Preto",      r=0.22, g=0.22, b=0.24 },
    { nome = "Rosa",       r=0.95, g=0.35, b=0.65 },
    { nome = "Lima",       r=0.65, g=0.90, b=0.15 },
    { nome = "Turquesa",   r=0.15, g=0.75, b=0.65 },
    { nome = "Dourado",    r=0.85, g=0.70, b=0.25 },
}
local temaAtual = 0

local PAL = {
    fundo      = v4(0.07,0.07,0.08,0.98),
    sidebar    = v4(0.045,0.045,0.05,1.0),
    campo      = v4(0.13,0.13,0.14,1.0),
    linha      = v4(1,1,1,0.06),
    branco     = v4(0.95,0.95,0.96,1.0),
    cinza      = v4(0.52,0.52,0.55,1.0),
    cinzaclaro = v4(0.72,0.72,0.75,1.0),
    vermelho   = v4(0.88,0.24,0.24,1.0),
    azul       = v4(0.30,0.42,0.90,1.0),
}

local function acento(a)
    a = a or 1.0
    local tm = TEMAS[temaAtual+1] or TEMAS[1]
    return v4(tm.r, tm.g, tm.b, a)
end

local function acentoU32(a)
    return imgui.ColorConvertFloat4ToU32(acento(a))
end

local NotasUPdate = {  
    [0] = {  
        {"[FIX]",  "Corrigido tremores e vibrações da câmera estática"},  
        {"[NEW]",  "Câmera estática funciona dentro de veículos"},  
        {"[FIX]",  "Corrigido bugs nos checkboxs"},  
        {"[NEW]",  "Sensibilidade da Câmera (Veiculos)"},  
        {"[FIX]",  "Corrigido bug da câmera descendo sozinha em veículos (v2.1)"},  
        {"[FIX]",  "Corrigido shakes ao virar rapidamente em veículos"},  
    },  
    [1] = {  
        {"[FIX]",  "Fixed camera shake and vibration"},  
        {"[NEW]",  "Static camera works inside vehicles"},  
        {"[FIX]",  "Fixed checkbox bugs"},  
        {"[NEW]",  "Camera sensitivity (Vehicles)"},  
        {"[FIX]",  "Fixed camera dropping issue in vehicles (v2.1)"},  
        {"[FIX]",  "Fixed shakes when turning quickly in vehicles"},  
    },  
    [2] = {  
        {"[FIX]",  "Corregido temblores y vibraciones de la cámara estática"},  
        {"[NEW]",  "Cámara estática funciona dentro de vehículos"},  
        {"[FIX]",  "Corregido errores en los checkboxes"},  
        {"[NEW]",  "Sensibilidad de la Cámara (Vehículos)"},  
        {"[FIX]",  "Corregido error de la cámara bajando sola en vehículos (v2.1)"},  
        {"[FIX]",  "Corregido temblores al girar rápidamente en vehículos"},  
    },  
}
  
local TXT = {  
    [0] = {  
        cfg = {  
            sensibilidadeveh = "Sensibilidade da Câmera (Veículos)",  
            sensibilidadecamera    = "Sensibilidade da Câmera",  
            smooth   = "Suavizar Movimento da Câmera",  
            cameraveh    = "Câmera Estática em Veículos",
        },  
        info = {  
            script       = "Câmera Estática Estilo PC",  
            versao       = "Versão 2.1",  
            autores      = "Autores: SurtzyX, bekasuyy",  
            NotasUPdate = "Novidades v2.1",  
            corinterface = "Cor da interface",
        },  
        geral = {  
            fechar = "Fechar",  
            config = "Configurações",  
            sobre  = "Sobre",  
            ligado = "Ativado",  
            desl   = "Desativado",  
        },  
    },  
    [1] = {  
        cfg = {  
            sensibilidadeveh = "Camera Sensitivity (Vehicles)",  
            sensibilidadecamera    = "Camera Sensitivity",  
            smooth   = "Smooth Camera Movement",  
            cameraveh    = "Static Camera in Vehicles",
        },  
        info = {  
            script       = "Static Camera PC Style",  
            versao       = "Version 2.1",  
            autores      = "Authors: SurtzyX, bekasuyy",  
            NotasUPdate = "What's New v2.1",  
            corinterface = "Interface color",
        },  
        geral = {  
            fechar = "Close",  
            config = "Settings",  
            sobre  = "About",  
            ligado = "Enabled",  
            desl   = "Disabled",  
        },  
    },  
    [2] = {  
        cfg = {  
            sensibilidadeveh = "Sensibilidad de la Cámara (Vehículos)",  
            sensibilidadecamera    = "Sensibilidad de la Cámara",  
            smooth   = "Suavizar Movimiento de la Cámara",  
            cameraveh    = "Cámara Estática en Vehículos",
        },  
        info = {  
            script       = "Cámara Estática Estilo PC",  
            versao       = "Versión 2.1",  
            autores      = "Autores: SurtzyX, bekasuyy",  
            NotasUPdate = "Novedades v2.1",  
            corinterface = "Color de interfaz",
        },  
        geral = {  
            fechar = "Cerrar",  
            config = "Configuración",  
            sobre  = "Acerca de",  
            ligado = "Activado",  
            desl   = "Desactivado",  
        },  
    },  
}

local function T(chave, secao)
    secao = secao or "cfg"
    local bloco = TXT[lang[0]]
    if bloco and bloco[secao] and bloco[secao][chave] then
        return bloco[secao][chave]
    end
    return chave
end

local function salvar()
    cfg.CameraEstatica.sensibilidadeveh = slCarro[0]
    cfg.CameraEstatica.sensibilidadecamera    = slPe[0]
    cfg.CameraEstatica.smooth   = remZoom[0]
    cfg.CameraEstatica.idioma     = lang[0]
    cfg.CameraEstatica.cameraveh   = camVeh[0]
    inicfg.save(cfg, '[Câmera Estática 2.1 - By SurtzyX]')
end

local PATCHES = {
    { addr = BASE + 0x003c2d50 + 0x0c68 },
    { addr = BASE + 0x003c2d50 + 0x1340 },
    { addr = BASE + 0x003c0250 + 0x1822 },
    { addr = BASE + 0x003c0250 + 0x1528 },
}

local function aPatch()
    if ativo then return end
    for _, p in ipairs(PATCHES) do
        local ptr = ffi.cast('uint8_t*', p.addr)
        memory.unprotect(tonumber(ffi.cast('uintptr_t', ptr)), 4)
        if not p.orig then
            p.orig = { ptr[0], ptr[1], ptr[2], ptr[3] }
        end
        ptr[0] = 0x00; ptr[1] = 0xBF; ptr[2] = 0x00; ptr[3] = 0xBF
    end
    ativo = true
end

local function rPatch()
    if not ativo then return end
    for _, p in ipairs(PATCHES) do
        if p.orig then
            local ptr = ffi.cast('uint8_t*', p.addr)
            ptr[0] = p.orig[1]; ptr[1] = p.orig[2]; ptr[2] = p.orig[3]; ptr[3] = p.orig[4]
        end
    end
    ativo = false
end

local function sensCarro() return SENSICARR * slCarro[0] end
local function sensPe()    return SENSISCREEN   * slPe[0]   end

local function mVell()
    if not isCharInAnyCar(PLAYER_PED) then return 1.0 end
    local carro = storeCarCharIsInNoSave(PLAYER_PED)
    local vel   = getCarSpeed(carro) * 3.6
    if vel <= LVM then return MVM end
    if vel >= LVMX then return MVMX end
    local t = (vel - LVM) / (LVMX - LVM)
    return MVM + t * (MVMX - MVM)
end

local MODELOS_AERONAVE = {
    [417]=true,[465]=true,[487]=true,[488]=true,[497]=true,
    [563]=true,[577]=true,[579]=true,
    [460]=true,[476]=true,[511]=true,[512]=true,[513]=true,
    [519]=true,[520]=true,[553]=true,[593]=true,[425]=true,
    [447]=true,[469]=true,[548]=true,[564]=true
}

local function isEmAeronave()
    if not isCharInAnyCar(PLAYER_PED) then return false end
    local veh = storeCarCharIsInNoSave(PLAYER_PED)
    local modelo = getCarModel(veh)
    return MODELOS_AERONAVE[modelo] == true
end

local function suavAngulos(a)
    while a >  math.pi do a = a - (math.pi * 2) end
    while a < -math.pi do a = a + (math.pi * 2) end
    return a
end

local function checkCross()
    if not doesCharExist(PLAYER_PED) then return false end
    if isCharInAnyCar(PLAYER_PED) then
        return isPlayerTargettingAnything(PLAYER_HANDLE)
    end
    return isPlayerTargettingChar(PLAYER_HANDLE, PLAYER_PED)
end

local function getToqueCamera()
    local p, x, y = isWidgetPressedEx(0xAF, 0)
    if p and x and y then return p, x, y end
    return false, 0, 0
end

local function suavToques()
    local press, x, y = getToqueCamera()

    if press and not was_pressed then
        skip_first_frame = true
    end
    was_pressed = press
    if press and (x ~= 0 or y ~= 0) then
        if camVeh[0] or not isCharInAnyCar(PLAYER_PED) then
            rPatch()
        end
        if not skip_first_frame then
            local camAtiva = camera.aCams[camera.nActiveCam or 0]
            if camAtiva then
                local dt = gta._ZN6CTimer12ms_fTimeStepE
                if isEmAeronave() then
                    local sens = sensCarro() * dt * 0.08
                    if math.abs(x) > LCRR then
                        camAtiva.fHorizontalAngle = suavAngulos(camAtiva.fHorizontalAngle - x * sens)
                    end
                    if math.abs(y) > LCRR then
                        local newV = camAtiva.fVerticalAngle - y * sens
                        if newV > 0.8 then newV = 0.8
                        elseif newV < -0.8 then newV = -0.8 end
                        camAtiva.fVerticalAngle = newV
                    end
                elseif isCharInAnyCar(PLAYER_PED) and camVeh[0] then
                    local sens = sensCarro() * mVell() * dt
                    if math.abs(x) > LCRR then
                        camAtiva.fBetaSpeed = -x * sens
                    end
                    if math.abs(y) > LCRR then
                        camAtiva.fAlphaSpeed = -y * sens
                    end
                elseif not isCharInAnyCar(PLAYER_PED) then
                    local sens = sensPe() * dt
                    if math.abs(x) > LPED then
                        camAtiva.fBetaSpeed = -x * sens
                    end
                    if math.abs(y) > LPED then
                        camAtiva.fAlphaSpeed = -y * sens
                    end
                end
            end
        else
            skip_first_frame = false
        end
    else
        if doesCharExist(PLAYER_PED) and isCharInAnyCar(PLAYER_PED) and not isEmAeronave() and camVeh[0] then
            local camAtiva = camera.aCams[camera.nActiveCam or 0]
            if camAtiva then
                camAtiva.fAlphaSpeed = 0
            end
        end
        if camVeh[0] or not isCharInAnyCar(PLAYER_PED) then
            aPatch()
        end
    end
end
addEventHandler('onD3DPresent', function()
    if not doesCharExist(PLAYER_PED) then
        if ativo then rPatch() end
        return
    end
    if camVeh[0] or not isCharInAnyCar(PLAYER_PED) then
        if not ativo then aPatch() end
    else
        if ativo then rPatch() end
    end
    suavToques()
end)
addEventHandler('onScriptTerminate', function(scr)
    if scr == script.this then
        rPatch()
        salvar()
    end
end)

local function url(link)
    if type(link) == 'string' then gta._Z12AND_OpenLinkPKc(link) end
end

local LARG_SIDEBAR = 150
local wdl = nil
local yindicador = 0

v.imguiscroll = {}
local function scrollbar(id, tam)
    local io = imgui.GetIO()
    if not io then return end
    local mp = io.MousePos
    if not v.imguiscroll[id] then v.imguiscroll[id] = {s=0, ativo=false, ly=0, vel=0, permitir=true} end
    local d = v.imguiscroll[id]
    imgui.BeginChild(id, tam, false, bit.bor(imgui.WindowFlags.NoScrollbar, imgui.WindowFlags.NoScrollWithMouse, imgui.WindowFlags.NoMove))
    local sobrejanela = imgui.IsWindowHovered(imgui.HoveredFlags.ChildWindows)
    if d.permitir and sobrejanela and io.MouseDown[0] and not imgui.IsAnyItemActive() and not d.ativo then
        d.ativo = true
        d.ly = mp.y
        d.vel = 0
    end
    if not io.MouseDown[0] and d.ativo then d.ativo = false end
    local ms = imgui.GetScrollMaxY()
    if d.permitir and d.ativo then
        local dy = d.ly - mp.y
        d.ly = mp.y
        d.s = d.s + dy
        d.vel = dy
    elseif math.abs(d.vel) > 0.1 then
        d.s = d.s + d.vel
        d.vel = d.vel * 0.9
    else
        d.vel = 0
    end
    if d.s < 0 then d.s = 0 end
    if ms < d.s then d.s = ms end
    imgui.SetScrollY(d.s)
    d.permitir = true
end

local function idIoma(wp, ws)
    local nomeslang = ffi.new("const char*[3]", {"PT","EN","ES"})
    local wsel = 68*v.mds
    local hsel = 24*v.mds
    local xsel = ws.x - wsel - 16*v.mds
    local ysel = 12*v.mds
    local est2 = imgui.GetStyle()
    local prr = est2.FrameRounding
    local prpr = est2.PopupRounding
    est2.FrameRounding = hsel*0.35
    est2.PopupRounding = 6
    imgui.PushStyleColor(imgui.Col.FrameBg, PAL.campo)
    imgui.PushStyleColor(imgui.Col.FrameBgHovered, v4(0.16,0.16,0.17,1))
    imgui.PushStyleColor(imgui.Col.FrameBgActive, v4(0.18,0.18,0.19,1))
    imgui.PushStyleColor(imgui.Col.Button, PAL.campo)
    imgui.PushStyleColor(imgui.Col.ButtonHovered, v4(0.16,0.16,0.17,1))
    imgui.PushStyleColor(imgui.Col.PopupBg, v4(0.09,0.09,0.10,0.98))
    imgui.PushStyleColor(imgui.Col.Header, acento(0.4))
    imgui.PushStyleColor(imgui.Col.HeaderHovered, acento(0.55))
    imgui.PushStyleColor(imgui.Col.Text, PAL.branco)
    imgui.SetCursorPos(v2(xsel, ysel))
    imgui.PushItemWidth(wsel)
    if imgui.Combo("##camstz2", lang, nomeslang, 3) then salvar() end
    imgui.PopItemWidth()
    imgui.PopStyleColor(9)
    est2.FrameRounding = prr
    est2.PopupRounding = prpr
end

local function painelesquerdo(wp, ws, topoy)
    local dl = wdl
    dl:AddRectFilled(v2(wp.x, wp.y+topoy), v2(wp.x+LARG_SIDEBAR*v.mds, wp.y+ws.y), imgui.ColorConvertFloat4ToU32(PAL.sidebar), 0)
    dl:AddLine(v2(wp.x+LARG_SIDEBAR*v.mds, wp.y+topoy), v2(wp.x+LARG_SIDEBAR*v.mds, wp.y+ws.y), imgui.ColorConvertFloat4ToU32(PAL.linha), 1)

    local yT = wp.y+topoy+16*v.mds
    local xT = wp.x+18*v.mds
    local t1, t2, t3 = "Câmera", "Estática", "PC"
    dl:AddText(v2(xT, yT), imgui.ColorConvertFloat4ToU32(PAL.branco), t1.." ")
    xT = xT + imgui.CalcTextSize(t1.." ").x
    dl:AddText(v2(xT, yT), acentoU32(1), t2.." ")
    xT = xT + imgui.CalcTextSize(t2.." ").x
    dl:AddText(v2(xT, yT), imgui.ColorConvertFloat4ToU32(PAL.branco), t3)

    local versaoText = "Versão 2.1"
    local compatText = compatibilidade
    local versaoY = wp.y+topoy+34*v.mds
    local compatY = wp.y+topoy+50*v.mds
    
    dl:AddText(v2(wp.x+18*v.mds, versaoY), imgui.ColorConvertFloat4ToU32(PAL.cinza), versaoText)
    dl:AddText(v2(wp.x+18*v.mds, compatY), acentoU32(0.7), compatText)
    
    dl:AddLine(v2(wp.x+18*v.mds, wp.y+topoy+64*v.mds), v2(wp.x+LARG_SIDEBAR*v.mds-18*v.mds, wp.y+topoy+64*v.mds), imgui.ColorConvertFloat4ToU32(PAL.linha), 1)

    local itens = {"Configs", "Outras Versões", "Creditos"}
    local yitem = topoy + 80*v.mds
    local hitem = 40*v.mds
    local xitem = 10*v.mds
    local witem = LARG_SIDEBAR*v.mds - 20*v.mds

    local dt = imgui.GetIO().DeltaTime or 0.016
    local k = 1.0 - math.exp(-dt*16.0)
    local alvoY = (tabs[0]-1)*hitem
    yindicador = yindicador + (alvoY - yindicador) * k

    dl:AddRectFilled(v2(wp.x+xitem, wp.y+yitem+yindicador), v2(wp.x+xitem+witem, wp.y+yitem+yindicador+hitem), imgui.ColorConvertFloat4ToU32(PAL.campo), 6)
    dl:AddRectFilled(v2(wp.x+xitem, wp.y+yitem+yindicador+6*v.mds), v2(wp.x+xitem+3*v.mds, wp.y+yitem+yindicador+hitem-6*v.mds), acentoU32(1), 2)

    for i, nome in ipairs(itens) do
        local iy = yitem + (i-1)*hitem
        imgui.SetCursorScreenPos(v2(wp.x+xitem, wp.y+iy))
        if imgui.InvisibleButton("##nav"..i, v2(witem, hitem)) then tabs[0] = i end
        local ts = imgui.CalcTextSize(nome)
        local corTx = (tabs[0]==i) and imgui.ColorConvertFloat4ToU32(PAL.branco) or imgui.ColorConvertFloat4ToU32(PAL.cinza)
        dl:AddText(v2(wp.x+xitem+16*v.mds, wp.y+iy+(hitem-ts.y)*0.5), corTx, nome)
    end

    local ytema = ws.y - 140*v.mds
    dl:AddLine(v2(wp.x+18*v.mds, wp.y+ytema), v2(wp.x+LARG_SIDEBAR*v.mds-18*v.mds, wp.y+ytema), imgui.ColorConvertFloat4ToU32(PAL.linha), 1)
    dl:AddText(v2(wp.x+18*v.mds, wp.y+ytema+10*v.mds), imgui.ColorConvertFloat4ToU32(PAL.cinza), "Cor da interface")

    local xbolinha = 18*v.mds
    local ybolinha = ytema + 30*v.mds
    local raiobolinha = 9*v.mds
    local colunas = 4
    local espaco = (LARG_SIDEBAR*v.mds - 20*v.mds - (colunas * raiobolinha * 2)) / colunas
    if espaco < 10*v.mds then espaco = 10*v.mds end

    for i, tm in ipairs(TEMAS) do
        local col = (i - 1) % colunas
        local linha = math.floor((i - 1) / colunas)
        local cx = wp.x + 18*v.mds + col * (raiobolinha * 2 + espaco) + raiobolinha
        local cy = wp.y + ybolinha + linha * (raiobolinha * 2 + 12*v.mds) + raiobolinha
        imgui.SetCursorScreenPos(v2(cx-raiobolinha-4*v.mds, cy-raiobolinha-4*v.mds))
        if imgui.InvisibleButton("##tm"..i, v2((raiobolinha+4*v.mds)*2, (raiobolinha+4*v.mds)*2)) then
            temaAtual = i-1
        end
        dl:AddCircleFilled(v2(cx,cy), raiobolinha, cor(tm.r,tm.g,tm.b,1), 20)
        if temaAtual == i-1 then
            dl:AddCircle(v2(cx,cy), raiobolinha+3*v.mds, imgui.ColorConvertFloat4ToU32(PAL.branco), 20, 1.6)
        end
    end
end

local function sliderCS(label, varInt, minV, maxV)
    local pad = 15 * v.mds
    local ww  = imgui.GetWindowSize().x
    imgui.SetCursorPosX(pad)
    imgui.TextColored(PAL.cinza, label)
    imgui.SetCursorPosX(pad)
    imgui.PushItemWidth(ww - pad * 2)
    imgui.PushStyleColor(imgui.Col.FrameBg, PAL.campo)
    imgui.PushStyleColor(imgui.Col.FrameBgHovered, v4(0.16,0.16,0.17,1))
    imgui.PushStyleColor(imgui.Col.FrameBgActive, v4(0.18,0.18,0.19,1))
    imgui.PushStyleColor(imgui.Col.SliderGrab, acento())
    imgui.PushStyleColor(imgui.Col.SliderGrabActive, acento())
    local muda = imgui.SliderInt("##sl_"..label, varInt, minV, maxV)
    imgui.PopStyleColor(5)
    imgui.PopItemWidth()
    imgui.Dummy(v2(1, 14*v.mds))
    return muda
end

local function caixamarcada(l, est, uid)
    local dl = imgui.GetWindowDrawList()
    local lado = 22*v.mds
    local ts = imgui.CalcTextSize(l)
    local altural = math.max(lado, ts.y)
    local p = imgui.GetCursorScreenPos()
    local py = p.y + (altural-lado)*0.5

    local corborda = est and acentoU32(1) or cor(0.42,0.42,0.45,0.8)
    local corfundo = est and acentoU32(0.16) or cor(0,0,0,0)
    dl:AddRectFilled(v2(p.x,py), v2(p.x+lado,py+lado), corfundo, 5)
    dl:AddRect(v2(p.x,py), v2(p.x+lado,py+lado), corborda, 5, 15, 1.5)
    if est then
        local cc = acentoU32(1)
        dl:AddLine(v2(p.x+lado*0.24,py+lado*0.54), v2(p.x+lado*0.42,py+lado*0.74), cc, 2)
        dl:AddLine(v2(p.x+lado*0.42,py+lado*0.74), v2(p.x+lado*0.78,py+lado*0.28), cc, 2)
    end

    imgui.InvisibleButton("##chk"..uid, v2(lado, altural))
    local clicado = imgui.IsItemClicked()

    dl:AddText(v2(p.x+lado+10*v.mds, p.y+(altural-ts.y)*0.5), imgui.ColorConvertFloat4ToU32(PAL.branco), l)

    if clicado then return not est end
    return est
end

local function botao(rotulo, id, largura, altura, corTexto)
    imgui.PushStyleColor(imgui.Col.Button, PAL.campo)
    imgui.PushStyleColor(imgui.Col.ButtonHovered, v4(0.17,0.17,0.18,1))
    imgui.PushStyleColor(imgui.Col.ButtonActive, v4(0.09,0.09,0.10,1))
    imgui.PushStyleColor(imgui.Col.Text, corTexto or PAL.branco)
    local clicado = imgui.Button(rotulo.."##"..id, v2(largura, altura))
    imgui.PopStyleColor(4)
    return clicado
end

local function botaoInstalarVersaoRecente()
    imgui.PushStyleColor(imgui.Col.Button, v4(0.10, 0.80, 0.30, 1.0))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, v4(0.15, 0.90, 0.40, 1.0))
    imgui.PushStyleColor(imgui.Col.ButtonActive, v4(0.05, 0.60, 0.20, 1.0))
    imgui.PushStyleColor(imgui.Col.Text, v4(1.0, 1.0, 1.0, 1.0))
    
    if imgui.Button((sc and (fa.DOWNLOAD.."  ") or "").."Instalar Versão Recente", v2(-1, 40)) then
        url('https://www.mediafire.com/file/upmli4azhpe1upq/C%25C3%25A2mera_Est%25C3%25A1tica_Igual_PC_V_3.0.1_%2526_2.1%252B_-_Android.zip/file')
    end
    imgui.PopStyleColor(4)
end

local function intConfig()
    imgui.TextColored(PAL.branco, "Configs")
    imgui.Dummy(v2(1, 14*v.mds))
    if sliderCS("Sensibilidade da Câmera", slPe, 0, 64) then salvar() end
    local vv = caixamarcada("Câmera Estática em Veículos", camVeh[0], "camveh")
    if vv ~= camVeh[0] then camVeh[0] = vv; salvar() end
    if camVeh[0] then
        imgui.Dummy(v2(1, 4*v.mds))
        if sliderCS("Sensibilidade da Câmera (Veículos)", slCarro, 0, 64) then salvar() end
    end
    imgui.Dummy(v2(1, 4*v.mds))
    local rr = caixamarcada("Suavizar Movimento da Câmera", remZoom[0], "remzoom")
    if rr ~= remZoom[0] then remZoom[0] = rr; salvar() end
end

local function abaOutrasVersoes()
    imgui.TextColored(PAL.branco, "Outras Versões")
    imgui.Dummy(v2(1, 10*v.mds))
    local cw = imgui.GetContentRegionAvail().x
    local versoes = {
        {ver = "4.0 Final", url = "https://seulink.net/camV4final"},
        {ver = "3.0.1",   url = "https://seulink.net/camV3-1"},
        {ver = "3.0",   url = "https://seulink.net/camV3"},
        {ver = "2.0",   url = "https://seulink.net/camV2"},
    }
    for i, item in ipairs(versoes) do
        imgui.PushStyleColor(imgui.Col.Button, PAL.campo)
        imgui.PushStyleColor(imgui.Col.ButtonHovered, v4(0.17,0.17,0.18,1))
        imgui.PushStyleColor(imgui.Col.ButtonActive, v4(0.09,0.09,0.10,1))
        imgui.PushStyleColor(imgui.Col.Text, PAL.branco)
        if imgui.Button((sc and (fa.DOWNLOAD.."  ") or "").."v"..item.ver.."##dl"..i, v2(cw, 36*v.mds)) then
            url(item.url)
        end
        imgui.PopStyleColor(4)
        imgui.Dummy(v2(1, 8*v.mds))
    end
end

local function intSobb()
    imgui.TextColored(PAL.branco, "Creditos")
    imgui.Dummy(v2(1, 6*v.mds))
    imgui.TextColored(PAL.cinzaclaro, "Autores: SurtzyX, bekasuyy")
    imgui.Dummy(v2(1, 14*v.mds))

    local cw = imgui.GetContentRegionAvail().x
    local bh = 34*v.mds
    local bw = (cw - 8*v.mds) * 0.5

    local function botaocreditos(rotulo, icone, corIcone, url, largura)
        local dl = imgui.GetWindowDrawList()
        imgui.PushStyleColor(imgui.Col.Button, PAL.campo)
        imgui.PushStyleColor(imgui.Col.ButtonHovered, v4(0.17,0.17,0.18,1))
        imgui.PushStyleColor(imgui.Col.ButtonActive, v4(0.09,0.09,0.10,1))
        if sc and icone then
            local tamicone = imgui.CalcTextSize(icone)
            local tamtexto = imgui.CalcTextSize(rotulo)
            local largtot = tamicone.x + 6*v.mds + tamtexto.x
            local clicado = imgui.Button("##btn_"..rotulo, v2(largura, bh))
            imgui.PopStyleColor(3)
            if clicado then url(url) end
            local bp = imgui.GetItemRectMin()
            local bsz = imgui.GetItemRectSize()
            local xini = bp.x + (bsz.x - largtot)*0.5
            local yicone = bp.y + (bsz.y - tamicone.y)*0.7
            local ytexto = bp.y + (bsz.y - tamtexto.y)*0.5
            dl:AddText(v2(xini, yicone), imgui.ColorConvertFloat4ToU32(corIcone), icone)
            dl:AddText(v2(xini+tamicone.x+6*v.mds, ytexto), imgui.ColorConvertFloat4ToU32(PAL.branco), rotulo)
        else
            local clicado = imgui.Button(rotulo.."##btn_"..rotulo, v2(largura, bh))
            imgui.PopStyleColor(3)
            if clicado then url(url) end
        end
    end

    botaocreditos("YouTube", sc and fa.YOUTUBE, PAL.vermelho, 'https://youtube.com/@surtzyx07?si=q27yOKVnXgUsnTHY', bw)
    imgui.SameLine(nil, 8*v.mds)
    botaocreditos("Discord", sc and fa.DISCORD, PAL.azul, 'https://discord.gg/gustax-mods-halloween-1225929838116864011', bw)

    imgui.Dummy(v2(1, 18*v.mds))
    imgui.TextColored(PAL.branco, "Novidades v2.1")
    imgui.Dummy(v2(1, 8*v.mds))
    local lista = NotasUPdate[lang[0]] or NotasUPdate[0]
    for _, item in ipairs(lista) do
        if item[1] == "[NEW]" then
            imgui.TextColored(acento(), item[1])
        elseif item[1] == "[FIX]" then
            imgui.TextColored(PAL.cinzaclaro, item[1])
        else
            imgui.TextColored(PAL.cinza, item[1])
        end
        imgui.SameLine()
        imgui.TextColored(v4(0.80,0.80,0.82,1.0), item[2])
    end
    
    imgui.Dummy(v2(1, 14*v.mds))
    botaoInstalarVersaoRecente()
end

imgui.OnFrame(function() return interImGui[0] end, function()
    local rx, ry = getScreenResolution()
    if rx==0 or ry==0 then return end
    local largjanela = 620 * v.mds
    local altjanela = 520 * v.mds
    imgui.SetNextWindowPos(v2(rx/2, ry/2), imgui.Cond.FirstUseEver, v2(0.5, 0.5))
    imgui.SetNextWindowSize(v2(largjanela, altjanela), imgui.Cond.Always)
    if v.fui then imgui.PushFont(v.fui) else imgui.PushFont(imgui.GetIO().Fonts:AddFontDefault()) end
    local wf = imgui.WindowFlags
    if not imgui.Begin("##CamEstaticaSurtzyX", nil, bit.bor(wf.NoCollapse, wf.NoResize, wf.NoTitleBar)) then
        imgui.PopFont(); imgui.End(); return
    end
    wdl = imgui.GetWindowDrawList()
    if not wdl then imgui.PopFont(); imgui.End(); return end
    local wp = imgui.GetWindowPos()
    local ws = imgui.GetWindowSize()
    wdl:AddRectFilled(wp, v2(wp.x+ws.x, wp.y+ws.y), imgui.ColorConvertFloat4ToU32(PAL.fundo), 6)

    local topoy = 0
    painelesquerdo(wp, ws, topoy)
    idIoma(wp, ws)

    local xconteudo = LARG_SIDEBAR*v.mds + 20*v.mds
    local yconteudo = 42*v.mds
    local largconteudo = ws.x - xconteudo - 18*v.mds
    local altfechar = 40*v.mds
    local altconteudo = ws.y - yconteudo - altfechar - 14*v.mds

    imgui.SetCursorPos(v2(xconteudo, yconteudo))
    imgui.PushStyleColor(imgui.Col.ChildBg, v4(0,0,0,0))
    scrollbar("main", v2(largconteudo, altconteudo))
    if tabs[0] == 1 then intConfig()
    elseif tabs[0] == 2 then abaOutrasVersoes()
    elseif tabs[0] == 3 then intSobb() end
    imgui.Dummy(v2(1, 10*v.mds))
    imgui.EndChild()
    imgui.PopStyleColor()

    wdl:AddLine(v2(wp.x+xconteudo, wp.y+ws.y-altfechar-8*v.mds), v2(wp.x+xconteudo+largconteudo, wp.y+ws.y-altfechar-8*v.mds), imgui.ColorConvertFloat4ToU32(PAL.linha), 1)

    local btnw = 120*v.mds
    local btnh = altfechar - 10*v.mds
    imgui.SetCursorPos(v2(xconteudo+largconteudo-btnw, ws.y - altfechar))
    if botao("Fechar", "fechar", btnw, btnh, PAL.cinzaclaro) then
        interImGui[0] = false
    end

    imgui.PopFont()
    imgui.End()
end)

imgui.OnInitialize(function()
    imgui.SwitchContext()
    v.largtela, v.alttela = getScreenResolution()
    local fio = imgui.GetIO().Fonts
    if not fio then return end
    fio:Clear()

    local pastafontes = getWorkingDirectory().."/resource/fonts/"
    local ttfui = pastafontes.."fontimgui.ttf"
    local tamui = math.floor(18 * v.mds)

    if doesFileExist(ttfui) then
        v.fui = fio:AddFontFromFileTTF(ttfui, tamui)
    else
        v.fui = fio:AddFontDefault()
    end

    local cfgf = imgui.ImFontConfig(); cfgf.MergeMode = true; cfgf.PixelSnapH = true
    local farange = imgui.new.ImWchar[3](fa.min_range, fa.max_range, 0)
    fio:AddFontFromMemoryCompressedBase85TTF(fa.get_font_data_base85('solid'), tamui, cfgf, farange)

    if sc then
        local sccfg = imgui.ImFontConfig(); sccfg.MergeMode = true; sccfg.PixelSnapH = true
        local scrange = imgui.new.ImWchar[3](sc.min_range, sc.max_range, 0)
        fio:AddFontFromMemoryCompressedBase85TTF(sc.get_font_data_base85(), tamui, sccfg, scrange)
    end

    if doesFileExist(ttfui) then
        v.ftexto = fio:AddFontFromFileTTF(ttfui, math.floor(13 * v.mds))
    end
    if not v.ftexto then v.ftexto = v.fui end

    local estilo = imgui.GetStyle()
    estilo:ScaleAllSizes(v.dpi)
    estilo.WindowRounding = 6
    estilo.ChildRounding = 4
    estilo.FrameRounding = 4
    estilo.GrabRounding = 4
    estilo.ScrollbarRounding = 4
    estilo.PopupRounding = 4
    estilo.ScrollbarSize = 5
    estilo.WindowPadding = imgui.ImVec2(0, 0)
    estilo.FramePadding = imgui.ImVec2(9*v.mds, 6*v.mds)
    estilo.ItemSpacing = imgui.ImVec2(8*v.mds, 8*v.mds)
    imgui.GetIO().IniFilename = nil
    local cl = imgui.Col
    local v4b = imgui.ImVec4
    estilo.Colors[cl.Text] = v4b(0.95,0.95,0.96,1)
    estilo.Colors[cl.WindowBg] = v4b(0.07,0.07,0.08,0.98)
    estilo.Colors[cl.ChildBg] = v4b(0,0,0,0)
    estilo.Colors[cl.Border] = v4b(1,1,1,0.06)
    estilo.Colors[cl.FrameBg] = v4b(0.13,0.13,0.14,1)
    estilo.Colors[cl.FrameBgHovered] = v4b(0.16,0.16,0.17,1)
    estilo.Colors[cl.FrameBgActive] = v4b(0.18,0.18,0.19,1)
    estilo.Colors[cl.Button] = v4b(0.13,0.13,0.14,1)
    estilo.Colors[cl.ButtonHovered] = v4b(0.17,0.17,0.18,1)
    estilo.Colors[cl.ButtonActive] = v4b(0.09,0.09,0.10,1)
    estilo.Colors[cl.Separator] = v4b(1,1,1,0.06)
    estilo.Colors[cl.ScrollbarBg] = v4b(0,0,0,0)
    estilo.Colors[cl.ScrollbarGrab] = v4b(0.30,0.30,0.32,0.6)
    estilo.Colors[cl.ScrollbarGrabHovered] = v4b(0.45,0.45,0.47,0.7)
    estilo.Colors[cl.ScrollbarGrabActive] = v4b(0.55,0.55,0.57,0.9)
    estilo.Colors[cl.PopupBg] = v4b(0.07,0.07,0.08,0.98)
end)

local function CircleProcessBar(dl, value, color, center, radius, thickness)
    if value > 100.0 then value = 100.0 elseif value < 0.0 then value = 0.0 end
    local angle = (value / 100.0) * 2 * math.pi
    local segments = 60
    local step = (2 * math.pi) / segments
    dl:AddCircleFilled(center, radius + 3, 0xAA101010, segments)
    dl:AddCircle(center, radius + 3, 0x55333333, segments, 2)
    for i = 0, segments do
        local a_rad = step * i
        if a_rad <= angle then
            local a = v2(center.x - radius * math.sin(a_rad), center.y - radius * math.cos(a_rad))
            local b = v2(center.x - radius * math.sin(a_rad + step), center.y - radius * math.cos(a_rad + step))
            dl:AddLine(a, b, color, thickness)
        end
    end
    dl:AddText(v2(center.x - 3, center.y - 13), color, "i")
end

local function intCreditos()
    if not interCreditos then return end
    local decorrido = os.clock() - InCreditos
    if decorrido > DCreditos then
        interCreditos = false
        return
    end
    local sw, sh = getScreenResolution()
    local progresso = 100.0 - ((decorrido / DCreditos) * 100.0)
    local larg = 520
    local alt = 230
    local px = sw - larg - 20
    local py = 50
    
    local corDestaque = acentoU32(1)
    local corFundo = imgui.ColorConvertFloat4ToU32(v4(0.06,0.06,0.07,0.96))
    local corSec = imgui.ColorConvertFloat4ToU32(PAL.cinzaclaro)
    
    local dl = imgui.GetBackgroundDrawList()
    
    dl:AddRectFilled(v2(px, py), v2(px+larg, py+alt), corFundo, 10)
    dl:AddRectFilled(v2(px, py), v2(px+8, py+alt), corDestaque, 10, 1)
    
    local tituloY = py + 26
    if sc then dl:AddText(v2(px+40, tituloY), corDestaque, fa.VIDEO) end
    dl:AddText(v2(px+85, tituloY), imgui.ColorConvertFloat4ToU32(PAL.branco), "CÂMERA ESTÁTICA PC 2.1")
    
    local barX = px + larg - 55
    local barY = py + 34
    CircleProcessBar(dl, progresso, corDestaque, v2(barX, barY), 16, 4)
    
    local cy = py + 75
    local cx = px + 35
    local dtx = 38
    
    if sc then dl:AddText(v2(cx, cy), corDestaque, fa.USER) end
    dl:AddText(v2(cx+dtx, cy), corSec, "Autores: ")
    dl:AddText(v2(cx+dtx + imgui.CalcTextSize("Autores: ").x, cy), corDestaque, "SurtzyX")
    dl:AddText(v2(cx+dtx + imgui.CalcTextSize("Autores: SurtzyX").x, cy), corSec, ", ")
    dl:AddText(v2(cx+dtx + imgui.CalcTextSize("Autores: SurtzyX, ").x, cy), corDestaque, "bekasuyy")
    
    local function linkClicavel(y, icone, prefixo, usuario, linkUrl)
        if sc then dl:AddText(v2(cx, y), corDestaque, icone) end
        dl:AddText(v2(cx+dtx, y), corSec, prefixo)
        local nx = cx+dtx + imgui.CalcTextSize(prefixo).x
        dl:AddText(v2(nx, y), corDestaque, usuario)
        local largTotal = imgui.CalcTextSize(prefixo .. usuario).x
        local hover = (function(x,yy,w,h)
            local mx, my = imgui.GetMousePos().x, imgui.GetMousePos().y
            return mx >= x and mx <= x+w and my >= yy and my <= yy+h
        end)(cx+dtx, y, largTotal, 18)
        if hover then
            dl:AddLine(v2(cx+dtx, y+16), v2(cx+dtx+largTotal, y+16), corDestaque, 1.5)
            if imgui.IsMouseClicked(0) then url(linkUrl) end
        end
    end
    
    linkClicavel(cy+38, fa.HEART, "YouTube: ", "@SurtzyX07", 'https://youtube.com/@surtzyx07?si=q27yOKVnXgUsnTHY')
    linkClicavel(cy+68, fa.MUSIC, "TikTok: ", "@emptyfiless_", 'https://www.tiktok.com/@emptyfiless_?_r=1&_t=ZS-954c20OjHwf')
    dl:AddText(v2(cx+dtx + imgui.CalcTextSize("TikTok: @emptyfiless_ ").x, cy+68), corSec, "(bekasuyy)")
    linkClicavel(cy+98, fa.LINK, "Discord: ", "discord.gg/gustax", 'https://discord.gg/gustax-mods-halloween-1225929838116864011')
end

imgui.OnFrame(function() return true end, function(self)
    self.HideCursor = false
    if isSampAvailable() and sampIsLocalPlayerSpawned() and not logado then
        logado = true
        interCreditos = false
    end
    intCreditos()
end)

function main()
    if not isSampfuncsLoaded() or not isSampLoaded() then return end
    while not isSampAvailable() do wait(0) end

    InCreditos  = os.clock()
    interCreditos = true

    sampRegisterChatCommand('cam', function()
        interImGui[0] = not interImGui[0]
    end)
    sampRegisterChatCommand('campc', function()
        interImGui[0] = not interImGui[0]
    end)

    sampAddChatMessage('[Camera Estatica PC] {00FF00}Carregada! Use /cam para configurar.', -1)

    while true do wait(0) end
end

script_author("SurtzyX, bekasuyy")
script_name("Câmera Estática PC")
script_version("2.1\nMoon Version: Monetloader 3.6.0-os \nCompatibility: Armeabi-v7a (32-bit)")
script_description("cmd: /cam")
script_url("https://youtube.com/@surtzyx07")