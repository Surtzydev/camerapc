require 'lib.monetloader'
local imgui   = require 'mimgui'
local fa      = require('fAwesome6')
local ffi     = require 'ffi'
local inicfg  = require 'inicfg'
local memory  = require 'memory'
local SAMemory = require 'SAMemory'
local encoding = require 'encoding'
encoding.default = 'CP1251'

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
        camerafixa   = false,
        smooth   = false,
        idioma     = 0
    }
}, '[Câmera Estática 2.0 - By SurtzyX]')

local ativo       = false
local ultPress    = false
local auraJ   = false
local camH        = 0
local camV        = 0
local camPC       = false
local camFix      = false
local angMira     = {h = 0, v = 0}
local estMirando  = false
local fixMira     = false
local mX, mY, mZ = 0, 0, 0
local angPos      = false

local interImGui   = imgui.new.bool(false)
local slCarro  = imgui.new.int(cfg.CameraEstatica.sensibilidadeveh)
local slPe     = imgui.new.int(cfg.CameraEstatica.sensibilidadecamera)
local camFixa  = imgui.new.bool(cfg.CameraEstatica.camerafixa)
local remZoom  = imgui.new.bool(cfg.CameraEstatica.smooth)
local lang     = imgui.new.int(cfg.CameraEstatica.idioma)
local tabs      = imgui.new.int(0)

local fonticons
local logo
local interCreditos = true
local InCreditos  = 0
local DCreditos = 30.0
local logado          = false

