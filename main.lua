-- ============================================================
-- BMP Pro - Bildanzeige nach Regeln, fuer FrSky Ethos
--
-- Zeigt ein Bitmap an, das ueber eine geordnete Liste von Regeln
-- bestimmt wird. Jede Regel kann an Flugphasen und an eine
-- "Aktiviert durch"-Bedingung geknuepft werden - dieselbe
-- Schalterauswahl wie bei den Mixern, inklusive Invertierung (!SA)
-- und logischer Verknuepfung.
--
-- Die Regeln werden von OBEN nach UNTEN geprueft. Die erste Regel,
-- deren Bedingungen erfuellt sind, bestimmt das Bild. Regeln ohne
-- Bild werden uebersprungen. Passt keine Regel, erscheint das
-- Standard-Bild.
--
-- Konfiguration - eine Zeile je Regel, Details per [+] ausklappbar:
--
--   1. bild.bmp                           [+] [^] [v] [X]
--
--   1. bild.bmp                           [-] [^] [v] [X]
--          Bild                               [bild.bmp]
--          Alle Flugphasen                          [Ja]
--          Aktiviert durch                         [SA+]
--
-- Die Flugphasen-Auswahl erscheint nur, wenn "Alle Flugphasen" auf
-- Nein steht.
--
-- NUR FUER ETHOS: verwendet ausschliesslich APIs aus der offiziellen
-- Ethos-Lua-Referenz (system.*, model.*, form.*, lcd.*, storage.*) sowie io und os.
-- Nicht kompatibel mit OpenTX/EdgeTX.
--
-- INSTALLATION
--   Lua-Datei      /scripts/BmpPro/main.lua
--   Button-Icons   /scripts/BmpPro/bitmaps/   (mask_*.png mitkopieren)
--   Eigene Bilder  /bitmaps/BmpPro/
--   Einstellungen  /scripts/BmpProModelle/   (schreibt das Widget selbst)
--
-- ------------------------------------------------------------
-- WARUM DIE EINSTELLUNGEN IN EINER DATEI LIEGEN
--
-- Der Widget-Speicher von Ethos (storage.*) fasst nur rund 210 Zeichen
-- und ist eine Liste, kein Woerterbuch: Der Schluesselname wird
-- ignoriert, es zaehlt allein die Reihenfolge der Aufrufe (FrSky,
-- ETHOS-Feedback-Community #2033, #5462, #5495). Was nicht mehr
-- hineinpasst, geht still verloren.
--
-- Dort steht deshalb nur der Name einer Datei. Die Einstellungen selbst
-- liegen in /scripts/BmpProModelle/, neben dem Widget-Ordner, damit ein
-- Update sie nicht anfasst. Siehe Abschnitt "Persistenz".
--
-- Dazu kommt: Ethos kann nicht alle Flugphasen im Voraus nennen, nur
-- die gerade aktive. Sie werden daher zur Laufzeit eingesammelt -
-- siehe Abschnitt "Flugphasen".
-- ============================================================

local MAX_FM    = 20   -- maximale Anzahl Flugphasen, die geprüft werden
local MAX_RULES = 20   -- maximale Anzahl Regeln
local BMP_PATH  = "/bitmaps/BmpPro"
local DATA_DIR  = "/scripts/BmpProModelle/"   -- eine Datei je Widget, <Modell>.lua

-- Widget-Metadaten (fuer den Info-Bereich in der Konfiguration)
local SCRIPT_VERSION = "1.1.1"
local SCRIPT_AUTHOR  = "Stefan Tippl"
local GITHUB_REPO    = "darkblue-ac/Ethos_Lua_BmpPro"

-- Einrueckung der aufgeklappten Detailzeilen
local INDENT    = "       "

-- ------------------------------------------------------------
-- Sprache / Uebersetzungen
--
-- system.getLocale() liefert den Sprachcode ("de", "en", "fr", ...).
-- Ist die Sprache Deutsch, zeigen wir deutsche Texte, sonst immer
-- Englisch. Die Sprache wird einmalig beim Laden bestimmt.
-- ------------------------------------------------------------
local T = {
    de = {
        widgetName   = "BMP Pro",
        imagesUnder  = "Bildordner",
        fallback     = "Standard-Bild",
        image        = "Bild",
        allPhases    = "Alle Flugphasen",
        activatedBy  = "Aktiviert durch",
        noImage      = "(kein Bild)",
        addRule      = "+ Regel hinzufügen",
        confirmTitle = "Bestätigen",
        confirmDel   = "Regel %d wirklich löschen?",
        yes          = "Ja",
        no           = "Nein",
        infoTitle    = "Widget-Informationen",
        infoRepo     = "GitHub",
        infoVersion  = "Version",
        infoAuthor   = "Autor",
        infoFile     = "Einstellungen",
        fileNone     = "(noch keine Datei)",
        fileFailed   = "!  Datei nicht schreibbar",
        fileMissing  = "Datei fehlt:",
        helpLine     = "Hilfe",
        helpTitle    = "Hilfe",
        ok           = "OK",
        helpMessage  = "BMP Pro zeigt ein Bild je nach Regel an.\n\n\z
Bilder ablegen unter:\n%s\n\n\z
Flugphasen: Ethos liefert nur die gerade aktive Phase. Damit alle \z
Phasen zur Auswahl erscheinen, einmal alle Flugphasen am Sender \z
durchschalten.\n\n\z
Regeln werden von OBEN nach UNTEN geprueft. Die erste Regel, deren \z
Bedingungen erfuellt sind, bestimmt das angezeigte Bild. Regeln ohne \z
Bild werden uebersprungen. Passt keine Regel, wird das Standard-Bild \z
(Fallback) angezeigt.\n\n\z
EINSTELLUNGEN:\n\z
Sie liegen als Datei unter\n%s\n\z
Fuer eine Sicherung diesen Ordner zusammen mit den Modellen kopieren. \z
Der Dateiname steht unter Widget-Informationen. Ein kopiertes oder \z
umbenanntes Modell bekommt automatisch eine eigene Datei.\n\n\z
BILDER:\n\z
BMP als 16 Bit RGB565 - zeichnet schneller als PNG. Am besten genau \z
in Widget-Groesse anlegen: Das spart Speicher und Rechenzeit. Solange \z
kein Bild gewaehlt ist, zeigt das Widget seine Groesse in Pixeln an.",
        noBitmap     = ": kein Bitmap",
        ruleWord     = "Regel",
        fallbackWord = "Fallback",
    },
    en = {
        widgetName   = "BMP Pro",
        imagesUnder  = "Image folder",
        fallback     = "Default image",
        image        = "Image",
        allPhases    = "All flight modes",
        activatedBy  = "Activated by",
        noImage      = "(no image)",
        addRule      = "+ Add rule",
        confirmTitle = "Confirm",
        confirmDel   = "Really delete rule %d?",
        yes          = "Yes",
        no           = "No",
        infoTitle    = "Widget information",
        infoRepo     = "GitHub",
        infoVersion  = "Version",
        infoAuthor   = "Author",
        infoFile     = "Settings",
        fileNone     = "(no file yet)",
        fileFailed   = "!  Cannot write file",
        fileMissing  = "File missing:",
        helpLine     = "Help",
        helpTitle    = "Help",
        ok           = "OK",
        helpMessage  = "BMP Pro shows an image based on rules.\n\n\z
Place images in:\n%s\n\n\z
Flight modes: Ethos only reports the currently active mode. To make \z
all modes appear for selection, cycle through every flight mode on \z
the radio once.\n\n\z
Rules are checked from TOP to BOTTOM. The first rule whose conditions \z
are met determines the displayed image. If no rule matches, the \z
default image (fallback) is shown. Rules without an image are \z
skipped.\n\n\z
SETTINGS:\n\z
They are stored as a file in\n%s\n\z
For a backup, copy this folder together with your models. The file \z
name is shown under Widget information. A copied or renamed model \z
automatically gets its own file.\n\n\z
IMAGES:\n\z
BMP as 16-bit RGB565 - draws faster than PNG. Ideally make images \z
exactly the widget size: this saves memory and drawing time. As long \z
as no image is selected, the widget shows its size in pixels.",
        noBitmap     = ": no bitmap",
        ruleWord     = "Rule",
        fallbackWord = "Fallback",
    },
}

-- Sprache einmalig bestimmen: Deutsch bei "de", sonst Englisch
local LANG = "en"
do
    local ok, loc = pcall(function() return system.getLocale() end)
    if ok and type(loc) == "string" and loc:sub(1, 2) == "de" then
        LANG = "de"
    end
end

-- tr(key): liefert den uebersetzten Text zum Schluessel
local function tr(key)
    local tab = T[LANG] or T.en
    return tab[key] or T.en[key] or key
end

-- Button-Icons (Masken), relativer Pfad "bitmaps/...".
-- Ethos zeichnet die Maske selbst in den Button (icon-Parameter), die
-- Farbe kommt vom Theme. Einmalig laden, mit pcall abgesichert:
-- fehlen die Dateien, faellt der Button auf ein Textzeichen zurueck.
local ICON_DIR = "bitmaps/"

local function loadMaskSafe(file)
    local ok, mask = pcall(function() return lcd.loadMask(ICON_DIR .. file) end)
    if ok and mask ~= nil then return mask end
    return nil
end

-- Alle Masken sind invertiert (undurchsichtige Flaeche, Symbol als
-- Aussparung) -> Ethos zeichnet einen dunklen Button mit hellem Symbol.
local iconPlus   = loadMaskSafe("mask_plus.png")
local iconMinus  = loadMaskSafe("mask_minus.png")
local iconUp     = loadMaskSafe("mask_up.png")
local iconDown   = loadMaskSafe("mask_down.png")
local iconDelete = loadMaskSafe("mask_delete.png")

-- ------------------------------------------------------------
-- Hilfsfunktionen
-- ------------------------------------------------------------

-- buildPath(filename)
-- Baut den vollständigen Pfad zum Bitmap zusammen
local function buildPath(filename)
    if filename == nil or filename == "" then return nil end
    if string.find(filename, "/") then return filename end
    return BMP_PATH .. "/" .. filename
end

-- resetBitmaps(widget)
-- Verwirft alle geladenen Bitmaps. Danach laedt wakeup() das aktuelle
-- Bild neu und zeichnet neu, weil sich das Bitmap-Objekt aendert.
local function resetBitmaps(widget)
    widget.cache     = {}
    widget.failedAt  = {}
    widget.activeBmp = nil
end

-- requestRefresh(widget)
-- Laesst wakeup() fuer REFRESH_WINDOW_S Sekunden bei jedem Aufruf neu
-- zeichnen. Gebraucht nach dem Schliessen der Konfiguration - Grund
-- steht bei write().
local REFRESH_WINDOW_S = 2

local function requestRefresh(widget)
    widget.refreshUntil = os.clock() + REFRESH_WINDOW_S
end

-- slotList(line, widths)
-- Wrapper um form.getFieldSlots(). Die Ethos-Referenz indiziert die
-- Rueckgabe ab 0 (Beispiel: form.getFieldSlots(line, {...})[0]).
-- Damit das Script unabhaengig von der Firmware-Variante korrekt
-- liegt, ermitteln wir die Basis und liefern eine 1-basierte Liste.
local function slotList(line, widths)
    local ok, raw = pcall(function() return form.getFieldSlots(line, widths) end)
    if not ok or type(raw) ~= "table" then return {} end

    local base = (raw[0] ~= nil) and 0 or 1
    local out = {}
    for i = 1, #widths do
        out[i] = raw[base + i - 1]
    end
    return out
end

-- ============================================================
-- FLUGPHASEN in Ethos
--
-- Ethos bietet KEINE Funktion, um alle Flugphasen im Voraus zu lesen
-- (model.getFlightMode existiert nicht - das ist EdgeTX). Verfuegbar
-- ist nur die AKTIVE Phase ueber die Source CURRENT_FLIGHT_MODE:
--   :value()       -> Index der aktiven Phase (0..)
--   :stringValue() -> Name der aktiven Phase
--
-- Daher sammeln wir die Phasen zur Laufzeit: Beim Durchschalten wird
-- jedes Index->Name-Paar gemerkt. Der INDEX ist der stabile Schluessel
-- (Auswahl wird per Index gespeichert, uebersteht Umbenennungen). Der
-- Name dient nur zur Anzeige und wird bei Umbenennung einfach zum
-- schon bekannten Index aktualisiert - es entsteht KEIN neuer Eintrag,
-- also auch keine "Geister-Phasen" durch Tipp-Zwischenstaende.
-- ============================================================

-- getActiveFm(widget) -> index, name
-- Liefert Index UND Namen der aktuell aktiven Flugphase.
local function getActiveFm(widget)
    local idx, name = 0, nil
    if widget.fmSource then
        local okV, v = pcall(function() return widget.fmSource:value() end)
        if okV and type(v) == "number" then idx = math.floor(v + 0.5) end
        local okN, n = pcall(function() return widget.fmSource:stringValue() end)
        if okN and type(n) == "string" and n ~= "" then name = n end
    end
    if idx < 0 or idx >= MAX_FM then idx = 0 end
    return idx, name
end

-- rememberFm(widget, idx, name)
-- Traegt die aktive Phase in die bekannte Liste ein. Existiert der
-- Index schon, wird nur der Name aktualisiert (kein Duplikat, keine
-- Geister-Eintraege). Neue Indizes werden sortiert eingefuegt.
--
-- Die Liste ist reine Laufzeitinformation und wird NICHT gespeichert -
-- die Namen wuerden Platz kosten, den die Regeln brauchen, und sind
-- nach einmaligem Durchschalten ohnehin wieder da. Deshalb wird hier
-- auch kein model.dirty() ausgeloest: das wuerde bei jeder erstmalig
-- gesehenen Flugphase das komplette Modell sichern, fuer Daten, die
-- dabei gar nicht mitgeschrieben werden.
local function rememberFm(widget, idx, name)
    if type(idx) ~= "number" then return end
    widget.fmList = widget.fmList or {}
    for _, fm in ipairs(widget.fmList) do
        if fm.index == idx then
            -- schon bekannt: nur Namen aktualisieren, falls einer kam
            if name ~= nil and name ~= "" then fm.name = name end
            return
        end
    end
    if #widget.fmList >= MAX_FM then return end
    table.insert(widget.fmList, { index = idx, name = name or ("FM" .. idx) })
    table.sort(widget.fmList, function(a, b) return a.index < b.index end)
end

-- ensureRulePhasesListed(widget)
-- Sorgt dafuer, dass jeder Flugphasen-Index, den irgendeine Regel
-- benutzt, auch in der Auswahlliste auftaucht - selbst wenn die Phase
-- in dieser Sitzung noch nicht aktiv war. Angezeigt wird dann "FM<n>",
-- bis der echte Name das erste Mal gesehen wurde. Ohne das koennte
-- eine einmal gesetzte Flugphase in der Konfiguration unsichtbar und
-- damit nicht mehr abwaehlbar sein.
local function ensureRulePhasesListed(widget)
    widget.fmList = widget.fmList or {}
    for _, r in ipairs(widget.rules or {}) do
        for k, v in pairs(r.phasesSet or {}) do
            if v == true and type(k) == "number" then
                local idx   = math.floor(k)
                local found = false
                for _, fm in ipairs(widget.fmList) do
                    if fm.index == idx then found = true; break end
                end
                if not found and idx >= 0 and idx < MAX_FM then
                    widget.fmList[#widget.fmList + 1] = { index = idx, name = "FM" .. idx }
                end
            end
        end
    end
    table.sort(widget.fmList, function(a, b) return a.index < b.index end)
end

-- confirmDialog(fn, message)
-- Öffnet einen Bestätigungsdialog bevor eine destruktive Aktion
-- (Regel löschen) ausgeführt wird
local function confirmDialog(fn, message)
    return function()
        return form.openDialog({
            title   = tr("confirmTitle"),
            message = message,
            width   = 400,
            buttons = {
                { label = tr("no"),  action = function() return true end },
                { label = tr("yes"), action = function() fn(); return true end },
            },
            options = TEXT_LEFT
        })
    end
end

-- newRule()
-- Erzeugt eine neue, leere Regel mit Standardwerten
local function newRule()
    return {
        image            = "",
        allPhases        = true,
        phasesSet        = {},
        expanded         = false, -- nur UI-Zustand, wird nicht gespeichert
        activationSwitch = nil,   -- "Aktiviert durch", wie bei Mixern (form.addSwitchField)
        switchText       = nil,   -- gespeicherter Schalter, der sich nicht aufbauen liess
    }
end

-- ruleTitleText(widget, idx)
-- Baut den Text der Statuszeile einer Regel.
local function ruleTitleText(widget, idx)
    local rule = widget.rules[idx]
    if rule == nil then return "" end
    -- "!" = gespeicherter Schalter liess sich nicht aufbauen, die Regel
    -- ist gesperrt, bis unter "Aktiviert durch" neu gewaehlt wird.
    return string.format("%d. %s%s", idx,
        (rule.image ~= "" and rule.image) or tr("noImage"),
        rule.switchText and "  !" or "")
end

-- ------------------------------------------------------------
-- Ethos Widget Lifecycle
-- ------------------------------------------------------------

-- create()
-- Erstellt eine neue Widget-Instanz
local function create()
    local fmSource = nil
    local ok, src = pcall(function()
        return system.getSource({
            category = CATEGORY_FLIGHT_VALUE,
            member   = CURRENT_FLIGHT_MODE
        })
    end)
    if ok then fmSource = src end

    return {
        rules           = {},   -- geordnete Liste von Regeln
        fallbackImage   = "",   -- Bild, wenn keine Regel passt
        cache           = {},   -- [dateipfad] = geladenes Bitmap-Objekt
        failedAt        = {},   -- [dateipfad] = Zeitpunkt des letzten Fehlversuchs
        fmList          = {},   -- Liste { index=<n>, name=<Name> } der bekannten Flugmodi
        fmSource        = fmSource,
        activeFm        = 0,    -- INDEX des aktuell aktiven Flugmodus
        activeRuleIndex = nil,  -- Index der aktuell greifenden Regel (nil = Fallback)
        activeBmp       = nil,  -- Bitmap-Objekt, das paint() gerade zeichnet
        refreshUntil    = 0,    -- bis zu diesem os.clock() in jedem wakeup() neu zeichnen
        loaded          = false,-- true, sobald read() gelaufen ist
        id              = nil,  -- Dateiname ohne ".lua" in DATA_DIR
        fileModel       = nil,  -- Modellname, der in der Datei steht
        filePath        = nil,  -- Modelldatei, die in der Datei steht
        fileState       = nil,  -- nil = in Ordnung, "missing" oder "failed"
        checkFile       = false,-- true: wakeup() prueft einmalig, siehe checkDataFile
    }
end

-- init(widget)
-- Initialisiert Flugphasen und aktuellen Zustand
local function init(widget)
    local idx, nm = getActiveFm(widget)
    widget.activeFm = idx
    rememberFm(widget, idx, nm)
end

-- Vorab-Deklarationen:
--   configure     ruft sich nach strukturellen Aenderungen selbst auf
--   changed       wird erst unter "Persistenz" definiert, aber schon
--                 in der Konfiguration gebraucht
local configure
local changed

-- configure(widget)
-- Baut das Konfigurationsmenue auf: Standard-Bild, Regelliste,
-- Info-Bereich. Ruft sich nach strukturellen Aenderungen (Regel
-- hinzufuegen, verschieben, loeschen, auf-/zuklappen) selbst neu auf.
--
-- Jeder Setter ruft changed() auf, das die Datei sofort schreibt.
function configure(widget)
    -- Aktive Phase mitnehmen, damit sie in der Liste aktuell ist, und
    -- alle von Regeln benutzten Phasen sichtbar halten.
    local afIdx, afName = getActiveFm(widget)
    rememberFm(widget, afIdx, afName)
    ensureRulePhasesListed(widget)

    local lineFallback = form.addLine(tr("fallback"))
    form.addBitmapField(lineFallback, nil, BMP_PATH,
        function() return widget.fallbackImage or "" end,
        function(v)
            widget.fallbackImage   = v
            resetBitmaps(widget)
            changed(widget)
        end)

    for i = 1, #widget.rules do
        local idx = i
        local rule = widget.rules[idx]

        -- EINE Zeile pro Regel: Bildname + 4 Buttons mit Abstaenden:
        --   [+/-]   (Abstand)   [^] [v]   (Abstand)   [Papierkorb]
        local lHeader = form.addLine(ruleTitleText(widget, idx))

        -- Slot-Layout: Button, Luecke, Button, Button, Luecke, Button.
        -- Die Luecken-Slots (gap) werden nicht mit einem Button belegt
        -- und erzeugen so den optischen Abstand zwischen den Gruppen.
        local bw  = 44   -- Button-Breite
        local gap = 16   -- Abstand zwischen den Gruppen
        local slots = slotList(lHeader, { bw, gap, bw, bw, gap, bw })

        -- btnProps(icon, text, press): bei vorhandener Maske wird sie
        -- als "icon" gesetzt, sonst dient der Text als Rueckfallebene.
        local function btnProps(icon, text, press)
            if icon ~= nil then
                return { icon = icon, press = press }
            else
                return { text = text, press = press }
            end
        end

        -- [+/-] Details ein-/ausblenden (Neuaufbau noetig)
        form.addButton(lHeader, slots[1],
            btnProps(rule.expanded and iconMinus or iconPlus, rule.expanded and "-" or "+",
                function()
                    rule.expanded = not rule.expanded
                    form.clear()
                    configure(widget)
                    return true
                end))

        -- slots[2] = Luecke (bleibt leer)

        -- [^] nach oben (Neuaufbau noetig)
        form.addButton(lHeader, slots[3],
            btnProps(iconUp, "^",
                function()
                    if idx > 1 then
                        widget.rules[idx], widget.rules[idx - 1] = widget.rules[idx - 1], widget.rules[idx]
                        changed(widget)
                        form.clear()
                        configure(widget)
                    end
                    return true
                end))

        -- [v] nach unten
        form.addButton(lHeader, slots[4],
            btnProps(iconDown, "v",
                function()
                    if idx < #widget.rules then
                        widget.rules[idx], widget.rules[idx + 1] = widget.rules[idx + 1], widget.rules[idx]
                        changed(widget)
                        form.clear()
                        configure(widget)
                    end
                    return true
                end))

        -- slots[5] = Luecke (bleibt leer)

        -- [Papierkorb] loeschen
        form.addButton(lHeader, slots[6],
            btnProps(iconDelete, "X",
                confirmDialog(
                    function()
                        table.remove(widget.rules, idx)
                        changed(widget)
                        form.clear()
                        configure(widget)
                    end,
                    string.format(tr("confirmDel"), idx)
                )))

        -- Detailzeilen nur bei aufgeklappter Regel
        if rule.expanded then
            -- Bild aendern erfordert KEINEN Neuaufbau (nur Wert setzen).
            local lImg = form.addLine(INDENT .. tr("image"))
            form.addBitmapField(lImg, nil, BMP_PATH,
                function() return rule.image or "" end,
                function(v)
                    rule.image            = v
                    resetBitmaps(widget)
                    changed(widget)
                end)

            -- "Alle Flugphasen" blendet die Flugphasen-Liste ein/aus,
            -- daher ist hier ein Neuaufbau noetig.
            local lAll = form.addLine(INDENT .. tr("allPhases"))
            form.addBooleanField(lAll, nil,
                function() return rule.allPhases end,
                function(v)
                    rule.allPhases        = v
                    changed(widget)
                    form.clear()
                    configure(widget)
                end)

            if not rule.allPhases then
                for _, fm in ipairs(widget.fmList or {}) do
                    local key = fm.index
                    local lFm = form.addLine(INDENT .. INDENT .. fm.name)
                    -- WICHTIG: KEIN Neuaufbau. Ein Flugphasen-Schalter aendert
                    -- nur einen Wert - die Liste selbst bleibt gleich. Damit
                    -- bleibt die Ansicht exakt stehen, nichts springt.
                    form.addBooleanField(lFm, nil,
                        function() return rule.phasesSet[key] == true end,
                        function(v)
                            if v then
                                rule.phasesSet[key] = true
                            else
                                rule.phasesSet[key] = nil
                            end
                            changed(widget)
                        end)
                end
            end

            -- "Aktiviert durch" - kein Neuaufbau noetig.
            local lAct = form.addLine(INDENT .. tr("activatedBy"))
            form.addSwitchField(lAct, nil,
                function() return rule.activationSwitch end,
                function(v)
                    rule.activationSwitch = v
                    rule.switchText       = nil
                    changed(widget)
                end)
        end
    end

    if #widget.rules < MAX_RULES then
        local lAdd = form.addLine("")
        form.addButton(lAdd, nil, {
            text = tr("addRule"),
            press = function()
                table.insert(widget.rules, newRule())
                changed(widget)
                form.clear()
                configure(widget)
                return true
            end
        })
    end

    -- Info-Panel: Hilfe + GitHub, Version, Autor (wie im color-value Widget)
    local okPanel, infoPanel = pcall(function() return form.addExpansionPanel(tr("infoTitle")) end)
    if okPanel and infoPanel then
        pcall(function() infoPanel:open(false) end)

        -- Hilfe-Zeile mit "?"-Button, oeffnet ein Popup mit Erklaerungen
        -- (Bildpfad, Flugphasen durchschalten, Regel-Reihenfolge).
        local lHelp = infoPanel:addLine(tr("helpLine"))
        form.addButton(lHelp, nil, {
            text = "?",
            press = function()
                local w = 400
                local okW, ww = pcall(function() return (lcd.getWindowSize()) end)
                if okW and type(ww) == "number" and ww > 0 then
                    w = math.floor(ww * 0.9)
                end
                return form.openDialog({
                    title   = tr("helpTitle"),
                    message = string.format(tr("helpMessage"), BMP_PATH, DATA_DIR),
                    width   = w,
                    buttons = { { label = tr("ok"), action = function() return true end } },
                    options = TEXT_LEFT,
                    closeWhenClickOutside = true,
                })
            end
        })

        local lPath = infoPanel:addLine(tr("imagesUnder"))
        form.addStaticText(lPath, nil, BMP_PATH)

        -- Dateiname, damit sich die Einstellungen am Rechner finden lassen.
        local lFile    = infoPanel:addLine(tr("infoFile"))
        local fileText = widget.id and (widget.id .. ".lua") or tr("fileNone")
        if widget.fileState == "missing" then
            fileText = tr("fileMissing") .. " " .. fileText
        elseif widget.fileState == "failed" then
            fileText = tr("fileFailed")
        end
        form.addStaticText(lFile, nil, fileText)

        local l1 = infoPanel:addLine(tr("infoRepo"))
        form.addStaticText(l1, nil, GITHUB_REPO)
        local l2 = infoPanel:addLine(tr("infoVersion"))
        form.addStaticText(l2, nil, SCRIPT_VERSION)
        local l3 = infoPanel:addLine(tr("infoAuthor"))
        form.addStaticText(l3, nil, SCRIPT_AUTHOR)
    end
end

-- ============================================================
-- Persistenz
--
-- DATEI /scripts/BmpProModelle/<Modell>.lua - die Einstellungen:
--
--   return {
--     model = "Actros", path = "actros.bin",   -- erkennt Modellkopien
--     fallback = "lkw.bmp",
--     rules = {
--       { image = "kran.bmp", all = false, phases = { 1, 2 }, switch = "10.24.1" },
--     },
--   }
--
--   Liegen im selben Modell mehrere BMP-Pro-Widgets, heissen die
--   weiteren Dateien <Modell>_2.lua usw. Zu jeder Datei gibt es eine
--   gleich aufgebaute .bak.lua: Sie wird VOR der eigentlichen Datei
--   geschrieben, so ist auch nach einem Stromausfall mitten im
--   Schreiben immer eine der beiden vollstaendig.
--
-- WIDGET-SPEICHER - nur der Verweis, ein einziger Wert:
--
--   "<dateiname ohne .lua>"
-- ============================================================

-- encodeSwitch(sw) / decodeSwitch(str)
-- Ein Schalter wird als Kategorie, Nummer und Optionen gespeichert und
-- mit system.getSource() wieder aufgebaut. Auf der Tandem XE geprueft
-- (eigenes Test-Widget): "10.0" Schalterstellung, "10.24.1" dieselbe
-- invertiert, "13.4" logischer Schalter - der Nachbau lief jeweils
-- identisch mit dem Original.
--
-- Laesst sich ein Schalter nicht beschreiben, wird "?" gespeichert:
-- Die Regel bleibt dann gesperrt, statt den Schalter stillschweigend zu
-- verlieren und ohne Bedingung zu greifen.
local function callNum(obj, method)
    local ok, v = pcall(function() return obj[method](obj) end)
    if ok and type(v) == "number" then return math.floor(v) end
    return nil
end

local function encodeSwitch(sw)
    local c, m = callNum(sw, "category"), callNum(sw, "member")
    if c == nil or m == nil then return "?" end
    local o = callNum(sw, "options")
    if o and o ~= 0 then return string.format("%d.%d.%d", c, m, o) end
    return string.format("%d.%d", c, m)
end

local function decodeSwitch(str)
    local c, m, o = str:match("^(%-?%d+)%.(%-?%d+)%.?(%-?%d*)$")
    if c == nil then return nil end
    local spec = { category = tonumber(c), member = tonumber(m) }
    if o ~= "" then spec.options = tonumber(o) end
    local ok, src = pcall(function() return system.getSource(spec) end)
    if ok then return src end
    return nil
end

-- ruleSwitchText(rule) -> Text fuer die Datei, "" ohne Schalter
local function ruleSwitchText(r)
    if r.activationSwitch ~= nil then return encodeSwitch(r.activationSwitch) end
    return r.switchText or ""
end

-- ------------------------------------------------------------
-- Datei mit den Einstellungen
-- ------------------------------------------------------------

local function fileExists(path)
    local ok, f = pcall(io.open, path, "r")
    if ok and f then f:close(); return true end
    return false
end

-- loadTable(path)
-- Liest eine Datei "return {...}", ohne ihr Zugriff auf Funktionen zu
-- geben. Fehlt sie oder ist sie beschaedigt, kommt nil zurueck.
local function loadTable(path)
    local ok, chunk = pcall(loadfile, path, "t", {})
    if not ok or type(chunk) ~= "function" then
        ok, chunk = pcall(loadfile, path)   -- falls Ethos nur den Pfad annimmt
    end
    if not ok or type(chunk) ~= "function" then return nil end
    local ok2, t = pcall(chunk)
    if ok2 and type(t) == "table" then return t end
    return nil
end

local function writeFile(path, text)
    local okO, f = pcall(io.open, path, "w")
    if not okO or not f then
        -- Ordner fehlt (z.B. nur main.lua kopiert): anlegen, nochmal
        pcall(function() os.mkdir(DATA_DIR:sub(1, -2)) end)
        okO, f = pcall(io.open, path, "w")
        if not okO or not f then return false end
    end
    -- Als Fehler zaehlt nur eine gemeldete Ursache: Was write() im
    -- Erfolgsfall liefert, ist fuer Ethos nicht dokumentiert.
    local okW, _, err = pcall(function() return f:write(text) end)
    pcall(function() f:close() end)
    return okW and err == nil
end

-- modelIdent() -> Name, Modelldatei
-- Die Modelldatei wird mitgespeichert, weil zwei Modelle gleich heissen
-- koennen. Ein Laufwerk oder Ordner vor "models/" wird weggelassen.
local function modelIdent()
    local okN, name = pcall(function() return model.name() end)
    local okP, path = pcall(function() return model.path() end)
    name = (okN and type(name) == "string") and name or ""
    path = (okP and type(path) == "string") and path or ""
    return name, (path:gsub("^.*models/", ""))
end

-- safeName(text)
-- Modellname als Dateiname: nur Buchstaben, Ziffern, "-" und "_"
local UMLAUTS = { ["ä"] = "ae", ["ö"] = "oe", ["ü"] = "ue", ["Ä"] = "Ae", ["Ö"] = "Oe", ["Ü"] = "Ue", ["ß"] = "ss" }

local function safeName(text)
    for from, to in pairs(UMLAUTS) do text = text:gsub(from, to) end
    text = text:gsub("[^%w%-]+", "_"):sub(1, 30):gsub("^_+", ""):gsub("_+$", "")
    return text ~= "" and text or "Modell"
end

-- newId() -> freier Dateiname, nil wenn alle belegt sind
local function newId()
    local base = safeName((modelIdent()))
    for n = 1, 99 do
        local id = (n == 1) and base or (base .. "_" .. n)
        if not fileExists(DATA_DIR .. id .. ".lua") and not fileExists(DATA_DIR .. id .. ".bak.lua") then
            return id
        end
    end
    return nil
end

-- fileText(widget, name, path) -> Inhalt der Datei
local function fileText(widget, name, path)
    local out = {
        "-- BMP Pro: Einstellungen, wird vom Widget geschrieben",
        "return {",
        string.format("  model = %q,", name),
        string.format("  path = %q,", path),
        string.format("  fallback = %q,", widget.fallbackImage or ""),
        "  rules = {",
    }
    for i = 1, math.min(#widget.rules, MAX_RULES) do
        local r = widget.rules[i]
        local phases = {}
        for k, v in pairs(r.phasesSet or {}) do
            if v == true then phases[#phases + 1] = math.floor(k) end
        end
        table.sort(phases)
        out[#out + 1] = string.format("    { image = %q, all = %s, phases = { %s }, switch = %q },",
            r.image or "", tostring(r.allPhases == true), table.concat(phases, ", "), ruleSwitchText(r))
    end
    out[#out + 1] = "  },"
    out[#out + 1] = "}"
    return table.concat(out, "\n") .. "\n"
end

-- saveFile(widget) -> true, wenn die Datei steht
-- Legt beim ersten Mal einen Dateinamen fest. Eine fehlende oder
-- unlesbare Datei wird nicht ueberschrieben, sondern durch eine neue
-- ersetzt.
local function saveFile(widget)
    local id = widget.id
    if id == nil or widget.fileState == "missing" then id = newId() end
    local name, path = modelIdent()
    local ok = false
    if id ~= nil then
        local text = fileText(widget, name, path)
        ok = writeFile(DATA_DIR .. id .. ".bak.lua", text) and writeFile(DATA_DIR .. id .. ".lua", text)
    end
    if ok then
        widget.id, widget.fileModel, widget.filePath = id, name, path
        widget.fileState = nil
    else
        widget.fileState = "failed"
    end
    return ok
end

-- loadFile(widget)
-- Liest die Datei zu widget.id. Jeder Wert wird geprueft, denn die Datei
-- kann am Rechner bearbeitet worden sein.
local function loadFile(widget)
    local function str(v) return type(v) == "string" and v or "" end

    local d = loadTable(DATA_DIR .. widget.id .. ".lua") or loadTable(DATA_DIR .. widget.id .. ".bak.lua")
    if d == nil then
        widget.fileState = "missing"
        return
    end
    widget.fileModel     = str(d.model)
    widget.filePath      = str(d.path)
    widget.fallbackImage = str(d.fallback)
    for _, e in ipairs(type(d.rules) == "table" and d.rules or {}) do
        if type(e) == "table" and #widget.rules < MAX_RULES then
            local r = newRule()
            r.image     = str(e.image)
            r.allPhases = e.all ~= false
            for _, idx in ipairs(type(e.phases) == "table" and e.phases or {}) do
                if math.type(idx) == "integer" then r.phasesSet[idx] = true end
            end
            local sw = str(e.switch)
            if sw ~= "" then
                r.activationSwitch = decodeSwitch(sw)
                if r.activationSwitch == nil then r.switchText = sw end
            end
            widget.rules[#widget.rules + 1] = r
        end
    end
end

-- changed(widget)
-- Nach jeder Aenderung in der Konfiguration: Datei schreiben. Das Modell
-- muss nur gesichert werden, wenn sich der Verweis geaendert hat.
function changed(widget)
    local before = widget.id
    if saveFile(widget) and widget.id ~= before then
        pcall(function() model.dirty() end)
    end
end

-- checkDataFile(widget)
-- Laeuft einmal, beim ersten wakeup() nach read(), und erkennt
-- Modellkopien: Der Verweis wird mitkopiert, die Datei gehoert aber dem
-- Original. Die Kopie bekommt eine eigene, sonst wuerden Aenderungen in
-- beiden Modellen wirken.
-- Nicht schon in read(): Ethos liefert waehrend des Modellwechsels unter
-- Umstaenden noch das vorige Modell (#3903, dort fuer create()).
local function checkDataFile(widget)
    if widget.id == nil or widget.fileState == "missing" then return end
    local name, path = modelIdent()
    local function differs(a, b) return a ~= "" and b ~= "" and a ~= b end
    if not differs(widget.fileModel, name) and not differs(widget.filePath, path) then return end

    local before = widget.id
    widget.id = nil
    if saveFile(widget) then
        pcall(function() model.dirty() end)
    else
        -- Nicht schreibbar: weiter die Datei des Originals anzeigen
        widget.id        = before
        widget.fileState = nil
    end
end

-- read(widget)
-- Liest den Verweis und die Datei dazu.
local function read(widget)
    widget.rules         = {}
    widget.fmList        = {}
    widget.fallbackImage = ""
    widget.id            = nil
    widget.fileState     = nil

    -- Nur ein Name, den safeName() erzeugt haben kann, ist ein Verweis
    local ok, id = pcall(function() return storage.read("file") end)
    if ok and type(id) == "string" and id:match("^[%w_%-]+$") then
        widget.id = id
        loadFile(widget)
    end

    -- Benutzte Flugphasen sichtbar halten (Namen werden nicht
    -- gespeichert; sie erscheinen als "FM<n>" bis zum ersten Auftreten)
    ensureRulePhasesListed(widget)

    resetBitmaps(widget)
    widget.activeRuleIndex = nil
    widget.activeFm        = 0
    widget.loaded          = true
    widget.checkFile       = true
    return true
end

-- write(widget)
-- Schreibt den Verweis auf die Datei, nie nil.
local function write(widget)
    -- Ethos ruft write() auch ohne vorheriges read() auf (z.B. direkt
    -- nach dem Anlegen des Widgets). Dann darf ein bestehender Verweis
    -- nicht durch einen leeren ersetzt werden.
    if not widget.loaded and widget.id == nil then return true end

    -- Ethos ruft write() beim Verlassen der Konfiguration auf - es ist
    -- das einzige Zeichen dafuer, dass sie zu ist. Auf dem Top-Display
    -- der Tandem XE geht das Neuzeichnen verloren, das wakeup() nach
    -- einer Bildauswahl noch bei offener Konfiguration anfordert, und
    -- das alte Bild bliebe bis zum Modellwechsel stehen. Deshalb hier
    -- kurz nachzeichnen, statt staendig im Takt.
    requestRefresh(widget)

    pcall(function() storage.write("file", widget.id or "") end)
    return true
end

-- ------------------------------------------------------------
-- Laufzeit
-- ------------------------------------------------------------

-- loadCached(widget, filename)
-- Laedt ein Bitmap und haelt es im Cache. Schluessel ist der
-- DATEIPFAD und nicht der Regel-Index - sonst wuerde nach dem
-- Verschieben einer Regel das Bild der alten Position weiterbenutzt.
--
-- Ein Fehlversuch wird NICHT dauerhaft gemerkt, sondern nach
-- RETRY_S Sekunden wiederholt - sonst bliebe ein Bild, das einmal
-- nicht ladbar war (Karte gerade belegt, Datei erst spaeter kopiert),
-- bis zum naechsten Modellwechsel weg.
local RETRY_S = 2

local function loadCached(widget, filename)
    local fullPath = buildPath(filename)
    if fullPath == nil then return nil end

    local bmp = widget.cache[fullPath]
    if bmp ~= nil then return bmp end

    local now  = os.clock()
    local last = widget.failedAt[fullPath]
    if last and now - last < RETRY_S then return nil end

    local ok, b = pcall(function() return lcd.loadBitmap(fullPath) end)
    if ok and b ~= nil then
        widget.cache[fullPath]    = b
        widget.failedAt[fullPath] = nil
        return b
    end
    widget.failedAt[fullPath] = now
    return nil
end

-- wakeup(widget)
-- Prüft regelmäßig Flugphase + Schalterbedingungen und ermittelt
-- die aktuell greifende Regel
local function wakeup(widget)
    if widget.checkFile then
        widget.checkFile = false
        checkDataFile(widget)
    end

    local fmIdx, fmName = getActiveFm(widget)
    widget.activeFm = fmIdx
    rememberFm(widget, fmIdx, fmName)

    local newRuleIndex = nil
    for i = 1, #widget.rules do
        local rule = widget.rules[i]
        -- Regeln ohne Bild zaehlen nicht: Eine frisch angelegte Regel
        -- gilt fuer alle Phasen und hat keinen Schalter - sie wuerde
        -- sofort greifen und das Standard-Bild verdecken.
        local hasImage = rule.image ~= nil and rule.image ~= ""
        local phaseOk = hasImage and (rule.allPhases or (rule.phasesSet[widget.activeFm] == true))
        -- Ein gespeicherter Schalter, den es nicht (mehr) gibt, sperrt
        -- die Regel, statt sie bedingungslos greifen zu lassen.
        local switchOk = rule.switchText == nil

        if phaseOk and rule.activationSwitch then
            local ok, val = pcall(function() return rule.activationSwitch:value() end)
            if ok then
                -- value() kann je nach Quelle eine Zahl ODER einen
                -- Wahrheitswert liefern - beides muss behandelt werden.
                if type(val) == "number" then
                    switchOk = val > 0
                elseif type(val) == "boolean" then
                    switchOk = val
                else
                    -- Unbekannter Typ -> Bedingung ignorieren statt
                    -- die Regel dauerhaft zu blockieren
                    switchOk = true
                end
            else
                switchOk = true
            end
        end
        -- Ist kein Schalter gewählt, gilt die Bedingung als
        -- "irrelevant" (switchOk bleibt true)

        if phaseOk and switchOk then
            newRuleIndex = i
            break
        end
    end

    local bmpName = widget.fallbackImage
    if newRuleIndex and widget.rules[newRuleIndex] then
        bmpName = widget.rules[newRuleIndex].image
    end
    local bmp = loadCached(widget, bmpName)

    -- Verglichen wird das Bitmap-OBJEKT, nicht der Dateiname: Nach
    -- einer Bildauswahl ist der Cache leer, das neu geladene Objekt
    -- ist ein anderes - also wird neu gezeichnet, auch wenn der Name
    -- gleich geblieben ist oder das Laden erst im zweiten Anlauf klappt.
    -- Neu gezeichnet wird nur bei einer Aenderung - und kurz nach dem
    -- Schliessen der Konfiguration (requestRefresh, siehe write()).
    if newRuleIndex ~= widget.activeRuleIndex or bmp ~= widget.activeBmp then
        widget.activeRuleIndex = newRuleIndex
        widget.activeBmp       = bmp
        lcd.invalidate()
    elseif os.clock() < widget.refreshUntil then
        lcd.invalidate()
    end
end

-- paint(widget)
-- Rendert das Widget: Bild der aktiven Regel oder Fallback-Bild
local function paint(widget)
    local w, h = lcd.getWindowSize()
    local idx  = widget.activeRuleIndex

    -- Geladen wird nur in wakeup(); paint() zeichnet, was dort bestimmt
    -- wurde. So loest erst ein erfolgreicher Ladevorgang das Neuzeichnen
    -- aus, und paint() greift nie selbst auf die Karte zu.
    local bmp = widget.activeBmp
    if bmp ~= nil then
        lcd.drawBitmap(0, 0, bmp, w, h)
    else
        lcd.color(lcd.RGB(60, 60, 60))
        lcd.drawFilledRectangle(0, 0, w, h)
        lcd.color(lcd.RGB(180, 180, 180))
        lcd.font(FONT_STD)
        local label = idx and (tr("ruleWord") .. " " .. idx) or tr("fallbackWord")
        -- Darunter die Groesse, in der hier gezeichnet wird - die Groesse,
        -- in der die Bilder am besten angelegt werden. Sie steht bewusst
        -- auf dem Widget und nicht in der Konfiguration: Ethos ruft
        -- paint() auch fuer die verkleinerte Vorschau unter "Bildschirm
        -- Konfig" auf, und von innen ist nicht zu erkennen, welche der
        -- beiden Groessen die echte ist. Auf dem Display selbst schon.
        local _, th = lcd.getTextSize("A")
        local line     = label .. tr("noBitmap")
        if widget.fileState == "missing" then
            line = tr("fileMissing") .. " " .. widget.id .. ".lua"
        end
        lcd.drawText(w / 2, h / 2 - th, line, CENTERED)
        lcd.drawText(w / 2, h / 2, string.format("%d x %d px", w, h), CENTERED)
    end
end

-- initWidget()
-- Registriert das Widget im Ethos-System
local function initWidget()
    system.registerWidget({
        key       = "BmpPro",
        name      = tr("widgetName"),
        create    = create,
        init      = init,
        configure = configure,
        paint     = paint,
        wakeup    = wakeup,
        read      = read,
        write     = write,
        title     = false,
    })
end

return { init = initWidget }