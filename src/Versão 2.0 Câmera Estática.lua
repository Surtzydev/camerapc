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
]]
local gta  = ffi.load('GTASA')
local BASE = MONET_GTASA_BASE

local SW, SH           = getScreenResolution()
local DPI              = MONET_DPI_SCALE or 1
local LIMIAR_CARRO     = 0.09
local LIMIAR_PED       = 0.09
local BASE_SENS_CARRO  = 0.00064000 / 10.0
local BASE_SENS_PED    = 0.00064000 / 10.0
local MULT_VEL_MIN     = 1.2
local MULT_VEL_MAX     = 1.6
local LIMIAR_VEL_MIN   = 8.0
local LIMIAR_VEL_MAX   = 360.0

local cfg = inicfg.load({
    CameraEstatica = {
        sens_carro = 10,
        sens_pe    = 10,
        cam_fixa   = false,
        rem_zoom   = false,
        idioma     = 0
    }
}, '[Câmera Estática 2.0 - By SurtzyX]')

local ativo       = false
local ultPress    = false
local pulaFirst   = false
local camH        = 0
local camV        = 0
local camPC       = false
local camFix      = false
local angMira     = {h = 0, v = 0}
local estMirando  = false
local fixMira     = false
local mX, mY, mZ = 0, 0, 0
local temPos      = false

local janela   = imgui.new.bool(false)
local slCarro  = imgui.new.int(cfg.CameraEstatica.sens_carro)
local slPe     = imgui.new.int(cfg.CameraEstatica.sens_pe)
local camFixa  = imgui.new.bool(cfg.CameraEstatica.cam_fixa)
local remZoom  = imgui.new.bool(cfg.CameraEstatica.rem_zoom)
local lang     = imgui.new.int(cfg.CameraEstatica.idioma)
local aba      = imgui.new.int(1)

local v = {}
v.dpi = MONET_DPI_SCALE or 1.0
v.mds = (MONET_DPI_SCALE or 0.3) * 0.72
v.novo = imgui.new
local v2 = function(x,y) return imgui.ImVec2(x,y) end
local v4 = function(r,g,b,a) return imgui.ImVec4(r,g,b,a) end
local cor = function(r,g,b,a) return imgui.ColorConvertFloat4ToU32(imgui.ImVec4(r,g,b,a)) end

local FONTE_ICO
local mostrarCreditos = true
local inicioCreditos  = 0
local duracaoCreditos = 30.0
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
    { nome = "Azul",       r=0.30, g=0.55, b=0.95 },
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

local ATUALIZACOES = {  
    [0] = {  
        {"[FIX]",  "Corrigido tremores e vibrações da câmera estática"},  
        {"[NEW]",  "Câmera estática funciona dentro de veículos"},  
        {"[FIX]",  "Corrigido bugs nos checkboxs"},  
        {"[NEW]",  "Sensibilidade da Câmera (Veiculos)"},  
        {"[FIX]",  "Corrigido tremores/vibrações e bugs da câmera ao mirar"},  
    },  
    [1] = {  
        {"[FIX]",  "Fixed camera shake and vibration"},  
        {"[NEW]",  "Static camera works inside vehicles"},  
        {"[FIX]",  "Fixed checkbox bugs"},  
        {"[NEW]",  "Camera sensitivity (Vehicles)"},  
        {"[FIX]",  "Fixed shake and aim camera issues"},  
    },  
}
  