local NotasUPdate = {  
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
            sensibilidadeveh = "Sensibilidade da Câmera (Veículos)",  
            sensibilidadecamera    = "Sensibilidade da Câmera",  
            camerafixa   = "Fixar Câmera ao Mirar",  
            smooth   = "Suavizar Movimento da Câmera",  
        },  
        info = {  
            script       = "Câmera Estática Estilo PC",  
            versao       = "Versão 2.0",  
            autores      = "Autores: SurtzyX, bekasuyy",  
            NotasUPdate = "Novidades v2.0",  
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
            camerafixa   = "Lock Camera on Aim",  
            smooth   = "Smooth Camera Movement",  
        },  
        info = {  
            script       = "Static Camera PC Style",  
            versao       = "Version 2.0",  
            autores      = "Authors: SurtzyX, bekasuyy",  
            NotasUPdate = "What's New v2.0",  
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
    cfg.CameraEstatica.sensibilidadeveh = slCarro[0]
    cfg.CameraEstatica.sensibilidadecamera    = slPe[0]
    cfg.CameraEstatica.camerafixa   = camFixa[0]
    cfg.CameraEstatica.smooth   = remZoom[0]
    cfg.CameraEstatica.idioma     = lang[0]
    inicfg.save(cfg, '[Câmera Estática 2.0 - By SurtzyX]')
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

local function corrigirPosMira()
    local mirando = checkCross()
    if mirando and not fixMira then
        mX, mY, mZ = getCharCoordinates(PLAYER_PED)
        angPos = true
    elseif not mirando and fixMira then
        angPos = false
    end
    if mirando and angPos then
        local x, y, z = getCharCoordinates(PLAYER_PED)
        if getDistanceBetweenCoords3d(x, y, z, mX, mY, mZ) > 0.1 then
            setCharCoordinates(PLAYER_PED, mX, mY, mZ)
        end
    end
    fixMira = mirando
end

local function dColisaoCam()
    camera.bHeadBob = false
    local camAtiva = camera.aCams[camera.nActiveCam or 0]
    if camAtiva then camAtiva.bCollisionChecksOn = false end
end

local function toquewidg()
    for _, w in ipairs({175, 176, 177}) do
        local ok, dx, dy = isWidgetPressedEx(w, 0)
        if ok and (math.abs(dx) > 5 or math.abs(dy) > 5) then return true end
    end
    return false
end

local function aCameraFixa()
    if not camFixa[0] then return end
    if not doesCharExist(PLAYER_PED) then return end
    local mira    = checkCross()
    local camAtiva = camera.aCams[camera.nActiveCam or 0]
    if not camAtiva then return end
    if mira then
        angMira.h  = camAtiva.fHorizontalAngle
        angMira.v  = camAtiva.fVerticalAngle
        estMirando = true
        camPC      = false
        camFix     = false
        dColisaoCam()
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
            camH  = suavAngulos(camAtiva.fHorizontalAngle)
            camV  = suavAngulos(camAtiva.fVerticalAngle)
            camPC  = true
            camFix = true
        end
        if camFix then
            if toquewidg() then
                camH = suavAngulos(camAtiva.fHorizontalAngle)
                camV = suavAngulos(camAtiva.fVerticalAngle)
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

local function suavToques()
    local press, x, y = isWidgetPressedEx(0xAF, 0)
    if press and not ultPress then auraJ = true end
    ultPress = press
    if press and (x ~= 0 or y ~= 0) then
        rPatch()
        if not auraJ then
            local camAtiva = camera.aCams[0]
            if camAtiva then
                local dt = gta._ZN6CTimer12ms_fTimeStepE
                if isCharInAnyCar(PLAYER_PED) then
                    local sens = sensCarro() * mVell() * dt
                    if math.abs(x) > LCRR and math.abs(camAtiva.fBetaSpeed)  < math.abs(x) then camAtiva.fBetaSpeed  = -x * sens end
                    if math.abs(y) > LCRR and math.abs(camAtiva.fAlphaSpeed) < math.abs(y) then camAtiva.fAlphaSpeed = -y * sens end
                else
                    local sens = sensPe() * dt
                    if math.abs(x) > LPED and math.abs(camAtiva.fBetaSpeed)  < math.abs(x) then camAtiva.fBetaSpeed  = -x * sens end
                    if math.abs(y) > LPED and math.abs(camAtiva.fAlphaSpeed) < math.abs(y) then camAtiva.fAlphaSpeed = -y * sens end
                end
            end
        else
            auraJ = false
        end
    else
        aPatch()
    end
end

addEventHandler('onD3DPresent', function()
    if not doesCharExist(PLAYER_PED) then
        rPatch()
        return
    end
    aCameraFixa()
    suavToques()
end)

addEventHandler('onScriptTerminate', function(scr)
    if scr == script.this then
        rPatch()
        salvar()
    end
end)

local function ARGB(a, r, g, b)
    local v = b
    v = bit.bor(v, bit.lshift(g, 8))
    v = bit.bor(v, bit.lshift(r, 16))
    v = bit.bor(v, bit.lshift(a, 24))
    return v
end

local function url(link)
    if type(link) == 'string' then gta._Z12AND_OpenLinkPKc(link) end
end

local function gradienteLateral()
    local dl    = imgui.GetWindowDrawList()
    local wPos  = imgui.GetWindowPos()
    local wSize = imgui.GetWindowSize()
    local larg  = 140 * DPI
    local function grad(dl2, p1, p2, ci, cf, ps)
        local w = p2.x - p1.x
        for i = 0, ps - 1 do
            local t   = i / (ps - 1)
            local cor = imgui.ImVec4(
                ci.x*(1-t)+cf.x*t, ci.y*(1-t)+cf.y*t,
                ci.z*(1-t)+cf.z*t, ci.w*(1-t)+cf.w*t)
            local x1 = p1.x + (t * w)
            local x2 = p1.x + ((t + 1/ps) * w)
            dl2:AddRectFilled(imgui.ImVec2(x1,p1.y), imgui.ImVec2(x2,p2.y), imgui.ColorConvertFloat4ToU32(cor))
        end
    end
    grad(dl, imgui.ImVec2(wPos.x,wPos.y), imgui.ImVec2(wPos.x+larg, wPos.y+wSize.y),
        imgui.ImVec4(0,0,0,1), imgui.ImVec4(0.07,0.07,0.07,1), 80)
    grad(dl, imgui.ImVec2(wPos.x+larg,wPos.y), imgui.ImVec2(wPos.x+larg+30*DPI, wPos.y+wSize.y),
        imgui.ImVec4(0.07,0.07,0.07,1), imgui.ImVec4(0.07,0.07,0.07,0.95), 15)
end

local function titulo(icone, texto)
    local pad = 15 * DPI
    imgui.SetCursorPosX(pad)
    imgui.PushFont(fonticons)
    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.00,1.00,1.00,0.65))
    imgui.Text(icone)
    imgui.PopStyleColor()
    imgui.PopFont()
    imgui.SameLine()
    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.00,1.00,1.00,0.65))
    imgui.Text(texto)
    imgui.PopStyleColor()
    imgui.SetCursorPosX(pad)
    local b = math.sin(imgui.GetTime() * 2) * 0.12 + 0.22
    imgui.PushStyleColor(imgui.Col.Separator, imgui.ImVec4(0.00,1.00,1.00,b))
    imgui.Separator()
    imgui.PopStyleColor()
    imgui.Spacing()
