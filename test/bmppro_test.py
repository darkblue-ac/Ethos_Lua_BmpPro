"""Aufruf: pip install lupa; python3 test/bmppro_test.py
Mock-Test fuer main.lua mit echtem Lua 5.4 (lupa).
- storage als positionsbasierte Liste, Geschriebenes erst nach "Neustart" lesbar
- SD-Karte in einem temporaeren Ordner
- form-Setter und Knoepfe werden mitgeschrieben und lassen sich ausloesen
"""
import os, sys, tempfile
from lupa.lua54 import LuaRuntime

HERE = os.path.dirname(os.path.abspath(__file__))
MAIN = os.path.join(HERE, '..', 'main.lua')
DATA = '/scripts/BmpProModelle/'
fails = 0

def check(cond, msg):
    global fails
    if not cond: fails += 1
    print('ok  ' if cond else 'FAIL', msg)


class Radio:
    """Eine Funke mit SD-Karte. saved = Widget-Speicher des Modells."""
    def __init__(self, folder=True):
        self.root = tempfile.mkdtemp()
        os.makedirs(self.root + '/scripts')
        if folder: os.makedirs(self.root + DATA)
        self.name, self.path = 'Actros', 'USER:/models/actros.bin'
        self.values, self.gone, self.fm = {}, set(), 0
        self.readonly = self.sandbox = False
        self.cut = None           # nach so vielen Zeichen bricht das Schreiben ab

    def files(self):
        d = self.root + DATA
        return sorted(os.listdir(d)) if os.path.isdir(d) else []

    def text(self, f): return open(self.root + DATA + f, encoding='utf-8').read()

    def boot(self, saved=None):
        return Widget(self, saved)


class Widget:
    def __init__(self, radio, saved):
        self.r, self.saved, self.pos, self.out, self.dirty = radio, list(saved or []), 0, None, 0
        self.fields, self.texts, self.drawn = [], [], []
        self.lua = lua = LuaRuntime(unpack_returned_tuples=True)
        g = lua.globals()
        for n in ('TEXT_LEFT', 'CENTERED', 'FONT_STD', 'CATEGORY_FLIGHT_VALUE', 'CURRENT_FLIGHT_MODE'): g[n] = n
        g._root = radio.root
        g._readonly = lambda: radio.readonly
        g._cut = lambda: radio.cut
        g._sandboxOk = not radio.sandbox
        lua.execute('''
            local open, load = io.open, loadfile
            io.open = function(p, m)
                if m == "w" and _readonly() then return nil, "read only" end
                local f, e = open(_root .. p, m)
                if f and m == "w" and _cut() then
                    return { write = function(_, t) f:write(t:sub(1, _cut())); return nil, "power" end,
                             close = function() f:close() end }
                end
                return f, e
            end
            loadfile = function(p, m, env)
                if m and not _sandboxOk then error("one argument expected") end
                if m then return load(_root .. p, m, env) end
                return load(_root .. p)
            end
            os.mkdir = function(p) if not _readonly() then os.execute("mkdir -p '" .. _root .. p .. "'") end end
        ''')
        T = lua.table
        lcd = T(); g.lcd = lcd
        lcd.loadMask = lambda p: None
        lcd.loadBitmap = lambda p: T(path=p)
        lcd.drawBitmap = lambda x, y, b, w, h: self.drawn.append(b.path)
        lcd.drawText = lambda x, y, t, f=None: self.texts.append(t)
        lcd.getWindowSize = lambda: (320, 240)
        lcd.getTextSize = lambda t: (10, 16)
        lcd.RGB = lambda *a: 0
        for n in ('color', 'font', 'drawFilledRectangle', 'invalidate'): lcd[n] = lambda *a: None

        def write(k, v):
            assert v is not None, 'nil geschrieben'
            self.out.append(v)
        def read(k):
            v = self.saved[self.pos] if self.pos < len(self.saved) else None
            self.pos += 1
            return v
        g.storage = T(write=write, read=read)

        def dirty(): self.dirty += 1
        g.model = T(name=lambda: radio.name, path=lambda: radio.path, dirty=dirty)

        def source(spec):
            c, m, o = spec['category'], spec['member'], spec['options']
            if c == 'CATEGORY_FLIGHT_VALUE':
                return T(value=lambda s: radio.fm, stringValue=lambda s: 'Phase%d' % radio.fm)
            if (c, m) in radio.gone: return None
            return self.switch(c, m, o or 0)
        self.d = None
        def register(d): self.d = d
        g.system = T(getLocale=lambda: 'de', getSource=source, registerWidget=register)

        form = T(); g.form = form
        line = lambda label=None, *a: T(label=label)
        form.addLine = line
        form.clear = lambda: self.fields.clear()
        form.getFieldSlots = lambda l, w: None
        form.openDialog = lambda d: [b for b in d.buttons.values()][-1].action()
        panel = lambda t: T(open=lambda s, v: None, addLine=lambda s, l: T(label=l))
        form.addExpansionPanel = panel
        def add(kind, get=None, set=None):
            def fn(l, slot, *a):
                if kind == 'button': self.fields.append((kind, a[0].text, a[0].press))
                elif kind == 'static': self.fields.append((kind, l.label, a[0]))
                else: self.fields.append((kind, l.label.strip(), a[-1]))
            return fn
        for n, k in (('addBitmapField', 'bmp'), ('addBooleanField', 'bool'), ('addSwitchField', 'switch'),
                     ('addButton', 'button'), ('addStaticText', 'static')): form[n] = add(k)

        lua.execute(open(MAIN, encoding='utf-8').read()).init()
        self.w = self.d.create()
        self.d.init(self.w)
        if saved is not None:
            assert self.d.read(self.w) is True

    def switch(self, c, m, o=0):
        return self.lua.table(category=lambda s: c, member=lambda s: m, options=lambda s: o,
                              value=lambda s: self.r.values.get((c, m, o), -100))

    def wake(self): self.d.wakeup(self.w); return self

    def shown(self):
        self.wake(); self.drawn.clear(); self.texts.clear(); self.d.paint(self.w)
        return self.drawn[-1].split('/')[-1] if self.drawn else None

    def config(self): self.fields.clear(); self.d.configure(self.w)

    def use(self, kind, label, *val, nth=0):
        """Setter bzw. Knopf ausloesen"""
        return [f for f in self.fields if f[0] == kind and f[1] == label][nth][2](*val)

    def info(self, label): return [f[2] for f in self.fields if f[0] == 'static' and f[1] == label][0]

    def rules(self):
        return [(r.image, r.allPhases, sorted(r.phasesSet.keys()), r.activationSwitch is not None, r.switchText)
                for r in self.w.rules.values()]

    def save(self):
        self.out = []
        assert self.d.write(self.w) is True
        return self.out