local TXT = {  
    [0] = {  
        cfg = {  
            sens_carro = "Sensibilidade da Câmera (Veículos)",  
            sens_pe    = "Sensibilidade da Câmera",  
            cam_fixa   = "Fixar Câmera ao Mirar",  
            rem_zoom   = "Suavizar Movimento da Câmera",  
        },  
        info = {  
            script       = "Câmera Estática Estilo PC",  
            versao       = "Versão 2.0",  
            autores      = "Autores: SurtzyX, bekasuyy",  
            atualizacoes = "Novidades v2.0",  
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
            sens_carro = "Camera Sensitivity (Vehicles)",  
            sens_pe    = "Camera Sensitivity",  
            cam_fixa   = "Lock Camera on Aim",  
            rem_zoom   = "Smooth Camera Movement",  
        },  
        info = {  
            script       = "Static Camera PC Style",  
            versao       = "Version 2.0",  
            autores      = "Authors: SurtzyX, bekasuyy",  
            atualizacoes = "What's New v2.0",  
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
    cfg.CameraEstatica.sens_carro = slCarro[0]
    cfg.CameraEstatica.sens_pe    = slPe[0]
    cfg.CameraEstatica.cam_fixa   = camFixa[0]
    cfg.CameraEstatica.rem_zoom   = remZoom[0]
    cfg.CameraEstatica.idioma     = lang[0]
    inicfg.save(cfg, '[Câmera Estática 2.0 - By SurtzyX]')
end

local PATCHES = {
    { addr = BASE + 0x003c2d50 + 0x0c68 },
    { addr = BASE + 0x003c2d50 + 0x1340 },
    { addr = BASE + 0x003c0250 + 0x1822 },
    { addr = BASE + 0x003c0250 + 0x1528 },
}

local function aplicarPatches()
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

local function restaurarPatches()
    if not ativo then return end
    for _, p in ipairs(PATCHES) do
        if p.orig then
            local ptr = ffi.cast('uint8_t*', p.addr)
            ptr[0] = p.orig[1]; ptr[1] = p.orig[2]; ptr[2] = p.orig[3]; ptr[3] = p.orig[4]
        end
    end
    ativo = false
end

local function sensCarro() return BASE_SENS_CARRO * slCarro[0] end
local function sensPe()    return BASE_SENS_PED   * slPe[0]   end

local function multVelocidade()
    if not isCharInAnyCar(PLAYER_PED) then return 1.0 end
    local carro = storeCarCharIsInNoSave(PLAYER_PED)
    local vel   = getCarSpeed(carro) * 3.6
    if vel <= LIMIAR_VEL_MIN then return MULT_VEL_MIN end
    if vel >= LIMIAR_VEL_MAX then return MULT_VEL_MAX end
    local t = (vel - LIMIAR_VEL_MIN) / (LIMIAR_VEL_MAX - LIMIAR_VEL_MIN)
    return MULT_VEL_MIN + t * (MULT_VEL_MAX - MULT_VEL_MIN)
end

local function normalizarAngulo(a)
    while a >  math.pi do a = a - (math.pi * 2) end
    while a < -math.pi do a = a + (math.pi * 2) end
    return a
end

local function checarMira()
    if not doesCharExist(PLAYER_PED) then return false end
    if isCharInAnyCar(PLAYER_PED) then
        return isPlayerTargettingAnything(PLAYER_HANDLE)
    end
    return isPlayerTargettingChar(PLAYER_HANDLE, PLAYER_PED)
end

local function corrigirPosMira()
    local mirando = checarMira()
    if mirando and not fixMira then
        mX, mY, mZ = getCharCoordinates(PLAYER_PED)
        temPos = true
    elseif not mirando and fixMira then
        temPos = false
    end
    if mirando and temPos then
        local x, y, z = getCharCoordinates(PLAYER_PED)
        if getDistanceBetweenCoords3d(x, y, z, mX, mY, mZ) > 0.1 then
            setCharCoordinates(PLAYER_PED, mX, mY, mZ)
        end
    end
    fixMira = mirando
end

local function desativarColisaoCam()
    camera.bHeadBob = false
    local camAtiva = camera.aCams[camera.nActiveCam or 0]
    if camAtiva then camAtiva.bCollisionChecksOn = false end
end

local function cameraSendoMovida()
    for _, w in ipairs({175, 176, 177}) do
        local ok, dx, dy = isWidgetPressedEx(w, 0)
        if ok and (math.abs(dx) > 5 or math.abs(dy) > 5) then return true end
    end
    return false
end

local function atualizarCamFixa()
    if not camFixa[0] then return end
    if not doesCharExist(PLAYER_PED) then return end
    local mira    = checarMira()
    local camAtiva = camera.aCams[camera.nActiveCam or 0]
    if not camAtiva then return end
    if mira then
        angMira.h  = camAtiva.fHorizontalAngle
        angMira.v  = camAtiva.fVerticalAngle
        estMirando = true
        camPC      = false
        camFix     = false
        desativarColisaoCam()
    else
        if estMirando then
            camH = angMira.h
            camV = angMira.v
            camAtiva.fHorizontalAngle = angMira.h
            camAtiva.fVerticalAngle   = angMira.v
            camPC      = false
            camFix     = false
            estMirando = false
        end
        if not camPC then
            camH  = normalizarAngulo(camAtiva.fHorizontalAngle)
            camV  = normalizarAngulo(camAtiva.fVerticalAngle)
            camPC  = true
            camFix = true
        end
        if camFix then
            if cameraSendoMovida() then
                camH = normalizarAngulo(camAtiva.fHorizontalAngle)
                camV = normalizarAngulo(camAtiva.fVerticalAngle)
            else
                if not isWidgetPressedEx(0xAF, 0) then
                    camAtiva.fHorizontalAngle = camH
                    camAtiva.fVerticalAngle   = camV
                end
            end
        end
    end
    corrigirPosMira()
end

local function processarToque()
    local press, x, y = isWidgetPressedEx(0xAF, 0)
    if press and not ultPress then pulaFirst = true end
    ultPress = press
    if press and (x ~= 0 or y ~= 0) then
        restaurarPatches()
        if not pulaFirst then
            local camAtiva = camera.aCams[0]
            if camAtiva then
                local dt = gta._ZN6CTimer12ms_fTimeStepE
                if isCharInAnyCar(PLAYER_PED) then
                    local sens = sensCarro() * multVelocidade() * dt
                    if math.abs(x) > LIMIAR_CARRO and math.abs(camAtiva.fBetaSpeed)  < math.abs(x) then camAtiva.fBetaSpeed  = -x * sens end
                    if math.abs(y) > LIMIAR_CARRO and math.abs(camAtiva.fAlphaSpeed) < math.abs(y) then camAtiva.fAlphaSpeed = -y * sens end
                else
                    local sens = sensPe() * dt
                    if math.abs(x) > LIMIAR_PED and math.abs(camAtiva.fBetaSpeed)  < math.abs(x) then camAtiva.fBetaSpeed  = -x * sens end
                    if math.abs(y) > LIMIAR_PED and math.abs(camAtiva.fAlphaSpeed) < math.abs(y) then camAtiva.fAlphaSpeed = -y * sens end
                end
            end
        else
            pulaFirst = false
        end
    else
        aplicarPatches()
    end
end

addEventHandler('onD3DPresent', function()
    if not doesCharExist(PLAYER_PED) then
        restaurarPatches()
        return
    end
    atualizarCamFixa()
    processarToque()
end)

addEventHandler('onScriptTerminate', function(scr)
    if scr == script.this then
        restaurarPatches()
        salvar()
    end
end)

local function abrirURL(link)
    if type(link) == 'string' then gta._Z12AND_OpenLinkPKc(link) end
end

local LARG_SIDEBAR = 150
local yindicador = 0
local wdl = nil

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
    local nomeslang = ffi.new("const char*[2]", {"BR","EN"})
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
    if imgui.Combo("##camstz2", lang, nomeslang, 2) then salvar() end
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

    local versaoText = "Versão 2.0"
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
    local alvoY = (aba[0]-1)*hitem
    yindicador = yindicador + (alvoY - yindicador) * k

    dl:AddRectFilled(v2(wp.x+xitem, wp.y+yitem+yindicador), v2(wp.x+xitem+witem, wp.y+yitem+yindicador+hitem), imgui.ColorConvertFloat4ToU32(PAL.campo), 6)
    dl:AddRectFilled(v2(wp.x+xitem, wp.y+yitem+yindicador+6*v.mds), v2(wp.x+xitem+3*v.mds, wp.y+yitem+yindicador+hitem-6*v.mds), acentoU32(1), 2)

    for i, nome in ipairs(itens) do
        local iy = yitem + (i-1)*hitem
        imgui.SetCursorScreenPos(v2(wp.x+xitem, wp.y+iy))
        if imgui.InvisibleButton("##nav"..i, v2(witem, hitem)) then aba[0] = i end
        local ts = imgui.CalcTextSize(nome)
        local corTx = (aba[0]==i) and imgui.ColorConvertFloat4ToU32(PAL.branco) or imgui.ColorConvertFloat4ToU32(PAL.cinza)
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

local function renderSlider(label, varInt, minV, maxV)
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
        abrirURL('https://www.mediafire.com/file/upmli4azhpe1upq/C%25C3%25A2mera_Est%25C3%25A1tica_Igual_PC_V_3.0.1_%2526_2.1%252B_-_Android.zip/file')
    end
    imgui.PopStyleColor(4)
end

local function abaConfig()
    imgui.TextColored(PAL.branco, "Configs")
    imgui.Dummy(v2(1, 14*v.mds))
    if renderSlider("Sensibilidade da Câmera", slPe, 0, 64) then salvar() end
    if renderSlider("Sensibilidade da Câmera (Veículos)", slCarro, 0, 64) then salvar() end
    imgui.Dummy(v2(1, 4*v.mds))
    local vv = caixamarcada("Fixar Câmera ao Mirar", camFixa[0], "camfixa")
    if vv ~= camFixa[0] then camFixa[0] = vv; salvar() end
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
        {ver = "3.0.1", url = "https://seulink.net/camV3-1"},
        {ver = "3.0",   url = "https://seulink.net/camV3"},
        {ver = "2.1",   url = "https://seulink.net/camV2-1"},
    }
    for i, item in ipairs(versoes) do
        imgui.PushStyleColor(imgui.Col.Button, PAL.campo)
        imgui.PushStyleColor(imgui.Col.ButtonHovered, v4(0.17,0.17,0.18,1))
        imgui.PushStyleColor(imgui.Col.ButtonActive, v4(0.09,0.09,0.10,1))
        imgui.PushStyleColor(imgui.Col.Text, PAL.branco)
        if imgui.Button((sc and (fa.DOWNLOAD.."  ") or "").."v"..item.ver.."##dl"..i, v2(cw, 36*v.mds)) then
            abrirURL(item.url)
        end
        imgui.PopStyleColor(4)
        imgui.Dummy(v2(1, 8*v.mds))
    end
end

local function abaSobre()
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
            if clicado then abrirURL(url) end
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
            if clicado then abrirURL(url) end
        end
    end

    botaocreditos("YouTube", sc and fa.YOUTUBE, PAL.vermelho, 'https://youtube.com/@surtzyx07?si=q27yOKVnXgUsnTHY', bw)
    imgui.SameLine(nil, 8*v.mds)
    botaocreditos("Discord", sc and fa.DISCORD, PAL.azul, 'https://discord.gg/gustax-mods-halloween-1225929838116864011', bw)

    imgui.Dummy(v2(1, 18*v.mds))
    imgui.TextColored(PAL.branco, "Novidades v2.0")
    imgui.Dummy(v2(1, 8*v.mds))
    local lista = ATUALIZACOES[lang[0]] or ATUALIZACOES[0]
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

imgui.OnFrame(function() return janela[0] end, function()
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
    if aba[0] == 1 then abaConfig()
    elseif aba[0] == 2 then abaOutrasVersoes()
    elseif aba[0] == 3 then abaSobre() end
    imgui.Dummy(v2(1, 10*v.mds))
    imgui.EndChild()
    imgui.PopStyleColor()

    wdl:AddLine(v2(wp.x+xconteudo, wp.y+ws.y-altfechar-8*v.mds), v2(wp.x+xconteudo+largconteudo, wp.y+ws.y-altfechar-8*v.mds), imgui.ColorConvertFloat4ToU32(PAL.linha), 1)

    local btnw = 120*v.mds
    local btnh = altfechar - 10*v.mds
    imgui.SetCursorPos(v2(xconteudo+largconteudo-btnw, ws.y - altfechar))
    if botao("Fechar", "fechar", btnw, btnh, PAL.cinzaclaro) then
        janela[0] = false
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

    local est = imgui.GetStyle()
    est:ScaleAllSizes(v.dpi)
    est.WindowRounding = 6
    est.ChildRounding = 4
    est.FrameRounding = 4
    est.GrabRounding = 4
    est.ScrollbarRounding = 4
    est.PopupRounding = 4
    est.ScrollbarSize = 5
    est.WindowPadding = imgui.ImVec2(0, 0)
    est.FramePadding = imgui.ImVec2(9*v.mds, 6*v.mds)
    est.ItemSpacing = imgui.ImVec2(8*v.mds, 8*v.mds)
    imgui.GetIO().IniFilename = nil
    local cl = imgui.Col
    local v4b = imgui.ImVec4
    est.Colors[cl.Text] = v4b(0.95,0.95,0.96,1)
    est.Colors[cl.WindowBg] = v4b(0.07,0.07,0.08,0.98)
    est.Colors[cl.ChildBg] = v4b(0,0,0,0)
    est.Colors[cl.Border] = v4b(1,1,1,0.06)
    est.Colors[cl.FrameBg] = v4b(0.13,0.13,0.14,1)
    est.Colors[cl.FrameBgHovered] = v4b(0.16,0.16,0.17,1)
    est.Colors[cl.FrameBgActive] = v4b(0.18,0.18,0.19,1)
    est.Colors[cl.Button] = v4b(0.13,0.13,0.14,1)
    est.Colors[cl.ButtonHovered] = v4b(0.17,0.17,0.18,1)
    est.Colors[cl.ButtonActive] = v4b(0.09,0.09,0.10,1)
    est.Colors[cl.Separator] = v4b(1,1,1,0.06)
    est.Colors[cl.ScrollbarBg] = v4b(0,0,0,0)
    est.Colors[cl.ScrollbarGrab] = v4b(0.30,0.30,0.32,0.6)
    est.Colors[cl.ScrollbarGrabHovered] = v4b(0.45,0.45,0.47,0.7)
    est.Colors[cl.ScrollbarGrabActive] = v4b(0.55,0.55,0.57,0.9)
    est.Colors[cl.PopupBg] = v4b(0.07,0.07,0.08,0.98)
end)

local function renderCreditos()
    if not mostrarCreditos then return end
    local decorrido = os.clock() - inicioCreditos
    if decorrido > duracaoCreditos then
        mostrarCreditos = false
        return
    end
    local sw, _      = getScreenResolution()
    local progresso  = 1.0 - (decorrido / duracaoCreditos)
    local largJanela = 450
    local altJanela  = 190
    local px         = sw - largJanela - 20
    local py         = 50
    local corDest    = acentoU32(1)
    local corFundo   = imgui.ColorConvertFloat4ToU32(v4(0.06,0.06,0.07,0.96))
    local corPrim    = imgui.ColorConvertFloat4ToU32(PAL.branco)
    local corSec     = imgui.ColorConvertFloat4ToU32(PAL.cinzaclaro)
    local dl = imgui.GetBackgroundDrawList()
    dl:AddRectFilled(v2(px, py), v2(px+largJanela, py+altJanela), corFundo, 12)
    dl:AddRectFilled(v2(px, py), v2(px+8, py+altJanela), corDest, 12, 1)
    if sc then dl:AddText(v2(px+40, py+28), corDest, fa.VIDEO) end
    dl:AddText(v2(px+85, py+20), corPrim, "CÂMERA ESTÁTICA PC 2.0")
    local cy  = py + 70
    local altL = 30
    local cx  = px + 35
    local dtx = 45

    if sc then dl:AddText(v2(cx, cy), corDest, fa.USER) end
    dl:AddText(v2(cx+dtx, cy), corSec, "Autores: ")
    dl:AddText(v2(cx+dtx + imgui.CalcTextSize("Autores: ").x, cy), corDest, "SurtzyX, bekasuyy")

    local function linkClicavel(y, icone, prefixo, nome, cor, url)
        if sc then dl:AddText(v2(cx, y), corDest, icone) end
        local szPref = imgui.CalcTextSize(prefixo)
        local szNome = imgui.CalcTextSize(nome)
        dl:AddText(v2(cx+dtx, y), corSec, prefixo)
        local nx = cx+dtx+szPref.x
        local hover = (function(x,yy,w,h)
            local mx, my = imgui.GetMousePos().x, imgui.GetMousePos().y
            return mx >= x and mx <= x+w and my >= yy and my <= yy+h
        end)(nx, y, szNome.x, szNome.y)
        dl:AddText(v2(nx, y), imgui.ColorConvertFloat4ToU32(cor), nome)
        if hover then
            dl:AddLine(v2(nx, y+szNome.y+1), v2(nx+szNome.x, y+szNome.y+1), imgui.ColorConvertFloat4ToU32(cor), 1.5)
            if imgui.IsMouseClicked(0) then abrirURL(url) end
        end
    end

    linkClicavel(cy+altL,   sc and fa.HEART, "YouTube: ",  "@SurtzyX07",        PAL.vermelho, 'https://youtube.com/@surtzyx07?si=q27yOKVnXgUsnTHY')
    linkClicavel(cy+altL*2, sc and fa.LINK,  "Discord: ",  "discord.gg/gustax", PAL.azul, 'https://discord.gg/gustax-mods-halloween-1225929838116864011')
    linkClicavel(cy+altL*3, sc and fa.MUSIC, "TikTok: ",   "@emptyfiless_",     PAL.branco, 'https://www.tiktok.com/@emptyfiless_?_r=1&_t=ZS-954c20OjHwf')

    local barY  = py + altJanela - 8
    local largP = largJanela * progresso
    dl:AddRectFilled(v2(px, barY), v2(px+largJanela, barY+4), imgui.ColorConvertFloat4ToU32(v4(0.2,0.2,0.22,0.5)), 0, 12)
    if largP > 0 then
        dl:AddRectFilled(v2(px, barY), v2(px+largP, barY+4), corDest, 0, 12)
    end
end

imgui.OnFrame(function() return true end, function(self)
    self.HideCursor = false
    if isSampAvailable() and sampIsLocalPlayerSpawned() and not logado then
        logado = true
        mostrarCreditos = false
    end
    renderCreditos()
end)

function main()
    if not isSampfuncsLoaded() or not isSampLoaded() then return end
    while not isSampAvailable() do wait(0) end

    inicioCreditos  = os.clock()
    mostrarCreditos = true

    sampRegisterChatCommand('cam', function()
        janela[0] = not janela[0]
    end)
    sampRegisterChatCommand('campc', function()
        janela[0] = not janela[0]
    end)

    sampAddChatMessage('[Camera Estatica PC] {00FF00}Carregada! Use /cam para configurar.', -1)

    while true do wait(0) end
end 

script_author("SurtzyX, bekasuyy")
script_name("Câmera Estática PC")
script_version("2.0 \nMoon Version: Monetloader 3.6.0-os \nCompatibility: Armeabi-v7a (32-bit)")
script_description("cmd: /cam")
script_url("https://youtube.com/@surtzyx07")