end

local function seletorlang(sufixo)
    local ww = imgui.GetWindowSize().x
    imgui.SetCursorPosX(ww - 90 * DPI)
    imgui.PushFont(fonticons)
    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.00,1.00,1.00,1.0))
    imgui.Text(fa.LANGUAGE)
    imgui.PopStyleColor()
    imgui.PopFont()
    imgui.SameLine()
    local langs   = {"PT", "EN"}
    local langs_p = ffi.new("const char*[?]", #langs)
    for i = 1, #langs do langs_p[i-1] = langs[i] end
    imgui.SetCursorPosX(ww - 60 * DPI)
    imgui.PushItemWidth(50 * DPI)
    imgui.PushStyleColor(imgui.Col.FrameBg,        imgui.ImVec4(0.10,0.10,0.10,1.0))
    imgui.PushStyleColor(imgui.Col.FrameBgHovered, imgui.ImVec4(0.18,0.18,0.18,1.0))
    imgui.PushStyleColor(imgui.Col.FrameBgActive,  imgui.ImVec4(0.18,0.18,0.18,1.0))
    imgui.PushStyleColor(imgui.Col.Border,         imgui.ImVec4(0.00,1.00,1.00,0.3))
    if imgui.Combo("##idioma"..sufixo, lang, langs_p, #langs) then salvar() end
    imgui.PopStyleColor(4)
    imgui.PopItemWidth()
    imgui.Spacing()
end

local function sliderCS(label, varInt, minV, maxV)
    local pad = 15 * DPI
    local ww  = imgui.GetWindowSize().x
    imgui.SetCursorPosX(pad)
    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.92,0.92,0.92,1.0))
    imgui.Text(label)
    imgui.PopStyleColor()
    imgui.SetCursorPosX(pad)
    imgui.PushItemWidth(ww - pad * 2)
    imgui.PushStyleColor(imgui.Col.SliderGrab,       imgui.ImVec4(0.00,1.00,1.00,1.0))
    imgui.PushStyleColor(imgui.Col.SliderGrabActive, imgui.ImVec4(0.00,0.85,0.85,1.0))
    imgui.PushStyleColor(imgui.Col.FrameBg,          imgui.ImVec4(0.10,0.10,0.10,1.0))
    imgui.PushStyleColor(imgui.Col.FrameBgHovered,   imgui.ImVec4(0.14,0.14,0.14,1.0))
    imgui.PushStyleColor(imgui.Col.FrameBgActive,    imgui.ImVec4(0.17,0.17,0.17,1.0))
    local muda = imgui.SliderInt("##sl_"..label, varInt, minV, maxV)
    imgui.PopStyleColor(5)
    imgui.PopItemWidth()
    imgui.Spacing()
    return muda
end