RULES = [('kran.bmp', False, [1, 2], True, None), ('foto.png', True, [], True, None), ('a.b.bmp', True, [], False, None)]

def setup(r):
    """Richtet RULES ueber die Konfiguration ein"""
    w = r.boot([]).wake()
    r.fm = 1; w.wake(); r.fm = 2; w.wake(); r.fm = 0; w.wake()
    w.config(); w.use('bmp', 'Standard-Bild', 'lkw.bmp')
    for i, (img, *_) in enumerate(RULES):
        w.use('button', '+ Regel hinzufügen'); w.use('button', '+'); w.use('bmp', 'Bild', img, nth=i)
    w.use('switch', 'Aktiviert durch', w.switch(10, 24, 1), nth=0)
    w.use('switch', 'Aktiviert durch', w.switch(13, 4), nth=1)
    w.use('bool', 'Alle Flugphasen', False, nth=0)
    w.use('bool', 'Phase1', True); w.use('bool', 'Phase2', True)
    return w

print('--- Speichern und Laden')
r = Radio(); w = setup(r)
check(r.files() == ['Actros.bak.lua', 'Actros.lua'], 'Datei und Sicherheitskopie angelegt')
new = w.save()
check(new == ['Actros'], 'Widget-Speicher enthaelt nur den Verweis')
print(r.text('Actros.lua'))
for sandbox in (False, True):
    r.sandbox = sandbox
    w = r.boot(new).wake()
    check(w.rules() == RULES and w.w.fallbackImage == 'lkw.bmp', 'Neustart: alle Werte gleich' + (' (loadfile nur mit Pfad)' if sandbox else ''))
    check(w.dirty == 0 and w.save() == new, 'Neustart: nichts neu geschrieben')
check(w.shown() == 'a.b.bmp', 'Regel ohne Bedingung greift')
r.fm = 2; r.values[(10, 24, 1)] = 100
check(w.shown() == 'kran.bmp', 'Regel mit Phase und invertiertem Schalter greift')

print('--- Modellkopie')
r = Radio(); a = setup(r); ref = a.save(); orig = r.text('Actros.lua')
r.name, r.path = 'Actros 2 Übung', 'USER:/models/actros1.bin'
b = r.boot(ref).wake()
check(b.save() == ['Actros_2_Uebung'] and b.dirty == 1, 'anderer Name: eigene Datei')
b.config(); b.use('bmp', 'Standard-Bild', 'neu.bmp')
check(r.text('Actros.lua') == orig and 'neu.bmp' in r.text('Actros_2_Uebung.lua'), 'Aenderung in der Kopie laesst das Original unberuehrt')
r.name, r.path = 'Actros', 'USER:/models/actros2.bin'
check(r.boot(ref).wake().save() == ['Actros_2'], 'gleicher Name, andere Modelldatei: eigene Datei')
r.path = 'SDCARD:/models/actros.bin'
check(r.boot(ref).wake().save() == ref, 'anderes Laufwerk davor: keine neue Datei')
r.path = None
check(r.boot(ref).wake().save() == ref, 'model.path() liefert nichts: keine neue Datei')

print('--- Neues Widget und Konfiguration')
r = Radio(); w = r.boot()
check(w.save() == [], 'frisch angelegt: write() schreibt nichts')
w = r.boot([]).wake()
check(r.files() == [] and w.dirty == 0, 'leeres Widget legt keine Datei an')
w.config()
long = 'ein_sehr_langer_dateiname_fuer_ein_bild_%02d.bmp'
for i in range(20):
    w.use('button', '+ Regel hinzufügen')
    w.use('button', '+', nth=0)
    w.use('bmp', 'Bild', long % i, nth=i)