local function checkboxs(label, varBool)
    local pad  = 15 * DPI
    local ww   = imgui.GetWindowSize().x
    local val  = varBool[0]
    local btnW = 95 * DPI
    local btnH = 27 * DPI
    imgui.SetCursorPosX(pad)
    local corTxt = val and imgui.ImVec4(0.95,0.95,0.95,1.0) or imgui.ImVec4(0.50,0.50,0.50,1.0)
    imgui.PushStyleColor(imgui.Col.Text, corTxt)
    imgui.Text(label)
    imgui.PopStyleColor()
    imgui.SameLine()
    imgui.SetCursorPosX(ww - btnW - pad)
    if val then
        imgui.PushStyleColor(imgui.Col.Button,        imgui.ImVec4(0.00,0.18,0.18,1.0))
        imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.00,0.24,0.24,1.0))
        imgui.PushStyleColor(imgui.Col.ButtonActive,  imgui.ImVec4(0.00,0.13,0.13,1.0))
        imgui.PushStyleColor(imgui.Col.Text,          imgui.ImVec4(0.00,1.00,1.00,1.0))
        imgui.PushStyleColor(imgui.Col.Border,        imgui.ImVec4(0.00,1.00,1.00,0.55))
    else
        imgui.PushStyleColor(imgui.Col.Button,        imgui.ImVec4(0.10,0.10,0.10,1.0))
        imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.16,0.16,0.16,1.0))
        imgui.PushStyleColor(imgui.Col.ButtonActive,  imgui.ImVec4(0.07,0.07,0.07,1.0))
        imgui.PushStyleColor(imgui.Col.Text,          imgui.ImVec4(0.45,0.45,0.45,1.0))
        imgui.PushStyleColor(imgui.Col.Border,        imgui.ImVec4(0.22,0.22,0.22,0.6))
    end
    imgui.PushFont(fonticons)
    local icone  = val and (fa.TOGGLE_ON .. " ") or (fa.TOGGLE_OFF .. " ")
    local rotulo = val and T("ligado","geral") or T("desl","geral")
    local muda   = imgui.Button(icone .. rotulo .. "##ck_" .. label, imgui.ImVec2(btnW, btnH))
    if muda then varBool[0] = not val end
    imgui.PopFont()
    imgui.PopStyleColor(5)
    imgui.Spacing()
    return muda
end

local function intConfig()
    seletorlang("1")
    if sliderCS(T("sensibilidadecamera","cfg"),    slPe,    0, 64) then salvar() end
    if sliderCS(T("sensibilidadeveh","cfg"), slCarro, 0, 64) then salvar() end
    imgui.Spacing()
    if checkboxs(T("camerafixa","cfg"), camFixa) then salvar() end
    if checkboxs(T("smooth","cfg"), remZoom) then salvar() end
end

local function intSobb()
    seletorlang("2")
    local ww  = imgui.GetWindowSize().x
    local pad = 15 * DPI

    local function linhaInfo(icone, texto)
        imgui.SetCursorPosX(pad)
        imgui.PushFont(fonticons)
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.00,1.00,1.00,1.0))
        imgui.Text(icone)
        imgui.PopStyleColor()
        imgui.PopFont()
        imgui.SameLine()
        imgui.Text(texto)
    end

    linhaInfo(fa.VIDEO,       T("script","info"))
    linhaInfo(fa.CODE_BRANCH, T("versao","info"))
    linhaInfo(fa.USER,        T("autores","info"))

    imgui.Spacing()
    imgui.SetCursorPosX(pad)
    imgui.PushTextWrapPos(ww - pad)
    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.65,0.65,0.65,1.0))

    imgui.Spacing()
    imgui.SetCursorPosX(pad)
    local b = math.sin(imgui.GetTime() * 2) * 0.12 + 0.22
    imgui.PushStyleColor(imgui.Col.Separator, imgui.ImVec4(0.00,1.00,1.00,b))
    imgui.Separator()
    imgui.PopStyleColor()
    imgui.Spacing()

    imgui.SetCursorPosX(pad)
    imgui.PushFont(fonticons)
    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.00,1.00,1.00,0.65))
    imgui.Text(fa.LIST)
    imgui.PopStyleColor()
    imgui.PopFont()
    imgui.SameLine()
    imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.00,1.00,1.00,0.65))
    imgui.Text(T("NotasUPdate","info"))
    imgui.PopStyleColor()
    imgui.Spacing()

    local lista = NotasUPdate[lang[0]] or NotasUPdate[0]
    for _, item in ipairs(lista) do
        imgui.SetCursorPosX(pad + 6*DPI)
        imgui.PushFont(fonticons)
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.00,1.00,1.00,0.55))
        imgui.Text(fa.CIRCLE_DOT)
        imgui.PopStyleColor()
        imgui.PopFont()
        imgui.SameLine()
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.00,1.00,1.00,0.45))
        imgui.Text(item[1])
        imgui.PopStyleColor()
        imgui.SameLine()
        imgui.PushStyleColor(imgui.Col.Text, imgui.ImVec4(0.82,0.82,0.82,1.0))
        imgui.Text(item[2])
        imgui.PopStyleColor()
    end

    imgui.Spacing()
    imgui.Spacing()

    local largBtn = (ww - pad*2 - 8*DPI) / 2
    imgui.SetCursorPosX(pad)
    imgui.PushStyleColor(imgui.Col.Button,        imgui.ImVec4(0.17,0.22,0.72,1.0))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.22,0.30,0.85,1.0))
    imgui.PushStyleColor(imgui.Col.ButtonActive,  imgui.ImVec4(0.13,0.17,0.60,1.0))
    imgui.PushStyleColor(imgui.Col.Text,          imgui.ImVec4(1.00,1.00,1.00,1.0))
    imgui.PushFont(fonticons)
    if imgui.Button(fa.LINK .. " Discord", imgui.ImVec2(largBtn, 34*DPI)) then
        url('https://discord.gg/gustax-mods-halloween-1225929838116864011')
    end
    imgui.PopFont()
    imgui.PopStyleColor(4)
    imgui.SameLine(0, 8*DPI)
    imgui.PushStyleColor(imgui.Col.Button,        imgui.ImVec4(0.72,0.07,0.07,1.0))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.85,0.10,0.10,1.0))
    imgui.PushStyleColor(imgui.Col.ButtonActive,  imgui.ImVec4(0.60,0.05,0.05,1.0))
    imgui.PushStyleColor(imgui.Col.Text,          imgui.ImVec4(1.00,1.00,1.00,1.0))
    imgui.PushFont(fonticons)
    if imgui.Button(fa.PLAY .. " YouTube", imgui.ImVec2(largBtn, 34*DPI)) then
        url('https://youtube.com/@surtzyx07?si=q27yOKVnXgUsnTHY')
    end
    imgui.PopFont()
    imgui.PopStyleColor(4)
    imgui.SameLine(0, 8*DPI)
    imgui.PushStyleColor(imgui.Col.Button,        imgui.ImVec4(0.00,0.00,0.00,1.0))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.10,0.10,0.10,1.0))
    imgui.PushStyleColor(imgui.Col.ButtonActive,  imgui.ImVec4(0.05,0.05,0.05,1.0))
    imgui.PushStyleColor(imgui.Col.Text,          imgui.ImVec4(1.00,1.00,1.00,1.0))
    imgui.PushFont(fonticons)
    if imgui.Button(fa.MUSIC .. " TikTok", imgui.ImVec2(largBtn, 34*DPI)) then
        url('https://www.tiktok.com/@emptyfiless_?_r=1&_t=ZS-954c20OjHwf')
    end
    imgui.PopFont()
    imgui.PopStyleColor(4)
end