check(not [f for f in w.fields if f[1] == '+ Regel hinzufügen'], 'nach 20 Regeln ist Schluss')
w.use('bool', 'Alle Flugphasen', False, nth=19)
w.use('bool', 'Phase0', True)
w.use('switch', 'Aktiviert durch', w.switch(10, 3), nth=19)
check(w.dirty == 1, 'Modell nur einmal vorgemerkt (neuer Verweis)')
check(w.info('Einstellungen') == 'Actros.lua', 'Dateiname steht in der Konfiguration')
v = r.boot(w.save()).wake()
check([x[0] for x in v.rules()] == [long % i for i in range(20)], '20 Regeln mit langen Namen ueberstehen den Neustart')
check(v.rules()[19][1:] == (False, [0], True, None), 'Phase und Schalter der letzten Regel auch')
v.config(); v.use('button', 'v', nth=0); v.use('button', 'X', nth=5)
x = [q[0] for q in r.boot(v.save()).wake().rules()]
check(x[:2] == [long % 1, long % 0] and len(x) == 19 and long % 5 not in x, 'Verschieben und Loeschen gespeichert')
second = r.boot([]); second.config(); second.use('bmp', 'Standard-Bild', 'b.bmp')
check(second.save() == ['Actros_2'], 'zweites Widget im selben Modell: eigene Datei')

print('--- Schalter, den es nicht mehr gibt')
r = Radio(); ref = setup(r).save(); r.gone.add((13, 4))
w = r.boot(ref).wake()
r.values[(10, 24, 1)] = -100; w.w.rules[3].image = ''
check(w.shown() == 'lkw.bmp', 'Regel bleibt gesperrt')
w.config(); w.use('bmp', 'Standard-Bild', 'x.bmp')
check(w.rules()[1][4] == '13.4' and '"13.4"' in r.text('Actros.lua'), 'bleibt beim Speichern erhalten')

print('--- Fehlerfaelle')
r = Radio(folder=False)
check(setup(r).save() == ['Actros'], 'Ordner fehlt: wird angelegt')
r = Radio(); ref = setup(r).save(); d = r.root + DATA
open(d + 'Actros.lua', 'w').write('return { v = 1, rul')
check(r.boot(ref).wake().rules() == RULES, 'Datei beschaedigt: Sicherheitskopie gilt')
os.remove(d + 'Actros.lua'); os.remove(d + 'Actros.bak.lua')
w = r.boot(ref)
check(w.shown() is None and w.texts[0] == 'Datei fehlt: Actros.lua', 'Datei fehlt: Widget nennt sie')
check(w.save() == ref and r.files() == [], 'Verweis bleibt, Datei kann nachkopiert werden')
open(d + 'Actros.lua', 'w').write('kaputt')
w = r.boot(ref).wake(); w.config(); w.use('bmp', 'Standard-Bild', 'x.bmp')
check(w.save() == ['Actros_2'] and r.text('Actros.lua') == 'kaputt', 'unlesbare Datei wird nicht ueberschrieben')
open(d + 'Actros.lua', 'w').write('return { fallback = 5, rules = { 3, { image = {}, phases = "x", switch = 1 }, { image = "ok.bmp", phases = { "a", 99, 1 } } } }')
w = r.boot(ref); w.config()
check(w.shown() == 'ok.bmp', 'falsche Typen in der Datei: kein Absturz')

r = Radio(); r.readonly = True; w = r.boot([]).wake(); w.config(); w.use('bmp', 'Standard-Bild', 'x.bmp')
check(w.save() == [''] and w.dirty == 0 and w.shown() == 'x.bmp', 'Karte nicht beschreibbar: kein Verweis, Anzeige laeuft weiter')
w.config()
check(w.info('Einstellungen').startswith('!'), 'und die Konfiguration zeigt es an')
r.readonly = False; w.use('bmp', 'Standard-Bild', 'y.bmp'); w.config()
check(w.save() == ['Actros'] and w.info('Einstellungen') == 'Actros.lua', 'naechste Aenderung legt die Datei an')
r.readonly = True; r.name = 'Kopie'
check(r.boot(['Actros']).wake().save() == ['Actros'], 'Kopie ohne Schreibrecht: behaelt den Verweis')
w = Radio().boot(['8;3;lkw', 'x']); w.config()
check(w.rules() == [] and w.info('Einstellungen') == '(noch keine Datei)', 'ungueltiger Verweis: leeres Widget')

r = Radio(); ref = setup(r).save()
r.cut = 40; w = r.boot(ref).wake(); w.config(); w.use('bmp', 'Standard-Bild', 'z.bmp'); r.cut = None
check(r.boot(ref).wake().rules() == RULES, 'Abbruch mitten im Schreiben: alter Stand bleibt lesbar')

print('\n%d Fehler' % fails)
sys.exit(1 if fails else 0)