local function Btabs(texto, idx)
    local icone = ""
    if fonticons then
        imgui.PushFont(fonticons)
        if idx == 0 then icone = fa.GEAR .. " "
        elseif idx == 1 then icone = fa.INFO .. " " end
        imgui.PopFont()
    end
    local larg = 120 * DPI
    local alt  = 45  * DPI
    imgui.SetCursorPosX((140*DPI - larg) / 2)
    if tabs[0] == idx then
        imgui.PushStyleColor(imgui.Col.Button,        imgui.ImVec4(0.00,0.14,0.14,1.0))
        imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.00,0.18,0.18,1.0))
        imgui.PushStyleColor(imgui.Col.ButtonActive,  imgui.ImVec4(0.00,0.10,0.10,1.0))
        imgui.PushStyleColor(imgui.Col.Text,          imgui.ImVec4(0.00,1.00,1.00,1.0))
    else
        imgui.PushStyleColor(imgui.Col.Button,        imgui.ImVec4(0.08,0.08,0.08,0.7))
        imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.00,0.10,0.10,0.9))
        imgui.PushStyleColor(imgui.Col.ButtonActive,  imgui.ImVec4(0.00,0.12,0.12,1.0))
        imgui.PushStyleColor(imgui.Col.Text,          imgui.ImVec4(0.60,0.60,0.60,1.0))
    end
    if imgui.Button(icone .. texto .. "##aba" .. idx, imgui.ImVec2(larg, alt)) then
        tabs[0] = idx
    end
    imgui.PopStyleColor(4)
    imgui.SetCursorPosY(imgui.GetCursorPosY() + 5*DPI)
end

imgui.OnFrame(function() return interImGui[0] end, function(self)
    local rX, rY = getScreenResolution()
    imgui.SetNextWindowPos(imgui.ImVec2(rX/2, rY/2), imgui.Cond.FirstUseEver, imgui.ImVec2(0.5, 0.5))
    imgui.SetNextWindowSize(imgui.ImVec2(580*DPI, 390*DPI), imgui.Cond.FirstUseEver)
    local brilho = math.sin(imgui.GetTime()*3)*0.2+0.8
    imgui.PushStyleColor(imgui.Col.Border, imgui.ImVec4(0.00,1.00,1.00,brilho))
    imgui.Begin("##SurtzyX Gostoso", interImGui,
        imgui.WindowFlags.AlwaysAutoResize +
        imgui.WindowFlags.NoCollapse +
        imgui.WindowFlags.NoTitleBar)
    gradienteLateral()
    imgui.PopStyleColor()

    imgui.BeginChild("tabss", imgui.ImVec2(140*DPI, 0), true, imgui.WindowFlags.NoScrollbar)
    if logo then
        imgui.SetCursorPos(imgui.ImVec2((140*DPI - 110*DPI)/2, 5*DPI))
        imgui.Image(logo, imgui.ImVec2(110*DPI, 110*DPI))
    end
    imgui.SetCursorPosY(125*DPI)
    Btabs(T("config","geral"), 0)
    Btabs(T("sobre","geral"),  1)
    imgui.SetCursorPosY(imgui.GetWindowSize().y - 45*DPI)
    imgui.SetCursorPosX((140*DPI - 110*DPI)/2)
    imgui.PushStyleColor(imgui.Col.Button,        imgui.ImVec4(0.10,0.10,0.10,1.0))
    imgui.PushStyleColor(imgui.Col.ButtonHovered, imgui.ImVec4(0.16,0.16,0.16,1.0))
    imgui.PushStyleColor(imgui.Col.ButtonActive,  imgui.ImVec4(0.07,0.07,0.07,1.0))
    imgui.PushStyleColor(imgui.Col.Text,          imgui.ImVec4(0.65,0.65,0.65,1.0))
    if imgui.Button(T("fechar","geral"), imgui.ImVec2(110*DPI, 35*DPI)) then interImGui[0] = false end
    imgui.PopStyleColor(4)
    imgui.EndChild()

    imgui.SameLine()
    imgui.BeginChild("Conteudo", imgui.ImVec2(0,0), true, imgui.WindowFlags.NoScrollbar)
    if tabs[0] == 0 then intConfig()
    elseif tabs[0] == 1 then intSobb() end
    imgui.EndChild()

    imgui.End()
end)

imgui.OnInitialize(function()
    imgui.GetIO().IniFilename     = nil
    imgui.GetIO().MouseDrawCursor = false
    local cfgFonte      = imgui.ImFontConfig()
    cfgFonte.MergeMode  = true
    cfgFonte.PixelSnapH = true
    local rangeIco = imgui.new.ImWchar[3](fa.min_range, fa.max_range, 0)
    fonticons = imgui.GetIO().Fonts:AddFontFromMemoryCompressedBase85TTF(
        fa.get_font_data_base85('solid'), 13*DPI, cfgFonte, rangeIco)
    local estilo = imgui.GetStyle()
    estilo:ScaleAllSizes(DPI)
    estilo.WindowRounding    = 12
    estilo.ChildRounding     = 8
    estilo.FrameRounding     = 6
    estilo.PopupRounding     = 8
    estilo.ScrollbarRounding = 8
    estilo.GrabRounding      = 6
    estilo.TabRounding       = 6
    estilo.WindowBorderSize  = 2.0
    estilo.FrameBorderSize   = 0.0
    local c   = estilo.Colors
    local col = imgui.Col
    local V4  = imgui.ImVec4
    c[col.Text]                = V4(1.00,1.00,1.00,1.00)
    c[col.TextDisabled]        = V4(0.40,0.40,0.40,1.00)
    c[col.WindowBg]            = V4(0.07,0.07,0.07,0.97)
    c[col.ChildBg]             = V4(0.05,0.05,0.05,0.80)
    c[col.PopupBg]             = V4(0.08,0.08,0.08,1.00)
    c[col.Border]              = V4(0.00,1.00,1.00,0.45)
    c[col.BorderShadow]        = V4(0.00,0.00,0.00,0.00)
    c[col.FrameBg]             = V4(0.10,0.10,0.10,1.00)
    c[col.FrameBgHovered]      = V4(0.14,0.14,0.14,1.00)
    c[col.FrameBgActive]       = V4(0.17,0.17,0.17,1.00)
    c[col.TitleBg]             = V4(0.05,0.05,0.05,1.00)
    c[col.TitleBgActive]       = V4(0.05,0.05,0.05,1.00)
    c[col.TitleBgCollapsed]    = V4(0.05,0.05,0.05,1.00)
    c[col.MenuBarBg]           = V4(0.07,0.07,0.07,1.00)
    c[col.ScrollbarBg]         = V4(0.05,0.05,0.05,1.00)
    c[col.ScrollbarGrab]       = V4(0.00,1.00,1.00,0.75)
    c[col.ScrollbarGrabHovered]= V4(0.00,1.00,1.00,1.00)
    c[col.ScrollbarGrabActive] = V4(0.00,1.00,1.00,1.00)
    c[col.CheckMark]           = V4(0.00,1.00,1.00,1.00)
    c[col.SliderGrab]          = V4(0.00,1.00,1.00,1.00)
    c[col.SliderGrabActive]    = V4(0.00,0.85,0.85,1.00)
    c[col.Button]              = V4(0.10,0.10,0.10,1.00)
    c[col.ButtonHovered]       = V4(0.17,0.17,0.17,1.00)
    c[col.ButtonActive]        = V4(0.07,0.07,0.07,1.00)
    c[col.Header]              = V4(0.00,0.16,0.16,1.00)
    c[col.HeaderHovered]       = V4(0.00,0.20,0.20,1.00)
    c[col.HeaderActive]        = V4(0.00,0.12,0.12,1.00)
    c[col.Separator]           = V4(0.00,1.00,1.00,0.25)
    c[col.SeparatorHovered]    = V4(0.00,1.00,1.00,0.55)
    c[col.SeparatorActive]     = V4(0.00,1.00,1.00,0.85)
    c[col.ResizeGrip]          = V4(0.00,1.00,1.00,0.18)
    c[col.ResizeGripHovered]   = V4(0.00,1.00,1.00,0.50)
    c[col.ResizeGripActive]    = V4(0.00,1.00,1.00,0.88)
    local caminho = getWorkingDirectory() .. '/resource/Camera PC/logocam.png'
    local arq = io.open(caminho, "r")
    if arq then
        arq:close()
        pcall(function() logo = imgui.CreateTextureFromFile(caminho) end)
    end
end)

local function intCreditos()
    if not interCreditos then return end
    local decorrido = os.clock() - InCreditos
    if decorrido > DCreditos then
        interCreditos = false
        return
    end
    local sw, _      = getScreenResolution()
    local progresso  = 1.0 - (decorrido / DCreditos)
    local larginterImGui = 450
    local altinterImGui  = 190
    local px         = sw - larginterImGui - 20
    local py         = 50
    local corDest    = ARGB(255, 0, 255, 255)
    local corFundo   = ARGB(245, 28, 28, 32)
    local corPrim    = ARGB(255, 255, 255, 255)
    local corSec     = ARGB(200, 200, 200, 200)
    local corYT      = ARGB(255, 220, 50,  50)
    local corTT      = ARGB(255, 255, 255, 255)
    local dl = imgui.GetBackgroundDrawList()
    for i = 0, 3 do
        local d = 8 - (i * 2)
        dl:AddRectFilled(imgui.ImVec2(px+d, py+d), imgui.ImVec2(px+larginterImGui+d, py+altinterImGui+d), ARGB(25-i*5, 0, 0, 0), 12)
    end
    dl:AddRectFilled(imgui.ImVec2(px, py), imgui.ImVec2(px+larginterImGui, py+altinterImGui), corFundo, 12)
    dl:AddRectFilled(imgui.ImVec2(px, py), imgui.ImVec2(px+6, py+altinterImGui), corDest, 12, 1)
    dl:AddText(imgui.ImVec2(px+35, py+28), corDest, fa.VIDEO)
    dl:AddText(imgui.ImVec2(px+83, py+20), corPrim, "CÂMERA ESTÁTICA PC 2.0")
    local cy  = py + 70
    local altL = 30
    local cx  = px + 30
    local dtx = 45

    dl:AddText(imgui.ImVec2(cx, cy), corDest, fa.USER)
    dl:AddText(imgui.ImVec2(cx+dtx, cy), corSec, "Autores: SurtzyX, bekasuyy")

    local function linkClicavel(y, icone, prefixo, nome, cor, url)
        dl:AddText(imgui.ImVec2(cx, y), corDest, icone)
        local szPref = imgui.CalcTextSize(prefixo)
        local szNome = imgui.CalcTextSize(nome)
        dl:AddText(imgui.ImVec2(cx+dtx, y), corSec, prefixo)
        local nx = cx+dtx+szPref.x
        local hover = (function(x,yy,w,h)
            local mx, my = imgui.GetMousePos().x, imgui.GetMousePos().y
            return mx >= x and mx <= x+w and my >= yy and my <= yy+h
        end)(nx, y, szNome.x, szNome.y)
        dl:AddText(imgui.ImVec2(nx, y), cor, nome)
        if hover then
            dl:AddLine(imgui.ImVec2(nx, y+szNome.y+1), imgui.ImVec2(nx+szNome.x, y+szNome.y+1), cor, 1.5)
            if imgui.IsMouseClicked(0) then url(url) end
        end
    end

    linkClicavel(cy+altL,   fa.HEART, "YouTube: ",  "@SurtzyX07",        corYT, 'https://youtube.com/@surtzyx07?si=q27yOKVnXgUsnTHY')
    linkClicavel(cy+altL*2, fa.MUSIC, "TikTok: ",   "@emptyfiless_",      corTT, 'https://www.tiktok.com/@emptyfiless_?_r=1&_t=ZS-954c20OjHwf')

    local barY  = py + altinterImGui - 8
    local largP = larginterImGui * progresso
    dl:AddRectFilled(imgui.ImVec2(px, barY), imgui.ImVec2(px+larginterImGui, barY+4), ARGB(100, 60, 60, 65), 0, 12)
    if largP > 0 then
        dl:AddRectFilled(imgui.ImVec2(px, barY), imgui.ImVec2(px+largP, barY+4), corDest, 0, 12)
    end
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
script_version("2.0")
script_url("https://discord.gg/gustax-mods-halloween-1225929838116864011")
script_description("/cam")