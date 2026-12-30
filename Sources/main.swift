// PRISMA — Deriva de Neón
// Juego arcade roguelite original para macOS (SpriteKit + AVFoundation, sin assets externos).

import Cocoa
import SpriteKit
import AVFoundation

// MARK: - Utilidades

extension CGPoint {
    static func + (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: CGPoint, b: CGPoint) -> CGPoint { CGPoint(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: CGPoint, s: CGFloat) -> CGPoint { CGPoint(x: a.x * s, y: a.y * s) }
    static func += (a: inout CGPoint, b: CGPoint) { a = a + b }
    var len: CGFloat { sqrt(x * x + y * y) }
    var norm: CGPoint { let l = len; return l > 0.0001 ? CGPoint(x: x / l, y: y / l) : .zero }
    func dist2(_ o: CGPoint) -> CGFloat { let dx = x - o.x, dy = y - o.y; return dx * dx + dy * dy }
    static func polar(_ a: CGFloat, _ r: CGFloat = 1) -> CGPoint { CGPoint(x: cos(a) * r, y: sin(a) * r) }
}

func rnd(_ a: CGFloat, _ b: CGFloat) -> CGFloat { CGFloat.random(in: a...b) }
func chance(_ p: CGFloat) -> Bool { CGFloat.random(in: 0...1) < p }

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
                  green: CGFloat((hex >> 8) & 0xff) / 255,
                  blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
    }
}

enum C {
    static let bg = NSColor(hex: 0x07040f)
    static let cyan = NSColor(hex: 0x3ef2ff)
    static let pink = NSColor(hex: 0xff3d8b)
    static let yellow = NSColor(hex: 0xffe14a)
    static let purple = NSColor(hex: 0xa45bff)
    static let green = NSColor(hex: 0x4dff9a)
    static let orange = NSColor(hex: 0xff8a3d)
    static let red = NSColor(hex: 0xff2e4d)
    static let gold = NSColor(hex: 0xffc94a)
    static let blue = NSColor(hex: 0x5b8cff)
    static let grid = NSColor(hex: 0x2a1d5c)
    static let dim = NSColor(hex: 0xb9b0d9)
}

// MARK: - Guardado

enum Save {
    static var d: UserDefaults { UserDefaults.standard }
    static var best: Int { get { d.integer(forKey: "best") } set { d.set(newValue, forKey: "best") } }
    static var bestTime: Int { get { d.integer(forKey: "bestTime") } set { d.set(newValue, forKey: "bestTime") } }
    static var shards: Int { get { d.integer(forKey: "shards") } set { d.set(newValue, forKey: "shards") } }
    static var runs: Int { get { d.integer(forKey: "runs") } set { d.set(newValue, forKey: "runs") } }
    static var music: Bool {
        get { d.object(forKey: "music") as? Bool ?? true }
        set { d.set(newValue, forKey: "music") }
    }
    static func lvl(_ k: String) -> Int { d.integer(forKey: "meta_" + k) }
    static func setLvl(_ k: String, _ v: Int) { d.set(v, forKey: "meta_" + k) }
}

// MARK: - Sonido sintetizado

final class Sound {
    static let shared = Sound()
    let engine = AVAudioEngine()
    let format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    var players: [AVAudioPlayerNode] = []
    var idx = 0
    var buffers: [String: AVAudioPCMBuffer] = [:]
    var last: [String: CFTimeInterval] = [:]
    let music = AVAudioPlayerNode()
    var ok = false

    init() {
        for _ in 0..<20 {
            let p = AVAudioPlayerNode()
            engine.attach(p)
            engine.connect(p, to: engine.mainMixerNode, format: format)
            players.append(p)
        }
        engine.attach(music)
        engine.connect(music, to: engine.mainMixerNode, format: format)
        buildSounds()
        do {
            try engine.start()
            ok = true
            players.forEach { $0.play() }
            music.scheduleBuffer(buildMusic(), at: nil, options: .loops, completionHandler: nil)
            music.volume = Save.music ? 0.55 : 0
            music.play()
        } catch { ok = false }
    }

    func toggleMusic() {
        Save.music.toggle()
        music.volume = Save.music ? 0.55 : 0
    }

    func play(_ name: String, vol: Float = 1, gap: CFTimeInterval = 0.025) {
        guard ok, let b = buffers[name] else { return }
        let now = CACurrentMediaTime()
        if let l = last[name], now - l < gap { return }
        last[name] = now
        let p = players[idx]
        idx = (idx + 1) % players.count
        p.volume = vol
        p.scheduleBuffer(b, at: nil, options: .interrupts, completionHandler: nil)
        if !p.isPlaying { p.play() }
    }

    func synth(_ dur: Double, _ vol: Double, _ f: (Double) -> (Double, Int, Double)) -> AVAudioPCMBuffer {
        let sr = 44100.0
        let n = Int(dur * sr)
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n))!
        b.frameLength = AVAudioFrameCount(n)
        let out = b.floatChannelData![0]
        var phase = 0.0
        var lp = 0.0
        for i in 0..<n {
            let p = Double(i) / Double(n)
            let (freq, wave, noise) = f(p)
            phase += freq / sr
            let x = phase - floor(phase)
            var s: Double
            switch wave {
            case 1: s = x < 0.5 ? 0.6 : -0.6
            case 2: s = (2 * x - 1) * 0.7
            case 3: s = 4 * abs(x - 0.5) - 1
            default: s = sin(2 * .pi * x)
            }
            if noise > 0 {
                lp = lp * 0.55 + Double.random(in: -1...1) * 0.45
                s = s * (1 - noise) + lp * noise * 1.5
            }
            let t = Double(i) / sr
            let env = min(1, t / 0.004) * pow(1 - p, 2)
            out[i] = Float(s * env * vol)
        }
        return b
    }

    func buildSounds() {
        buffers["shoot"] = synth(0.06, 0.16) { p in (950 - 450 * p, 1, 0) }
        buffers["hit"] = synth(0.05, 0.22) { p in (320 - 120 * p, 3, 0.7) }
        buffers["kill"] = synth(0.14, 0.28) { p in (560 - 400 * p, 1, 0.25) }
        buffers["pick"] = synth(0.06, 0.13) { p in (1300 + 900 * p, 0, 0) }
        buffers["level"] = synth(0.55, 0.3) { p in ([523.25, 659.25, 783.99, 1046.5][min(3, Int(p * 4))], 1, 0) }
        buffers["hurt"] = synth(0.32, 0.45) { p in (190 - 130 * p, 2, 0.35) }
        buffers["dash"] = synth(0.18, 0.3) { p in (200 + 700 * p, 0, 0.85) }
        buffers["boom"] = synth(0.38, 0.5) { p in (95 - 55 * p, 0, 0.75) }
        buffers["nova"] = synth(0.5, 0.45) { p in (70 + 50 * p, 3, 0.5) }
        buffers["boss"] = synth(1.4, 0.5) { p in (55 + 22 * sin(p * 40), 2, 0.2) }
        buffers["buy"] = synth(0.28, 0.25) { p in (p < 0.5 ? 880 : 1320, 1, 0) }
        buffers["click"] = synth(0.04, 0.18) { _ in (1000, 0, 0) }
        buffers["power"] = synth(0.45, 0.3) { p in (400 + 1300 * p, 1, 0) }
        buffers["deny"] = synth(0.18, 0.25) { p in (180, 1, 0) }
        buffers["record"] = synth(0.8, 0.3) { p in ([659.25, 783.99, 987.77, 1318.5, 1318.5][min(4, Int(p * 5))], 1, 0) }
    }

    func buildMusic() -> AVAudioPCMBuffer {
        let sr = 44100.0, bpm = 124.0
        let beat = 60.0 / bpm
        let bars = 8
        let n = Int(beat * 4 * Double(bars) * sr)
        var data = [Double](repeating: 0, count: n)
        let roots: [Double] = [110, 87.31, 130.81, 98, 110, 87.31, 73.42, 98]
        let chords: [[Double]] = [[220, 261.63, 329.63], [174.61, 220, 261.63], [261.63, 329.63, 392],
                                  [196, 246.94, 293.66], [220, 261.63, 329.63], [174.61, 220, 261.63],
                                  [146.83, 174.61, 220], [196, 246.94, 293.66]]
        func add(_ start: Double, _ len: Double, _ freq: Double, _ vol: Double, _ wave: Int, _ decay: Double) {
            let s0 = Int(start * sr)
            let cnt = Int(len * sr)
            for k in 0..<cnt {
                let idx = s0 + k
                if idx >= n { break }
                let t = Double(k) / sr
                let x = (t * freq).truncatingRemainder(dividingBy: 1)
                var s: Double
                switch wave {
                case 1: s = x < 0.5 ? 1 : -1
                case 3: s = 4 * abs(x - 0.5) - 1
                default: s = sin(2 * .pi * x)
                }
                let env = min(1, t / 0.004) * exp(-t * decay)
                data[idx] += s * env * vol
            }
        }
        let pattern = [0, 1, 2, 1, 0, 2, 1, 2, 0, 1, 2, 1, 2, 1, 0, 1]
        for bar in 0..<bars {
            let b0 = Double(bar) * beat * 4
            for e in 0..<8 {
                let f = roots[bar] * (e % 4 == 3 ? 2 : 1)
                add(b0 + Double(e) * beat / 2, beat / 2, f, 0.34, 3, 5)
            }
            let ch = chords[bar]
            for s in 0..<16 {
                let f = ch[pattern[s]] * (s % 8 >= 4 ? 4 : 2)
                add(b0 + Double(s) * beat / 4, beat / 4, f, 0.11, 3, 13)
                add(b0 + Double(s) * beat / 4, beat / 4, f, 0.025, 1, 18)
            }
            // pad suave
            for f in ch { add(b0, beat * 4, f, 0.035, 0, 0.6) }
            // bombo
            for q in 0..<4 {
                let s0 = Int((b0 + Double(q) * beat) * sr)
                var ph = 0.0
                for k in 0..<Int(0.2 * sr) where s0 + k < n {
                    let t = Double(k) / sr
                    ph += (48 + 100 * exp(-t * 32)) / sr
                    data[s0 + k] += sin(2 * .pi * ph) * exp(-t * 16) * 0.6
                }
            }
            // charles en contratiempo
            for q in 0..<8 where q % 2 == 1 {
                let s0 = Int((b0 + Double(q) * beat / 2) * sr)
                var prev = 0.0
                for k in 0..<Int(0.05 * sr) where s0 + k < n {
                    let t = Double(k) / sr
                    let r = Double.random(in: -1...1)
                    data[s0 + k] += (r - prev) * exp(-t * 70) * 0.09
                    prev = r
                }
            }
        }
        let peak = data.map { abs($0) }.max() ?? 1
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n))!
        b.frameLength = AVAudioFrameCount(n)
        let out = b.floatChannelData![0]
        for i in 0..<n { out[i] = Float(data[i] / peak * 0.42) }
        return b
    }
}

// MARK: - Entidades

enum EKind: String { case chaser, runner, splitter, mini, tank, shooter, boss }
enum GState { case menu, shop, playing, levelUp, paused, dying, over }

final class Enemy {
    let kind: EKind
    let node: SKSpriteNode
    var pos: CGPoint
    var vel = CGPoint.zero
    var hp: CGFloat = 1, maxHp: CGFloat = 1
    var speed: CGFloat = 100, radius: CGFloat = 14
    var score = 10, xp = 1
    var t1: CGFloat = 1.5, t2: CGFloat = 1, t3: CGFloat = 4
    var flash: CGFloat = 0
    var orbCD: CGFloat = 0
    var dead = false
    var phase = CGFloat.random(in: 0...6.28)
    init(kind: EKind, node: SKSpriteNode, pos: CGPoint) { self.kind = kind; self.node = node; self.pos = pos }
}

final class Bullet {
    let node: SKSpriteNode
    var pos: CGPoint, vel: CGPoint
    var dmg: CGFloat, crit: Bool, pierce: Int
    var hit = Set<ObjectIdentifier>()
    var dead = false
    init(node: SKSpriteNode, pos: CGPoint, vel: CGPoint, dmg: CGFloat, crit: Bool, pierce: Int) {
        self.node = node; self.pos = pos; self.vel = vel; self.dmg = dmg; self.crit = crit; self.pierce = pierce
    }
}

final class EBullet {
    let node: SKSpriteNode
    var pos: CGPoint, vel: CGPoint
    var dead = false
    init(node: SKSpriteNode, pos: CGPoint, vel: CGPoint) { self.node = node; self.pos = pos; self.vel = vel }
}

final class Gem {
    let node: SKSpriteNode
    var pos: CGPoint, vel: CGPoint
    let value: Int, kind: Int   // kind 0 xp · 1 imán · 2 vida · 3 bomba
    var pulled = false
    var life: CGFloat = 16
    var dead = false
    init(node: SKSpriteNode, pos: CGPoint, vel: CGPoint, value: Int, kind: Int) {
        self.node = node; self.pos = pos; self.vel = vel; self.value = value; self.kind = kind
    }
}

final class Mine {
    let node: SKSpriteNode
    let pos: CGPoint
    var t: CGFloat = 0.42
    init(node: SKSpriteNode, pos: CGPoint) { self.node = node; self.pos = pos }
}

final class Particle {
    let node: SKSpriteNode
    var vel = CGPoint.zero
    var life: CGFloat = 0, maxLife: CGFloat = 1, size: CGFloat = 1
    var alive = false
    init(node: SKSpriteNode) { self.node = node }
}

struct Stats {
    var fireInterval: CGFloat = 0.42
    var damage: CGFloat = 1
    var projectiles = 1
    var pierce = 0
    var speed: CGFloat = 255
    var magnet: CGFloat = 95
    var orbitals = 0
    var echoR: CGFloat = 70
    var echoDmg: CGFloat = 1.4
    var dashCD: CGFloat = 1.5
    var crit: CGFloat = 0.05
    var nova = 0
    var bulletSpeed: CGFloat = 740
}

struct Upgrade {
    let id: String, name: String, icon: String, desc: String
    let max: Int
    let color: NSColor
    let apply: (GameScene) -> Void
}

struct Meta {
    let key: String, name: String, desc: String
    let max: Int, base: Int
    func cost(_ lv: Int) -> Int { base * (lv + 1) + lv * lv * 25 }
}

let METAS: [Meta] = [
    Meta(key: "hp", name: "Núcleo reforzado", desc: "+1 vida inicial", max: 3, base: 60),
    Meta(key: "dmg", name: "Cañón afilado", desc: "+20% daño base", max: 5, base: 40),
    Meta(key: "spd", name: "Propulsores", desc: "+6% velocidad", max: 5, base: 35),
    Meta(key: "mag", name: "Imán cuántico", desc: "+20% radio de atracción", max: 4, base: 30),
    Meta(key: "reroll", name: "Recalcular", desc: "+1 cambio de cartas por partida", max: 3, base: 80),
    Meta(key: "epic", name: "Fortuna", desc: "+6% probabilidad de cartas épicas", max: 4, base: 70),
    Meta(key: "gain", name: "Codicia", desc: "+15% fragmentos por partida", max: 5, base: 50),
]

// MARK: - Escena

final class GameScene: SKScene {
    let W: CGFloat = 1280, H: CGFloat = 800
    var halfW: CGFloat { W / 2 }
    var halfH: CGFloat { H / 2 }

    let world = SKNode()
    let hud = SKNode()
    let overlay = SKNode()
    var T: [String: SKTexture] = [:]
    var TW: [String: SKTexture] = [:]

    var state: GState = .menu
    var keys = Set<UInt16>()
    var lastTime: TimeInterval = 0
    var stateClock: CGFloat = 0

    // partida
    var player = SKSpriteNode()
    var pPos = CGPoint.zero, pVel = CGPoint.zero, facing = CGPoint(x: 1, y: 0)
    var hp = 5, maxHp = 5
    var invuln: CGFloat = 0
    var dashT: CGFloat = 0, dashCD: CGFloat = 0, dashMineT: CGFloat = 0
    var dashDir = CGPoint.zero
    var dashHit = Set<ObjectIdentifier>()
    var fireT: CGFloat = 0, novaT: CGFloat = 4
    var orbAngle: CGFloat = 0
    var orbNodes: [SKSpriteNode] = []
    var enemies: [Enemy] = []
    var bullets: [Bullet] = []
    var ebullets: [EBullet] = []
    var gems: [Gem] = []
    var mines: [Mine] = []
    var particles: [Particle] = []
    var pIndex = 0
    var floaterCount = 0
    var elapsed: CGFloat = 0
    var spawnT: CGFloat = 0.5, surgeT: CGFloat = 30, nextBoss: CGFloat = 120
    var bossCount = 0, bossKills = 0
    var boss: Enemy?
    var xp = 0, level = 1, xpNext = 6, pendingLevels = 0
    var score = 0, kills = 0
    var combo = 0, bestCombo = 0, comboT: CGFloat = 0, comboMilestone = 0
    var shake: CGFloat = 0, slowT: CGFloat = 0
    var rerolls = 0
    var epicChance: CGFloat = 0.12
    var upLevels: [String: Int] = [:]
    var st = Stats()
    var cards: [(Upgrade, Bool)] = []
    var deathT: CGFloat = 0
    var recordAnnounced = false
    var lastShards = 0, newRecord = false

    // HUD
    var scoreLabel = SKLabelNode(), timeLabel = SKLabelNode(), heartLabel = SKLabelNode()
    var levelLabel = SKLabelNode(), comboLabel = SKLabelNode(), multLabel = SKLabelNode()
    var xpFill = SKSpriteNode(), dashFill = SKSpriteNode()
    var bossBar = SKNode(), bossFill = SKSpriteNode(), bossName = SKLabelNode()
    var redFlash = SKSpriteNode()
    var bannerLabel = SKLabelNode()
    var lastCombo = -1

    lazy var upgrades: [Upgrade] = [
        Upgrade(id: "cad", name: "Cadencia", icon: "⟫", desc: "Disparás un 18% más rápido.", max: 6, color: C.cyan) { $0.st.fireInterval *= 0.82 },
        Upgrade(id: "dmg", name: "Potencia", icon: "✦", desc: "+1 de daño en cada proyectil.", max: 6, color: C.pink) { $0.st.damage += 1 },
        Upgrade(id: "multi", name: "Prisma", icon: "⁂", desc: "+1 proyectil en abanico.", max: 5, color: C.purple) { $0.st.projectiles += 1 },
        Upgrade(id: "pierce", name: "Perforación", icon: "➶", desc: "Los proyectiles atraviesan +1 enemigo.", max: 4, color: C.orange) { $0.st.pierce += 1 },
        Upgrade(id: "speed", name: "Propulsión", icon: "»", desc: "+12% velocidad de movimiento.", max: 5, color: C.green) { $0.st.speed *= 1.12 },
        Upgrade(id: "magnet", name: "Gravedad", icon: "◎", desc: "+40% radio de atracción de cristales.", max: 4, color: C.blue) { $0.st.magnet *= 1.4 },
        Upgrade(id: "hp", name: "Núcleo", icon: "♥", desc: "+1 vida máxima y te cura 1.", max: 5, color: C.red) { s in s.maxHp += 1; s.hp = min(s.maxHp, s.hp + 1) },
        Upgrade(id: "orb", name: "Satélites", icon: "✧", desc: "+1 cuchilla orbital que corta enemigos y bloquea balas.", max: 5, color: C.yellow) { s in s.st.orbitals += 1; s.syncOrbitals() },
        Upgrade(id: "echo", name: "Eco", icon: "◈", desc: "Las explosiones de tu dash: +30% área y +1 daño.", max: 5, color: C.pink) { s in s.st.echoR *= 1.3; s.st.echoDmg += 1 },
        Upgrade(id: "dash", name: "Fase", icon: "⚡", desc: "El dash recarga un 18% más rápido.", max: 4, color: C.cyan) { $0.st.dashCD *= 0.82 },
        Upgrade(id: "crit", name: "Filo", icon: "✷", desc: "+10% de probabilidad de crítico (×3).", max: 4, color: C.gold) { $0.st.crit += 0.10 },
        Upgrade(id: "nova", name: "Supernova", icon: "☼", desc: "Liberás una onda expansiva periódica. Mejora su fuerza y frecuencia.", max: 5, color: C.orange) { $0.st.nova += 1 },
        Upgrade(id: "heal", name: "Reparación", icon: "✚", desc: "Recuperás 2 vidas.", max: 999, color: C.green) { s in s.hp = min(s.maxHp, s.hp + 2) },
    ]

    // MARK: Setup

    override func didMove(to view: SKView) {
        backgroundColor = C.bg
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        buildTextures(view)
        addChild(world)
        hud.zPosition = 100
        overlay.zPosition = 200
        addChild(hud)
        addChild(overlay)

        let grid = SKSpriteNode(texture: T["grid"])
        grid.zPosition = -10
        grid.alpha = 0.8
        world.addChild(grid)
        let border = SKShapeNode(rectOf: CGSize(width: W - 6, height: H - 6), cornerRadius: 8)
        border.strokeColor = C.purple.withAlphaComponent(0.45)
        border.lineWidth = 2
        border.glowWidth = 6
        border.zPosition = -9
        world.addChild(border)

        for _ in 0..<1400 {
            let n = SKSpriteNode(texture: T["dot"])
            n.colorBlendFactor = 1
            n.blendMode = .add
            n.isHidden = true
            n.zPosition = 5
            world.addChild(n)
            particles.append(Particle(node: n))
        }

        player = SKSpriteNode(texture: T["player"])
        player.zPosition = 6
        player.isHidden = true
        world.addChild(player)

        buildHUD()
        hud.isHidden = true
        showMenu()

        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.keys.removeAll()
            if self.state == .playing { self.pauseGame() }
        }
    }

    func poly(_ n: Int, _ r: CGFloat, rot: CGFloat = 0) -> CGPath {
        let p = CGMutablePath()
        for i in 0..<n {
            let a = rot + CGFloat(i) / CGFloat(n) * 2 * .pi
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    func star(_ n: Int, _ r1: CGFloat, _ r2: CGFloat) -> CGPath {
        let p = CGMutablePath()
        for i in 0..<(n * 2) {
            let a = CGFloat(i) / CGFloat(n * 2) * 2 * .pi + .pi / 2
            let r = i % 2 == 0 ? r1 : r2
            let pt = CGPoint(x: cos(a) * r, y: sin(a) * r)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    func circle(_ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2), transform: nil) }

    func cross(_ r: CGFloat) -> CGPath {
        let t = r * 0.38
        let p = CGMutablePath()
        let pts = [(-t, r), (t, r), (t, t), (r, t), (r, -t), (t, -t), (t, -r), (-t, -r), (-t, -t), (-r, -t), (-r, t), (-t, t)]
        for (i, q) in pts.enumerated() {
            let pt = CGPoint(x: q.0, y: q.1)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }

    func buildTextures(_ v: SKView) {
        func mk(_ path: CGPath, _ c: NSColor, fill: CGFloat = 0.22, lw: CGFloat = 3, glow: CGFloat = 5) -> SKTexture {
            let s = SKShapeNode(path: path)
            s.strokeColor = lw > 0 ? c : .clear
            s.fillColor = fill > 0 ? c.withAlphaComponent(fill) : .clear
            s.lineWidth = lw
            s.glowWidth = glow
            s.lineJoin = .round
            return v.texture(from: s)!
        }
        let defs: [(String, CGPath, NSColor, CGFloat)] = [
            ("chaser", poly(3, 17), C.pink, 0.22),
            ("runner", poly(4, 12), C.yellow, 0.3),
            ("splitter", circle(18), C.green, 0.2),
            ("mini", circle(10), C.green, 0.35),
            ("tank", poly(6, 27), C.purple, 0.25),
            ("shooter", poly(4, 18, rot: .pi / 4), C.orange, 0.22),
            ("boss", star(8, 66, 40), C.red, 0.2),
        ]
        for (k, p, c, f) in defs {
            T[k] = mk(p, c, fill: f)
            TW[k] = mk(p, .white, fill: 0.9)
        }
        let pc = SKNode()
        let outer = SKShapeNode(path: circle(16))
        outer.strokeColor = C.cyan; outer.fillColor = C.cyan.withAlphaComponent(0.18); outer.lineWidth = 3; outer.glowWidth = 7
        let inner = SKShapeNode(path: poly(3, 9, rot: .pi / 2))
        inner.strokeColor = .white; inner.fillColor = .white; inner.lineWidth = 1; inner.glowWidth = 2
        pc.addChild(outer); pc.addChild(inner)
        T["player"] = v.texture(from: pc)!
        T["bullet"] = mk(circle(4.5), C.cyan, fill: 1, lw: 1.5, glow: 4)
        T["crit"] = mk(circle(6), C.yellow, fill: 1, lw: 1.5, glow: 6)
        T["ebullet"] = mk(circle(6), C.orange, fill: 0.9, lw: 2, glow: 5)
        T["gem1"] = mk(poly(4, 6), C.cyan, fill: 0.8, lw: 1.5, glow: 3)
        T["gem2"] = mk(poly(4, 8), C.green, fill: 0.8, lw: 1.5, glow: 4)
        T["gem3"] = mk(poly(4, 11), C.gold, fill: 0.8, lw: 2, glow: 5)
        T["p_magnet"] = mk(circle(12), C.blue, fill: 0.45, lw: 3, glow: 6)
        T["p_heart"] = mk(cross(12), C.pink, fill: 0.85, lw: 2, glow: 6)
        T["p_bomb"] = mk(star(6, 14, 6), C.orange, fill: 0.85, lw: 2, glow: 6)
        T["dot"] = mk(circle(4), .white, fill: 1, lw: 0, glow: 0)
        T["ring"] = mk(circle(50), .white, fill: 0, lw: 4, glow: 3)
        T["orb"] = mk(star(4, 13, 4), C.yellow, fill: 0.9, lw: 2, glow: 5)
        T["mine"] = mk(circle(9), C.pink, fill: 0.6, lw: 2, glow: 5)

        let gp = CGMutablePath()
        var x: CGFloat = -halfW
        while x <= halfW { gp.move(to: CGPoint(x: x, y: -halfH)); gp.addLine(to: CGPoint(x: x, y: halfH)); x += 40 }
        var y: CGFloat = -halfH
        while y <= halfH { gp.move(to: CGPoint(x: -halfW, y: y)); gp.addLine(to: CGPoint(x: halfW, y: y)); y += 40 }
        let g = SKShapeNode(path: gp)
        g.strokeColor = C.grid.withAlphaComponent(0.5)
        g.lineWidth = 1
        T["grid"] = v.texture(from: g)!
    }

    func label(_ text: String, _ size: CGFloat, _ color: NSColor = .white, font: String = "AvenirNext-Heavy") -> SKLabelNode {
        let l = SKLabelNode(fontNamed: font)
        l.text = text
        l.fontSize = size
        l.fontColor = color
        l.verticalAlignmentMode = .center
        l.horizontalAlignmentMode = .center
        return l
    }

    func buildHUD() {
        let barBg = SKSpriteNode(color: NSColor(hex: 0x1a1030), size: CGSize(width: W, height: 8))
        barBg.position = CGPoint(x: 0, y: halfH - 4)
        hud.addChild(barBg)
        xpFill = SKSpriteNode(color: C.cyan, size: CGSize(width: W, height: 8))
        xpFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        xpFill.position = CGPoint(x: -halfW, y: halfH - 4)
        xpFill.xScale = 0
        hud.addChild(xpFill)

        scoreLabel = label("0", 34)
        scoreLabel.horizontalAlignmentMode = .left
        scoreLabel.position = CGPoint(x: -halfW + 28, y: halfH - 42)
        hud.addChild(scoreLabel)

        heartLabel = label("", 26, C.pink)
        heartLabel.horizontalAlignmentMode = .left
        heartLabel.position = CGPoint(x: -halfW + 28, y: halfH - 80)
        hud.addChild(heartLabel)

        let dashBg = SKSpriteNode(color: NSColor(hex: 0x1a1030), size: CGSize(width: 120, height: 6))
        dashBg.anchorPoint = CGPoint(x: 0, y: 0.5)
        dashBg.position = CGPoint(x: -halfW + 80, y: halfH - 110)
        hud.addChild(dashBg)
        dashFill = SKSpriteNode(color: C.pink, size: CGSize(width: 120, height: 6))
        dashFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        dashFill.position = dashBg.position
        hud.addChild(dashFill)
        let dl = label("DASH", 14, C.dim, font: "AvenirNext-Bold")
        dl.horizontalAlignmentMode = .left
        dl.position = CGPoint(x: -halfW + 28, y: halfH - 110)
        hud.addChild(dl)

        timeLabel = label("00:00", 30)
        timeLabel.position = CGPoint(x: 0, y: halfH - 42)
        hud.addChild(timeLabel)

        levelLabel = label("NV 1", 22, C.cyan, font: "AvenirNext-Bold")
        levelLabel.horizontalAlignmentMode = .right
        levelLabel.position = CGPoint(x: halfW - 28, y: halfH - 38)
        hud.addChild(levelLabel)

        comboLabel = label("", 30, C.yellow)
        comboLabel.horizontalAlignmentMode = .right
        comboLabel.position = CGPoint(x: halfW - 28, y: halfH - 78)
        hud.addChild(comboLabel)
        multLabel = label("", 20, C.gold, font: "AvenirNext-Bold")
        multLabel.horizontalAlignmentMode = .right
        multLabel.position = CGPoint(x: halfW - 28, y: halfH - 108)
        hud.addChild(multLabel)

        bossBar = SKNode()
        bossBar.position = CGPoint(x: 0, y: halfH - 92)
        let bb = SKSpriteNode(color: NSColor(hex: 0x2a0a18), size: CGSize(width: 520, height: 12))
        bossBar.addChild(bb)
        bossFill = SKSpriteNode(color: C.red, size: CGSize(width: 520, height: 12))
        bossFill.anchorPoint = CGPoint(x: 0, y: 0.5)
        bossFill.position = CGPoint(x: -260, y: 0)
        bossBar.addChild(bossFill)
        bossName = label("", 16, C.red, font: "AvenirNext-Bold")
        bossName.position = CGPoint(x: 0, y: 20)
        bossBar.addChild(bossName)
        bossBar.isHidden = true
        hud.addChild(bossBar)

        bannerLabel = label("", 58, .white)
        bannerLabel.position = CGPoint(x: 0, y: 150)
        bannerLabel.alpha = 0
        hud.addChild(bannerLabel)

        redFlash = SKSpriteNode(color: C.red, size: CGSize(width: W, height: H))
        redFlash.alpha = 0
        redFlash.blendMode = .add
        hud.addChild(redFlash)
    }

    // MARK: Overlays

    func clearOverlay() { overlay.removeAllChildren() }

    func dimmer(_ a: CGFloat = 0.72) {
        let d = SKSpriteNode(color: NSColor.black.withAlphaComponent(a), size: CGSize(width: W, height: H))
        overlay.addChild(d)
    }

    func button(_ text: String, name: String, width: CGFloat = 340, color: NSColor = C.cyan, size: CGFloat = 24) -> SKNode {
        let n = SKNode()
        n.name = name
        let r = SKShapeNode(rectOf: CGSize(width: width, height: 58), cornerRadius: 14)
        r.fillColor = color.withAlphaComponent(0.12)
        r.strokeColor = color
        r.lineWidth = 2.5
        r.glowWidth = 3
        n.addChild(r)
        n.addChild(label(text, size, color))
        return n
    }

    func titleLogo(_ text: String, size: CGFloat, y: CGFloat) {
        let a = label(text, size, C.pink); a.position = CGPoint(x: -4, y: y); a.alpha = 0.85; a.blendMode = .add
        let b = label(text, size, C.cyan); b.position = CGPoint(x: 4, y: y); b.alpha = 0.85; b.blendMode = .add
        let c = label(text, size, .white); c.position = CGPoint(x: 0, y: y)
        overlay.addChild(a); overlay.addChild(b); overlay.addChild(c)
        let jitter = SKAction.repeatForever(SKAction.sequence([
            SKAction.wait(forDuration: 2.2, withRange: 2),
            SKAction.moveBy(x: -5, y: 2, duration: 0.04), SKAction.moveBy(x: 5, y: -2, duration: 0.04),
        ]))
        a.run(jitter)
        let pulse = SKAction.repeatForever(SKAction.sequence([SKAction.scale(to: 1.03, duration: 0.97), SKAction.scale(to: 1, duration: 0.97)]))
        [a, b, c].forEach { $0.run(pulse) }
    }

    func showMenu() {
        state = .menu
        stateClock = 0
        clearOverlay()
        hud.isHidden = true
        player.isHidden = true
        clearWorld()

        for i in 0..<14 {
            let kinds = ["chaser", "runner", "tank", "splitter", "shooter"]
            let s = SKSpriteNode(texture: T[kinds[i % kinds.count]])
            s.position = CGPoint(x: rnd(-halfW, halfW), y: rnd(-halfH, halfH))
            s.alpha = 0.35
            s.blendMode = .add
            s.run(SKAction.repeatForever(SKAction.rotate(byAngle: rnd(-2, 2), duration: 1)))
            let drift = SKAction.repeatForever(SKAction.sequence([
                SKAction.moveBy(x: rnd(-120, 120), y: rnd(-80, 80), duration: Double(rnd(3, 6))),
                SKAction.moveBy(x: rnd(-120, 120), y: rnd(-80, 80), duration: Double(rnd(3, 6))),
            ]))
            s.run(drift)
            overlay.addChild(s)
        }
        titleLogo("PRISMA", size: 150, y: 170)
        let sub = label("D E R I V A   D E   N E Ó N", 24, C.pink, font: "AvenirNext-DemiBold")
        sub.position = CGPoint(x: 0, y: 75)
        overlay.addChild(sub)

        let play = button("JUGAR   ⏎", name: "btn_play", color: C.cyan)
        play.position = CGPoint(x: 0, y: -20)
        overlay.addChild(play)
        play.run(SKAction.repeatForever(SKAction.sequence([SKAction.scale(to: 1.05, duration: 0.6), SKAction.scale(to: 1, duration: 0.6)])))
        let shop = button("TALLER   T", name: "btn_shop", color: C.gold)
        shop.position = CGPoint(x: 0, y: -95)
        overlay.addChild(shop)

        let best = Save.best
        let info = label("RÉCORD  \(best.formatted())   ·   MEJOR TIEMPO  \(fmtTime(CGFloat(Save.bestTime)))   ·   ◆ \(Save.shards) fragmentos", 18, C.dim, font: "AvenirNext-DemiBold")
        info.position = CGPoint(x: 0, y: -170)
        overlay.addChild(info)

        let help = label("WASD / FLECHAS  mover   ·   ESPACIO  dash (deja ECOS que explotan)   ·   ESC  pausa   ·   M  música", 16, C.dim, font: "AvenirNext-Medium")
        help.position = CGPoint(x: 0, y: -300)
        overlay.addChild(help)
        let help2 = label("Disparás solo. Esquivá, juntá cristales, subí de nivel y elegí mejoras. Cada 2 minutos llega un jefe.", 15, C.dim.withAlphaComponent(0.7), font: "AvenirNext-Medium")
        help2.position = CGPoint(x: 0, y: -328)
        overlay.addChild(help2)
        if affordableMeta() {
            let hint = label("¡Tenés fragmentos para mejorar en el TALLER!", 17, C.gold, font: "AvenirNext-Bold")
            hint.position = CGPoint(x: 0, y: -135)
            hint.run(SKAction.repeatForever(SKAction.sequence([SKAction.fadeAlpha(to: 0.4, duration: 0.5), SKAction.fadeAlpha(to: 1, duration: 0.5)])))
            overlay.addChild(hint)
            shop.position = CGPoint(x: 0, y: -90)
            hint.position = CGPoint(x: 0, y: -135)
            info.position = CGPoint(x: 0, y: -185)
        }
    }

    func affordableMeta() -> Bool {
        METAS.contains { m in let lv = Save.lvl(m.key); return lv < m.max && Save.shards >= m.cost(lv) }
    }

    func showShop() {
        state = .shop
        clearOverlay()
        hud.isHidden = true
        player.isHidden = true
        clearWorld()
        titleLogo("TALLER", size: 80, y: 300)
        let sh = label("◆ \(Save.shards) fragmentos", 26, C.gold)
        sh.position = CGPoint(x: 0, y: 232)
        overlay.addChild(sh)
        for (i, m) in METAS.enumerated() {
            let lv = Save.lvl(m.key)
            let y = 160 - CGFloat(i) * 66
            let n = SKNode()
            n.name = "btn_meta_\(i)"
            n.position = CGPoint(x: 0, y: y)
            let maxed = lv >= m.max
            let cost = m.cost(lv)
            let can = !maxed && Save.shards >= cost
            let col = maxed ? C.green : (can ? C.gold : C.dim.withAlphaComponent(0.6))
            let r = SKShapeNode(rectOf: CGSize(width: 860, height: 56), cornerRadius: 12)
            r.fillColor = col.withAlphaComponent(0.08)
            r.strokeColor = col
            r.lineWidth = 2
            n.addChild(r)
            let k = label("\(i + 1)", 20, col)
            k.position = CGPoint(x: -400, y: 0)
            n.addChild(k)
            let nm = label(m.name, 22, .white)
            nm.horizontalAlignmentMode = .left
            nm.position = CGPoint(x: -370, y: 8)
            n.addChild(nm)
            let ds = label(m.desc, 15, C.dim, font: "AvenirNext-Medium")
            ds.horizontalAlignmentMode = .left
            ds.position = CGPoint(x: -370, y: -14)
            n.addChild(ds)
            let pips = String(repeating: "■", count: lv) + String(repeating: "□", count: m.max - lv)
            let pl = label(pips, 18, col)
            pl.position = CGPoint(x: 160, y: 0)
            n.addChild(pl)
            let cl = label(maxed ? "MÁXIMO" : "◆ \(cost)", 22, col)
            cl.horizontalAlignmentMode = .right
            cl.position = CGPoint(x: 410, y: 0)
            n.addChild(cl)
            overlay.addChild(n)
        }
        let back = button("VOLVER   ESC", name: "btn_back", width: 300, color: C.cyan)
        back.position = CGPoint(x: 0, y: -340)
        overlay.addChild(back)
    }

    func buyMeta(_ i: Int) {
        guard i < METAS.count else { return }
        let m = METAS[i]
        let lv = Save.lvl(m.key)
        let cost = m.cost(lv)
        if lv < m.max && Save.shards >= cost {
            Save.shards -= cost
            Save.setLvl(m.key, lv + 1)
            Sound.shared.play("buy")
            showShop()
            emit(CGPoint(x: 0, y: 160 - CGFloat(i) * 66), C.gold, count: 40, speed: 380, life: 0.7)
        } else {
            Sound.shared.play("deny")
        }
    }

    func showPause() {
        clearOverlay()
        dimmer()
        titleLogo("PAUSA", size: 90, y: 200)
        let r = button("CONTINUAR   ESC", name: "btn_resume", color: C.cyan)
        r.position = CGPoint(x: 0, y: 40)
        overlay.addChild(r)
        let q = button("ABANDONAR   Q", name: "btn_quit", color: C.pink)
        q.position = CGPoint(x: 0, y: -35)
        overlay.addChild(q)
        let owned = upgrades.compactMap { u -> String? in
            guard let lv = upLevels[u.id], lv > 0, u.id != "heal" else { return nil }
            return "\(u.icon) \(u.name) \(lv)"
        }
        let build = label(owned.isEmpty ? "Todavía sin mejoras" : owned.joined(separator: "    "), 17, C.dim, font: "AvenirNext-DemiBold")
        build.position = CGPoint(x: 0, y: -150)
        overlay.addChild(build)
        let m = label("M  música: \(Save.music ? "sí" : "no")", 15, C.dim, font: "AvenirNext-Medium")
        m.position = CGPoint(x: 0, y: -190)
        overlay.addChild(m)
    }

    func pauseGame() {
        guard state == .playing else { return }
        state = .paused
        showPause()
        Sound.shared.play("click")
    }

    func resumeGame() {
        state = .playing
        clearOverlay()
        Sound.shared.play("click")
    }

    func showLevelUp() {
        state = .levelUp
        clearOverlay()
        dimmer(0.6)
        let t = label("¡NIVEL \(level - pendingLevels + 1)!", 64, C.cyan)
        t.position = CGPoint(x: 0, y: 290)
        overlay.addChild(t)
        t.setScale(0.3)
        t.run(SKAction.scale(to: 1, duration: 0.25))
        let s = label("Elegí una mejora", 22, C.dim, font: "AvenirNext-DemiBold")
        s.position = CGPoint(x: 0, y: 238)
        overlay.addChild(s)
        for (i, c) in cards.enumerated() {
            let n = makeCard(i, c.0, epic: c.1)
            let x = (CGFloat(i) - 1) * 330
            n.position = CGPoint(x: x, y: -80)
            n.alpha = 0
            n.run(SKAction.sequence([
                SKAction.wait(forDuration: Double(i) * 0.08),
                SKAction.group([SKAction.fadeIn(withDuration: 0.2), SKAction.moveTo(y: 0, duration: 0.25)]),
            ]))
            overlay.addChild(n)
        }
        let hint = label("1 · 2 · 3  o clic" + (rerolls > 0 ? "     ·     R  cambiar cartas (\(rerolls))" : ""), 18, C.dim, font: "AvenirNext-DemiBold")
        hint.position = CGPoint(x: 0, y: -240)
        overlay.addChild(hint)
        if rerolls > 0 {
            let rb = button("↻  CAMBIAR (\(rerolls))", name: "btn_reroll", width: 240, color: C.purple, size: 18)
            rb.position = CGPoint(x: 0, y: -300)
            overlay.addChild(rb)
        }
    }

    func makeCard(_ i: Int, _ u: Upgrade, epic: Bool) -> SKNode {
        let n = SKNode()
        n.name = "btn_card_\(i)"
        let col = epic ? C.gold : u.color
        let r = SKShapeNode(rectOf: CGSize(width: 290, height: 360), cornerRadius: 22)
        r.fillColor = NSColor(hex: 0x120a24, alpha: 0.96)
        r.strokeColor = col
        r.lineWidth = epic ? 4 : 2.5
        r.glowWidth = epic ? 9 : 3
        n.addChild(r)
        let k = label("\(i + 1)", 18, col.withAlphaComponent(0.8))
        k.position = CGPoint(x: -118, y: 150)
        n.addChild(k)
        if epic {
            let tag = label("★ ÉPICA  ×2", 18, C.gold)
            tag.position = CGPoint(x: 0, y: 150)
            n.addChild(tag)
            r.run(SKAction.repeatForever(SKAction.sequence([SKAction.customAction(withDuration: 0.6) { node, t in
                (node as? SKShapeNode)?.glowWidth = 5 + 6 * abs(sin(t / 0.6 * .pi))
            }])))
        }
        let icon = label(u.icon, 70, col, font: "AvenirNext-Heavy")
        icon.position = CGPoint(x: 0, y: 75)
        n.addChild(icon)
        let nm = label(u.name.uppercased(), 28, .white)
        nm.position = CGPoint(x: 0, y: -5)
        n.addChild(nm)
        let ds = SKLabelNode(fontNamed: "AvenirNext-Medium")
        ds.text = u.desc
        ds.fontSize = 18
        ds.fontColor = C.dim
        ds.numberOfLines = 0
        ds.preferredMaxLayoutWidth = 240
        ds.horizontalAlignmentMode = .center
        ds.verticalAlignmentMode = .top
        ds.position = CGPoint(x: 0, y: -35)
        n.addChild(ds)
        let lv = upLevels[u.id] ?? 0
        if u.id != "heal" {
            let lt = label("Nv \(lv)  →  \(lv + (epic ? 2 : 1))", 17, col, font: "AvenirNext-Bold")
            lt.position = CGPoint(x: 0, y: -150)
            n.addChild(lt)
        }
        return n
    }

    func rollCards() {
        var pool = upgrades.filter { (upLevels[$0.id] ?? 0) < $0.max }
        if hp >= maxHp { pool.removeAll { $0.id == "heal" } }
        pool.shuffle()
        cards = pool.prefix(3).map { u in
            let lv = upLevels[u.id] ?? 0
            let epic = u.id != "heal" && lv + 2 <= u.max && chance(epicChance)
            return (u, epic)
        }
    }

    func chooseCard(_ i: Int) {
        guard state == .levelUp, i < cards.count else { return }
        let (u, epic) = cards[i]
        for _ in 0..<(epic ? 2 : 1) {
            u.apply(self)
            upLevels[u.id, default: 0] += 1
        }
        Sound.shared.play("power")
        emit(pPos, epic ? C.gold : u.color, count: 50, speed: 420, life: 0.7)
        pendingLevels -= 1
        if pendingLevels > 0 {
            rollCards()
            showLevelUp()
        } else {
            clearOverlay()
            state = .playing
            invuln = max(invuln, 0.7)
        }
    }

    func showGameOver() {
        state = .over
        stateClock = 0
        clearOverlay()
        dimmer(0.75)
        titleLogo("NÚCLEO DESTRUIDO", size: 70, y: 280)
        let sc = label(score.formatted(), 84, newRecord ? C.gold : .white)
        sc.position = CGPoint(x: 0, y: 175)
        overlay.addChild(sc)
        if newRecord {
            let nr = label("★ NUEVO RÉCORD ★", 26, C.gold)
            nr.position = CGPoint(x: 0, y: 115)
            nr.run(SKAction.repeatForever(SKAction.sequence([SKAction.scale(to: 1.12, duration: 0.4), SKAction.scale(to: 1, duration: 0.4)])))
            overlay.addChild(nr)
        } else {
            let nr = label("Récord: \(Save.best.formatted())  —  te faltaron \((Save.best - score).formatted())", 20, C.dim, font: "AvenirNext-DemiBold")
            nr.position = CGPoint(x: 0, y: 115)
            overlay.addChild(nr)
        }
        let stats = [
            ("TIEMPO", fmtTime(elapsed)), ("NIVEL", "\(level)"), ("ELIMINADOS", "\(kills)"),
            ("COMBO MÁX", "\(bestCombo)"), ("JEFES", "\(bossKills)"),
        ]
        for (i, s) in stats.enumerated() {
            let x = (CGFloat(i) - 2) * 190
            let v = label(s.1, 34, C.cyan)
            v.position = CGPoint(x: x, y: 40)
            overlay.addChild(v)
            let l = label(s.0, 14, C.dim, font: "AvenirNext-Bold")
            l.position = CGPoint(x: x, y: 8)
            overlay.addChild(l)
        }
        let sh = label("+ ◆ \(lastShards) fragmentos   (total ◆ \(Save.shards))", 26, C.gold)
        sh.position = CGPoint(x: 0, y: -55)
        overlay.addChild(sh)
        if let next = METAS.filter({ Save.lvl($0.key) < $0.max }).min(by: { $0.cost(Save.lvl($0.key)) < $1.cost(Save.lvl($1.key)) }) {
            let c = next.cost(Save.lvl(next.key))
            let txt = Save.shards >= c ? "¡Ya podés comprar \(next.name) en el TALLER!" : "Te faltan ◆ \(c - Save.shards) para \(next.name)"
            let h = label(txt, 18, Save.shards >= c ? C.gold : C.dim, font: "AvenirNext-DemiBold")
            h.position = CGPoint(x: 0, y: -95)
            overlay.addChild(h)
        }
        let again = button("OTRA PARTIDA   ⏎", name: "btn_play", width: 380, color: C.cyan)
        again.position = CGPoint(x: 0, y: -175)
        again.run(SKAction.repeatForever(SKAction.sequence([SKAction.scale(to: 1.05, duration: 0.5), SKAction.scale(to: 1, duration: 0.5)])))
        overlay.addChild(again)
        let shop = button("TALLER   T", name: "btn_shop", width: 250, color: C.gold)
        shop.position = CGPoint(x: -140, y: -255)
        overlay.addChild(shop)
        let menu = button("MENÚ   ESC", name: "btn_menu", width: 250, color: C.pink)
        menu.position = CGPoint(x: 140, y: -255)
        overlay.addChild(menu)
    }

    func fmtTime(_ t: CGFloat) -> String {
        let s = Int(t)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    func banner(_ text: String, _ color: NSColor = .white, size: CGFloat = 58) {
        bannerLabel.removeAllActions()
        bannerLabel.text = text
        bannerLabel.fontColor = color
        bannerLabel.fontSize = size
        bannerLabel.setScale(0.5)
        bannerLabel.alpha = 0
        bannerLabel.run(SKAction.sequence([
            SKAction.group([SKAction.fadeIn(withDuration: 0.12), SKAction.scale(to: 1, duration: 0.18)]),
            SKAction.wait(forDuration: 1.3),
            SKAction.fadeOut(withDuration: 0.5),
        ]))
    }

    // MARK: Partida

    func clearWorld() {
        for e in enemies { e.node.removeFromParent() }
        for b in bullets { b.node.removeFromParent() }
        for b in ebullets { b.node.removeFromParent() }
        for g in gems { g.node.removeFromParent() }
        for m in mines { m.node.removeFromParent() }
        for o in orbNodes { o.removeFromParent() }
        enemies = []; bullets = []; ebullets = []; gems = []; mines = []; orbNodes = []
        world.children.filter { $0.name == "fx" }.forEach { $0.removeFromParent() }
    }

    func startRun() {
        clearOverlay()
        clearWorld()
        st = Stats()
        st.damage *= 1 + 0.2 * CGFloat(Save.lvl("dmg"))
        st.speed *= 1 + 0.06 * CGFloat(Save.lvl("spd"))
        st.magnet *= 1 + 0.2 * CGFloat(Save.lvl("mag"))
        maxHp = 5 + Save.lvl("hp")
        hp = maxHp
        rerolls = Save.lvl("reroll")
        epicChance = 0.12 + 0.06 * CGFloat(Save.lvl("epic"))
        upLevels = [:]
        pPos = .zero; pVel = .zero; facing = CGPoint(x: 1, y: 0)
        invuln = 1; dashT = 0; dashCD = 0; fireT = 0.3; novaT = 4
        elapsed = 0; spawnT = 0.6; surgeT = 30; nextBoss = 120
        bossCount = 0; bossKills = 0; boss = nil
        xp = 0; level = 1; xpNext = 6; pendingLevels = 0
        score = 0; kills = 0; combo = 0; bestCombo = 0; comboT = 0; comboMilestone = 0
        shake = 0; slowT = 0
        recordAnnounced = Save.best == 0
        newRecord = false
        player.isHidden = false
        player.alpha = 1
        player.position = .zero
        hud.isHidden = false
        bossBar.isHidden = true
        state = .playing
        Save.runs += 1
        Sound.shared.play("power")
        banner("¡A SOBREVIVIR!", C.cyan)
        ring(at: .zero, radius: 300, color: C.cyan, dur: 0.6)
    }

    func syncOrbitals() {
        while orbNodes.count < st.orbitals {
            let n = SKSpriteNode(texture: T["orb"])
            n.zPosition = 6
            n.blendMode = .add
            n.run(SKAction.repeatForever(SKAction.rotate(byAngle: 8, duration: 1)))
            world.addChild(n)
            orbNodes.append(n)
        }
    }

    var comboMult: CGFloat { 1 + CGFloat(min(combo, 100) / 10) * 0.25 }

    override func update(_ currentTime: TimeInterval) {
        var dt = CGFloat(lastTime == 0 ? 1.0 / 60 : currentTime - lastTime)
        lastTime = currentTime
        dt = min(dt, 1.0 / 30)
        stateClock += dt
        var scale: CGFloat = 1
        if slowT > 0 { slowT -= dt; scale = 0.3 }
        let gdt = dt * scale
        switch state {
        case .playing: updateGame(gdt)
        case .dying:
            deathT -= dt
            updateEnemies(gdt * 0.2)
            if deathT <= 0 { showGameOver() }
        case .menu, .shop:
            if chance(0.5) {
                let p = CGPoint(x: rnd(-halfW, halfW), y: rnd(-halfH, halfH))
                let pt = particles[pIndex]
                pIndex = (pIndex + 1) % particles.count
                pt.alive = true; pt.life = 2.5; pt.maxLife = 2.5
                pt.vel = CGPoint(x: rnd(-30, 30), y: rnd(60, 140)); pt.size = rnd(0.3, 0.8)
                pt.node.position = p
                pt.node.color = [C.cyan, C.pink, C.purple][Int.random(in: 0..<3)]
                pt.node.isHidden = false
                pt.node.alpha = 0.6
            }
        default: break
        }
        updateParticles(dt)
        if shake > 0.1 {
            world.position = CGPoint(x: rnd(-shake, shake), y: rnd(-shake, shake))
            shake *= pow(0.0005, dt)
        } else { world.position = .zero }
        if !hud.isHidden { updateHUD() }
    }

    func updateGame(_ dt: CGFloat) {
        elapsed += dt
        var mv = CGPoint.zero
        if keys.contains(13) || keys.contains(126) { mv.y += 1 }
        if keys.contains(1) || keys.contains(125) { mv.y -= 1 }
        if keys.contains(0) || keys.contains(123) { mv.x -= 1 }
        if keys.contains(2) || keys.contains(124) { mv.x += 1 }
        mv = mv.norm
        if mv != .zero { facing = mv }
        if dashCD > 0 { dashCD -= dt }
        if invuln > 0 { invuln -= dt }

        // movimiento / dash
        if dashT > 0 {
            dashT -= dt
            pPos += dashDir * (1150 * dt)
            dashMineT -= dt
            if dashMineT <= 0 {
                dashMineT = 0.03
                dropMine(pPos)
                let g = SKSpriteNode(texture: T["player"])
                g.position = pPos
                g.alpha = 0.5
                g.blendMode = .add
                g.color = C.pink
                g.colorBlendFactor = 0.6
                g.zPosition = 5
                g.name = "fx"
                g.run(SKAction.sequence([SKAction.group([SKAction.fadeOut(withDuration: 0.25), SKAction.scale(to: 0.6, duration: 0.25)]), SKAction.removeFromParent()]))
                world.addChild(g)
            }
            for e in enemies where !e.dead {
                let r = e.radius + 22
                let id = ObjectIdentifier(e)
                if e.pos.dist2(pPos) < r * r && !dashHit.contains(id) {
                    dashHit.insert(id)
                    damage(e, 2 + st.damage, crit: false, from: pPos, kb: 320)
                }
            }
        } else {
            let target = mv * st.speed
            pVel = pVel + (target - pVel) * min(1, dt * 14)
            pPos += pVel * dt
        }
        pPos.x = max(-halfW + 18, min(halfW - 18, pPos.x))
        pPos.y = max(-halfH + 18, min(halfH - 18, pPos.y))
        player.position = pPos
        player.zRotation += dt * 3
        if invuln > 0 && dashT <= 0 { player.alpha = Int(elapsed * 18) % 2 == 0 ? 0.3 : 1 } else { player.alpha = 1 }
        if pVel.len > 40 && chance(0.7) { emit(pPos, C.cyan, count: 1, speed: 25, size: 0.6, life: 0.35) }

        // disparo automático
        fireT -= dt
        if fireT <= 0, let tgt = nearestEnemy(pPos, maxDist: 700) {
            fireT = st.fireInterval
            let base = atan2(tgt.pos.y - pPos.y, tgt.pos.x - pPos.x)
            let n = st.projectiles
            for i in 0..<n {
                let a = base + (CGFloat(i) - CGFloat(n - 1) / 2) * 0.13
                let crit = chance(st.crit)
                let node = SKSpriteNode(texture: T[crit ? "crit" : "bullet"])
                node.blendMode = .add
                node.zPosition = 4
                node.position = pPos
                world.addChild(node)
                bullets.append(Bullet(node: node, pos: pPos, vel: .polar(a, st.bulletSpeed),
                                      dmg: st.damage * (crit ? 3 : 1), crit: crit, pierce: st.pierce))
            }
            Sound.shared.play("shoot", vol: 0.45, gap: 0.05)
        }

        // orbitales
        if !orbNodes.isEmpty {
            orbAngle += dt * 3.3
            let n = orbNodes.count
            for (i, o) in orbNodes.enumerated() {
                let a = orbAngle + CGFloat(i) / CGFloat(n) * 2 * .pi
                let op = pPos + CGPoint.polar(a, 78)
                o.position = op
                for e in enemies where !e.dead && e.orbCD <= 0 {
                    let r = e.radius + 12
                    if e.pos.dist2(op) < r * r {
                        e.orbCD = 0.35
                        damage(e, 1 + st.damage * 0.6, crit: false, from: op, kb: 160)
                    }
                }
                for b in ebullets where !b.dead && b.pos.dist2(op) < 20 * 20 {
                    b.dead = true
                    emit(b.pos, C.yellow, count: 5, speed: 150, life: 0.3)
                }
            }
        }

        // supernova
        if st.nova > 0 {
            novaT -= dt
            if novaT <= 0 {
                novaT = max(2.4, 6.5 - CGFloat(st.nova) * 0.8)
                let R = 150 + 35 * CGFloat(st.nova)
                let dmg = 2 + CGFloat(st.nova) * 1.5 + st.damage * 0.5
                ring(at: pPos, radius: R, color: C.orange, dur: 0.35)
                emit(pPos, C.orange, count: 30, speed: R * 1.6, life: 0.4)
                Sound.shared.play("nova", vol: 0.6)
                for e in enemies where !e.dead && e.pos.dist2(pPos) < (R + e.radius) * (R + e.radius) {
                    damage(e, dmg, crit: false, from: pPos, kb: 380)
                }
                shake = max(shake, 5)
            }
        }

        updateSpawning(dt)
        updateEnemies(dt)
        updateBullets(dt)
        updateMines(dt)
        updateGems(dt)

        if comboT > 0 {
            comboT -= dt
            if comboT <= 0 { combo = 0; comboMilestone = 0 }
        }

        enemies.removeAll { if $0.dead { $0.node.removeFromParent(); return true }; return false }

        if state == .playing && pendingLevels > 0 {
            rollCards()
            Sound.shared.play("level")
            showLevelUp()
        }
    }

    func nearestEnemy(_ p: CGPoint, maxDist: CGFloat) -> Enemy? {
        var best: Enemy?
        var bd = maxDist * maxDist
        for e in enemies where !e.dead {
            if abs(e.pos.x) > halfW + 10 || abs(e.pos.y) > halfH + 10 { continue }
            let d = e.pos.dist2(p)
            if d < bd { bd = d; best = e }
        }
        return best
    }

    // MARK: Aparición

    func pickKind() -> EKind {
        let t = elapsed
        var pool: [(EKind, CGFloat)] = [(.chaser, 10)]
        if t > 15 { pool.append((.runner, 4 + t / 30)) }
        if t > 35 { pool.append((.splitter, 3)) }
        if t > 55 { pool.append((.tank, 2 + t / 60)) }
        if t > 70 { pool.append((.shooter, 2 + t / 80)) }
        let total = pool.reduce(0) { $0 + $1.1 }
        var r = rnd(0, total)
        for (k, w) in pool { r -= w; if r <= 0 { return k } }
        return .chaser
    }

    func edgePoint() -> CGPoint {
        switch Int.random(in: 0..<4) {
        case 0: return CGPoint(x: -halfW - 30, y: rnd(-halfH, halfH))
        case 1: return CGPoint(x: halfW + 30, y: rnd(-halfH, halfH))
        case 2: return CGPoint(x: rnd(-halfW, halfW), y: halfH + 30)
        default: return CGPoint(x: rnd(-halfW, halfW), y: -halfH - 30)
        }
    }

    @discardableResult
    func spawnEnemy(_ k: EKind, at p: CGPoint? = nil) -> Enemy {
        let t = elapsed
        let hpMul = 1 + t / 70 + pow(t / 200, 2)
        let spMul = 1 + min(0.4, t / 600)
        let node = SKSpriteNode(texture: T[k.rawValue])
        node.blendMode = .add
        node.zPosition = 3
        let e = Enemy(kind: k, node: node, pos: p ?? edgePoint())
        switch k {
        case .chaser: e.hp = 2; e.speed = 105; e.radius = 14; e.score = 10; e.xp = 1
        case .runner: e.hp = 1; e.speed = 185; e.radius = 10; e.score = 8; e.xp = 1
        case .splitter: e.hp = 5; e.speed = 80; e.radius = 17; e.score = 20; e.xp = 2
        case .mini: e.hp = 1.5; e.speed = 150; e.radius = 9; e.score = 5; e.xp = 1
        case .tank: e.hp = 14; e.speed = 55; e.radius = 25; e.score = 40; e.xp = 5
        case .shooter: e.hp = 5; e.speed = 95; e.radius = 15; e.score = 25; e.xp = 2; e.t1 = rnd(1, 2.5)
        case .boss: e.hp = 260 * (1 + CGFloat(bossCount) * 1.2); e.speed = 58; e.radius = 58; e.score = 1500; e.xp = 0
        }
        if k != .boss { e.hp *= hpMul; e.speed *= spMul * rnd(0.9, 1.1) }
        e.maxHp = e.hp
        node.position = e.pos
        node.setScale(0.1)
        node.run(SKAction.scale(to: 1, duration: 0.2))
        world.addChild(node)
        enemies.append(e)
        return e
    }

    func updateSpawning(_ dt: CGFloat) {
        let t = elapsed
        spawnT -= dt
        if spawnT <= 0 {
            spawnT = max(0.085, 0.85 / (1 + t / 38)) * (boss != nil ? 1.8 : 1)
            if enemies.count < 280 {
                let group = 1 + Int(t / 100)
                for _ in 0..<group { spawnEnemy(pickKind()) }
            }
        }
        surgeT -= dt
        if surgeT <= 0 {
            surgeT = 32
            let n = min(50, 16 + Int(t / 10))
            let base = rnd(0, 6.28)
            for i in 0..<n {
                let a = base + CGFloat(i) / CGFloat(n) * 2 * .pi
                let k: EKind = t > 90 && i % 3 == 0 ? .runner : .chaser
                spawnEnemy(k, at: pPos + CGPoint.polar(a, 520))
            }
            banner("¡ENJAMBRE!", C.pink)
            Sound.shared.play("power", vol: 0.6)
        }
        if t >= nextBoss && boss == nil {
            nextBoss = t + 120
            let names = ["MONOLITO ESCARLATA", "LA HIDRA PRISMÁTICA", "EL OJO DEL VACÍO", "LA CORONA ROTA"]
            let e = spawnEnemy(.boss, at: CGPoint(x: 0, y: halfH + 90))
            boss = e
            bossName.text = "⚠ " + names[bossCount % names.count] + (bossCount >= names.count ? " +\(bossCount / names.count)" : "")
            bossCount += 1
            banner("⚠ JEFE ⚠", C.red, size: 72)
            Sound.shared.play("boss")
            shake = 12
        }
    }

    // MARK: Enemigos

    func updateEnemies(_ dt: CGFloat) {
        let decay = pow(0.004, dt)
        for e in enemies where !e.dead {
            let toP = pPos - e.pos
            let dist = toP.len
            let dir = dist > 0.01 ? toP * (1 / dist) : .zero
            var desired = dir * e.speed
            switch e.kind {
            case .runner:
                let perp = CGPoint(x: -dir.y, y: dir.x)
                desired += perp * (sin(elapsed * 6 + e.phase) * e.speed * 0.6)
            case .shooter:
                if dist < 260 { desired = dir * -e.speed } else if dist < 340 { desired = CGPoint(x: -dir.y, y: dir.x) * (e.speed * 0.6) }
                e.t1 -= dt
                if e.t1 <= 0 && dist < 650 && state == .playing {
                    e.t1 = 2.4
                    fireEnemy(e.pos, angle: atan2(dir.y, dir.x), speed: 240)
                }
            case .boss:
                if state == .playing { bossAI(e, dt, dir) }
            default: break
            }
            e.vel = e.vel * decay
            e.pos += (desired + e.vel) * dt
            switch e.kind {
            case .chaser, .runner, .mini: e.node.zRotation = atan2(desired.y, desired.x)
            case .tank: e.node.zRotation += dt * 0.8
            case .boss: e.node.zRotation += dt * (e.hp < e.maxHp * 0.5 ? 1.6 : 0.6)
            default: e.node.zRotation += dt * 2
            }
            if e.flash > 0 {
                e.flash -= dt
                if e.flash <= 0 { e.node.texture = T[e.kind.rawValue] }
            }
            if e.orbCD > 0 { e.orbCD -= dt }
            if state == .playing && dashT <= 0 && invuln <= 0 {
                let rr = e.radius + 11
                if e.pos.dist2(pPos) < rr * rr { hurt() }
            }
        }
        // separación
        let n = enemies.count
        if n > 1 {
            for i in 0..<(n - 1) {
                let a = enemies[i]
                if a.dead { continue }
                for j in (i + 1)..<n {
                    let b = enemies[j]
                    let dx = b.pos.x - a.pos.x
                    if abs(dx) > 70 || b.dead { continue }
                    let dy = b.pos.y - a.pos.y
                    if abs(dy) > 70 { continue }
                    let r = a.radius + b.radius
                    let d2 = dx * dx + dy * dy
                    if d2 < r * r && d2 > 0.01 {
                        let d = sqrt(d2)
                        let push = (r - d) * 0.5
                        let nx = dx / d * push, ny = dy / d * push
                        if a.kind != .boss { a.pos.x -= nx; a.pos.y -= ny }
                        if b.kind != .boss { b.pos.x += nx; b.pos.y += ny }
                    }
                }
            }
        }
        for e in enemies { e.node.position = e.pos }
    }

    func bossAI(_ e: Enemy, _ dt: CGFloat, _ dir: CGPoint) {
        e.t1 -= dt; e.t2 -= dt; e.t3 -= dt
        let enraged = e.hp < e.maxHp * 0.5
        if e.t1 <= 0 {
            e.t1 = enraged ? 1.8 : 2.6
            let count = 14 + bossCount * 4
            e.phase += 0.3
            for i in 0..<count {
                fireEnemy(e.pos, angle: e.phase + CGFloat(i) / CGFloat(count) * 2 * .pi, speed: 190)
            }
            Sound.shared.play("nova", vol: 0.35)
        }
        if enraged && e.t2 <= 0 {
            e.t2 = 1.1
            let a = atan2(dir.y, dir.x)
            for k in -1...1 { fireEnemy(e.pos, angle: a + CGFloat(k) * 0.2, speed: 310) }
        }
        if e.t3 <= 0 {
            e.t3 = 6
            for i in 0..<4 { spawnEnemy(.chaser, at: e.pos + CGPoint.polar(CGFloat(i) * .pi / 2, 90)) }
        }
    }

    func fireEnemy(_ p: CGPoint, angle: CGFloat, speed: CGFloat) {
        let n = SKSpriteNode(texture: T["ebullet"])
        n.blendMode = .add
        n.zPosition = 7
        n.position = p
        world.addChild(n)
        ebullets.append(EBullet(node: n, pos: p, vel: .polar(angle, speed)))
    }

    func damage(_ e: Enemy, _ amt: CGFloat, crit: Bool, from: CGPoint, kb: CGFloat) {
        if e.dead { return }
        e.hp -= amt
        e.flash = 0.07
        e.node.texture = TW[e.kind.rawValue]
        let heavy = e.kind == .boss || e.kind == .tank
        e.vel += (e.pos - from).norm * (heavy ? kb * 0.15 : kb)
        floater(e.pos, amt, crit)
        Sound.shared.play("hit", vol: 0.5, gap: 0.04)
        if e.hp <= 0 { kill(e) }
    }

    func color(of k: EKind) -> NSColor {
        switch k {
        case .chaser: return C.pink
        case .runner: return C.yellow
        case .splitter, .mini: return C.green
        case .tank: return C.purple
        case .shooter: return C.orange
        case .boss: return C.red
        }
    }

    func kill(_ e: Enemy) {
        e.dead = true
        kills += 1
        combo += 1
        bestCombo = max(bestCombo, combo)
        comboT = 2.2
        score += Int(CGFloat(e.score) * comboMult)
        let col = color(of: e.kind)
        let isBoss = e.kind == .boss
        emit(e.pos, col, count: isBoss ? 160 : 14, speed: isBoss ? 600 : 260, size: isBoss ? 1.6 : 1, life: isBoss ? 1.2 : 0.55)
        ring(at: e.pos, radius: e.radius * 2.2, color: col, dur: 0.25)
        Sound.shared.play("kill", vol: 0.55, gap: 0.03)
        if isBoss {
            for _ in 0..<24 { dropGem(e.pos + CGPoint(x: rnd(-40, 40), y: rnd(-40, 40)), value: 6, burst: 340) }
            dropPickup(e.pos + CGPoint(x: -40, y: 0), kind: 2)
            dropPickup(e.pos + CGPoint(x: 40, y: 0), kind: 1)
            boss = nil
            bossKills += 1
            shake = 32
            slowT = 0.9
            hp = min(maxHp, hp + 1)
            banner("¡JEFE DERROTADO!", C.gold, size: 64)
            Sound.shared.play("boom")
            Sound.shared.play("record", vol: 0.8)
            for b in ebullets { b.dead = true }
        } else {
            dropGem(e.pos, value: e.xp, burst: 60)
            if chance(0.004) { dropPickup(e.pos, kind: 1) }
            else if hp < maxHp && chance(0.005) { dropPickup(e.pos, kind: 2) }
            else if chance(0.003) { dropPickup(e.pos, kind: 3) }
        }
        if e.kind == .splitter {
            for i in 0..<2 {
                let m = spawnEnemy(.mini, at: e.pos + CGPoint.polar(CGFloat(i) * .pi + rnd(0, 1), 12))
                m.vel = .polar(CGFloat(i) * .pi, 220)
            }
        }
        let milestones = [25, 50, 100, 150, 200, 300, 500]
        if let m = milestones.first(where: { $0 > comboMilestone && combo >= $0 }) {
            comboMilestone = m
            banner("¡COMBO \(m)!", C.yellow, size: 52)
            Sound.shared.play("power", vol: 0.7)
        }
        if !recordAnnounced && score > Save.best {
            recordAnnounced = true
            banner("★ NUEVO RÉCORD ★", C.gold)
            Sound.shared.play("record")
        }
    }

    func floater(_ p: CGPoint, _ amt: CGFloat, _ crit: Bool) {
        if floaterCount > 28 && !crit { return }
        floaterCount += 1
        let v = amt >= 10 ? String(Int(amt.rounded())) : String(format: amt.truncatingRemainder(dividingBy: 1) < 0.05 ? "%.0f" : "%.1f", amt)
        let l = label(crit ? v + "!" : v, crit ? 26 : 16, crit ? C.yellow : .white, font: "AvenirNext-Heavy")
        l.position = p + CGPoint(x: rnd(-8, 8), y: 14)
        l.zPosition = 8
        l.name = "fx"
        world.addChild(l)
        l.run(SKAction.sequence([
            SKAction.group([SKAction.moveBy(x: 0, y: 36, duration: 0.55), SKAction.sequence([SKAction.wait(forDuration: 0.3), SKAction.fadeOut(withDuration: 0.25)])]),
            SKAction.removeFromParent(),
        ])) { [weak self] in self?.floaterCount -= 1 }
    }

    // MARK: Proyectiles, minas, cristales

    func updateBullets(_ dt: CGFloat) {
        for b in bullets {
            b.pos += b.vel * dt
            if abs(b.pos.x) > halfW + 40 || abs(b.pos.y) > halfH + 40 { b.dead = true; continue }
            for e in enemies where !e.dead {
                let r = e.radius + 6
                if b.pos.dist2(e.pos) < r * r {
                    let id = ObjectIdentifier(e)
                    if b.hit.contains(id) { continue }
                    b.hit.insert(id)
                    damage(e, b.dmg, crit: b.crit, from: b.pos, kb: 90)
                    emit(b.pos, b.crit ? C.yellow : C.cyan, count: b.crit ? 8 : 3, speed: 160, size: 0.7, life: 0.25)
                    b.pierce -= 1
                    if b.pierce < 0 { b.dead = true; break }
                }
            }
            b.node.position = b.pos
        }
        bullets.removeAll { if $0.dead { $0.node.removeFromParent(); return true }; return false }

        for b in ebullets where !b.dead {
            b.pos += b.vel * dt
            if abs(b.pos.x) > halfW + 60 || abs(b.pos.y) > halfH + 60 { b.dead = true; continue }
            b.node.position = b.pos
            if dashT <= 0 && invuln <= 0 && b.pos.dist2(pPos) < 16 * 16 {
                b.dead = true
                hurt()
            }
        }
        ebullets.removeAll { if $0.dead { $0.node.removeFromParent(); return true }; return false }
    }

    func dropMine(_ p: CGPoint) {
        let n = SKSpriteNode(texture: T["mine"])
        n.position = p
        n.blendMode = .add
        n.zPosition = 2
        n.setScale(0.5)
        n.run(SKAction.scale(to: 1.5, duration: 0.42))
        world.addChild(n)
        mines.append(Mine(node: n, pos: p))
    }

    func updateMines(_ dt: CGFloat) {
        for m in mines {
            m.t -= dt
            if m.t <= 0 {
                let R = st.echoR
                for e in enemies where !e.dead && e.pos.dist2(m.pos) < (R + e.radius) * (R + e.radius) {
                    damage(e, st.echoDmg + st.damage * 0.5, crit: chance(st.crit), from: m.pos, kb: 200)
                }
                ring(at: m.pos, radius: R, color: C.pink, dur: 0.3)
                emit(m.pos, C.pink, count: 8, speed: 220, life: 0.35)
                Sound.shared.play("boom", vol: 0.35, gap: 0.07)
                shake = max(shake, 4)
                m.node.removeFromParent()
            }
        }
        mines.removeAll { $0.t <= 0 }
    }

    func dropGem(_ p: CGPoint, value: Int, burst: CGFloat) {
        let tex = value >= 5 ? "gem3" : (value >= 2 ? "gem2" : "gem1")
        let n = SKSpriteNode(texture: T[tex])
        n.blendMode = .add
        n.zPosition = 1
        n.position = p
        world.addChild(n)
        gems.append(Gem(node: n, pos: p, vel: .polar(rnd(0, 6.28), rnd(burst * 0.3, burst)), value: value, kind: 0))
        if gems.count > 380, let old = gems.first(where: { $0.kind == 0 && !$0.dead }) {
            old.dead = true
            xp += old.value
            old.node.removeFromParent()
            checkLevel()
        }
    }

    func dropPickup(_ p: CGPoint, kind: Int) {
        let tex = ["", "p_magnet", "p_heart", "p_bomb"][kind]
        let n = SKSpriteNode(texture: T[tex])
        n.blendMode = .add
        n.zPosition = 1
        n.position = p
        n.run(SKAction.repeatForever(SKAction.sequence([SKAction.scale(to: 1.25, duration: 0.35), SKAction.scale(to: 1, duration: 0.35)])))
        world.addChild(n)
        gems.append(Gem(node: n, pos: p, vel: .polar(rnd(0, 6.28), 80), value: 0, kind: kind))
    }

    func updateGems(_ dt: CGFloat) {
        let mag2 = st.magnet * st.magnet
        let damp = pow(0.03, dt)
        for g in gems where !g.dead {
            if g.kind != 0 {
                g.life -= dt
                if g.life <= 0 { g.dead = true; g.node.removeFromParent(); continue }
                if g.life < 3 { g.node.alpha = Int(g.life * 8) % 2 == 0 ? 0.3 : 1 }
            }
            let d2 = g.pos.dist2(pPos)
            if g.pulled || d2 < mag2 {
                g.pulled = true
                g.vel += (pPos - g.pos).norm * (3200 * dt)
                let sp = g.vel.len
                if sp > 760 { g.vel = g.vel * (760 / sp) }
            } else {
                g.vel = g.vel * damp
            }
            g.pos += g.vel * dt
            g.node.position = g.pos
            if d2 < 24 * 24 { collect(g) }
        }
        gems.removeAll { $0.dead }
        checkLevel()
    }

    func collect(_ g: Gem) {
        g.dead = true
        g.node.removeFromParent()
        switch g.kind {
        case 0:
            xp += g.value
            Sound.shared.play("pick", vol: 0.4, gap: 0.035)
        case 1:
            for o in gems where o.kind == 0 { o.pulled = true }
            banner("¡IMÁN!", C.blue, size: 46)
            Sound.shared.play("power")
            ring(at: pPos, radius: 700, color: C.blue, dur: 0.5)
        case 2:
            hp = min(maxHp, hp + 1)
            banner("+1 ♥", C.pink, size: 46)
            Sound.shared.play("buy")
            emit(pPos, C.pink, count: 30, speed: 250)
        default:
            banner("¡BOMBA!", C.orange, size: 54)
            Sound.shared.play("boom")
            Sound.shared.play("nova")
            shake = 26
            ring(at: pPos, radius: 900, color: C.orange, dur: 0.6)
            for e in enemies where !e.dead {
                damage(e, e.kind == .boss ? e.maxHp * 0.08 : 30 + st.damage * 5, crit: false, from: pPos, kb: 500)
            }
            for b in ebullets { b.dead = true }
        }
    }

    func checkLevel() {
        while xp >= xpNext {
            xp -= xpNext
            level += 1
            xpNext = Int(Double(xpNext) * 1.17) + 3
            pendingLevels += 1
        }
    }

    // MARK: Daño al jugador

    func hurt() {
        guard state == .playing, invuln <= 0, dashT <= 0 else { return }
        hp -= 1
        invuln = 1.3
        shake = 18
        slowT = 0.25
        combo = 0
        comboMilestone = 0
        redFlash.removeAllActions()
        redFlash.alpha = 0.4
        redFlash.run(SKAction.fadeOut(withDuration: 0.35))
        Sound.shared.play("hurt")
        emit(pPos, C.red, count: 30, speed: 320)
        for e in enemies where !e.dead && e.kind != .boss && e.pos.dist2(pPos) < 170 * 170 {
            e.vel += (e.pos - pPos).norm * 650
        }
        for b in ebullets where b.pos.dist2(pPos) < 200 * 200 { b.dead = true }
        if hp <= 0 { die() }
    }

    func die() {
        state = .dying
        deathT = 1.8
        player.isHidden = true
        for o in orbNodes { o.isHidden = true }
        emit(pPos, C.cyan, count: 200, speed: 700, size: 1.5, life: 1.3)
        emit(pPos, C.pink, count: 120, speed: 450, size: 1.2, life: 1.1)
        ring(at: pPos, radius: 400, color: C.cyan, dur: 0.7)
        Sound.shared.play("boom")
        shake = 34
        slowT = 1.2
        // resultados
        let gain = 1 + 0.15 * CGFloat(Save.lvl("gain"))
        lastShards = Int(CGFloat(score / 100 + level * 2 + bossKills * 25) * gain)
        Save.shards += lastShards
        newRecord = score > Save.best
        if newRecord { Save.best = score }
        if Int(elapsed) > Save.bestTime { Save.bestTime = Int(elapsed) }
    }

    // MARK: Efectos

    func emit(_ p: CGPoint, _ color: NSColor, count: Int, speed: CGFloat, size: CGFloat = 1, life: CGFloat = 0.5) {
        for _ in 0..<count {
            let pt = particles[pIndex]
            pIndex = (pIndex + 1) % particles.count
            pt.alive = true
            pt.life = life * rnd(0.6, 1.2)
            pt.maxLife = pt.life
            pt.vel = .polar(rnd(0, 6.283), speed * rnd(0.25, 1))
            pt.size = size * rnd(0.6, 1.3)
            pt.node.position = p
            pt.node.color = color
            pt.node.isHidden = false
            pt.node.alpha = 1
            pt.node.setScale(pt.size)
        }
    }

    func updateParticles(_ dt: CGFloat) {
        let drag = pow(0.06, dt)
        for pt in particles where pt.alive {
            pt.life -= dt
            if pt.life <= 0 { pt.alive = false; pt.node.isHidden = true; continue }
            pt.vel = pt.vel * drag
            pt.node.position = pt.node.position + pt.vel * dt
            let k = pt.life / pt.maxLife
            pt.node.alpha = k
            pt.node.setScale(pt.size * (0.3 + 0.7 * k))
        }
    }

    func ring(at p: CGPoint, radius: CGFloat, color: NSColor, dur: Double) {
        let r = SKSpriteNode(texture: T["ring"])
        r.position = p
        r.color = color
        r.colorBlendFactor = 1
        r.blendMode = .add
        r.zPosition = 5
        r.name = "fx"
        r.setScale(0.05)
        world.addChild(r)
        r.run(SKAction.sequence([
            SKAction.group([SKAction.scale(to: radius / 50, duration: dur), SKAction.fadeOut(withDuration: dur)]),
            SKAction.removeFromParent(),
        ]))
    }

    // MARK: HUD

    func updateHUD() {
        let s = score.formatted()
        if scoreLabel.text != s { scoreLabel.text = s }
        let t = fmtTime(elapsed)
        if timeLabel.text != t { timeLabel.text = t }
        let h = String(repeating: "♥", count: max(0, hp)) + String(repeating: "♡", count: max(0, maxHp - hp))
        if heartLabel.text != h { heartLabel.text = h }
        let lv = "NV \(level)"
        if levelLabel.text != lv { levelLabel.text = lv }
        xpFill.xScale = min(1, CGFloat(xp) / CGFloat(max(1, xpNext)))
        dashFill.xScale = dashCD > 0 ? max(0, 1 - dashCD / st.dashCD) : 1
        dashFill.color = dashCD > 0 ? C.pink.withAlphaComponent(0.5) : C.pink
        if combo != lastCombo {
            if combo >= 3 {
                comboLabel.text = "COMBO \(combo)"
                multLabel.text = String(format: "×%.2f", comboMult)
                comboLabel.removeAction(forKey: "pop")
                comboLabel.setScale(1.25)
                comboLabel.run(SKAction.scale(to: 1, duration: 0.12), withKey: "pop")
            } else {
                comboLabel.text = ""
                multLabel.text = ""
            }
            lastCombo = combo
        }
        if combo >= 3 { comboLabel.alpha = 0.4 + 0.6 * min(1, comboT / 1.0) }
        if let b = boss, !b.dead {
            bossBar.isHidden = false
            bossFill.xScale = max(0, b.hp / b.maxHp)
        } else {
            bossBar.isHidden = true
        }
    }

    // MARK: Entrada

    override func keyDown(with event: NSEvent) {
        let k = event.keyCode
        if event.isARepeat { return }
        keys.insert(k)
        if k == 46 { Sound.shared.toggleMusic(); if state == .paused { showPause() }; return }
        switch state {
        case .menu:
            if k == 36 || k == 76 || k == 49 { startRun() } else if k == 17 { Sound.shared.play("click"); showShop() }
        case .shop:
            if (18...23).contains(k) || k == 26 {
                let map: [UInt16: Int] = [18: 0, 19: 1, 20: 2, 21: 3, 23: 4, 22: 5, 26: 6]
                buyMeta(map[k] ?? 0)
            } else if k == 53 || k == 36 { Sound.shared.play("click"); showMenu() }
        case .playing:
            if k == 49 { tryDash() } else if k == 53 || k == 35 { pauseGame() }
        case .paused:
            if k == 53 || k == 35 || k == 36 { resumeGame() } else if k == 12 { showMenu() }
        case .levelUp:
            if k == 18 { chooseCard(0) } else if k == 19 { chooseCard(1) } else if k == 20 { chooseCard(2) } else if k == 15 { reroll() }
        case .over:
            guard stateClock > 0.6 else { return }
            if k == 36 || k == 76 || k == 49 { startRun() } else if k == 17 { showShop() } else if k == 53 { showMenu() }
        case .dying: break
        }
    }

    override func keyUp(with event: NSEvent) { keys.remove(event.keyCode) }

    func tryDash() {
        guard dashCD <= 0, dashT <= 0 else { return }
        dashT = 0.17
        dashCD = st.dashCD
        dashDir = keysMoveDir() ?? facing
        dashHit.removeAll()
        dashMineT = 0
        Sound.shared.play("dash", vol: 0.8)
    }

    func keysMoveDir() -> CGPoint? {
        var mv = CGPoint.zero
        if keys.contains(13) || keys.contains(126) { mv.y += 1 }
        if keys.contains(1) || keys.contains(125) { mv.y -= 1 }
        if keys.contains(0) || keys.contains(123) { mv.x -= 1 }
        if keys.contains(2) || keys.contains(124) { mv.x += 1 }
        return mv == .zero ? nil : mv.norm
    }

    func reroll() {
        guard rerolls > 0 else { Sound.shared.play("deny"); return }
        rerolls -= 1
        rollCards()
        Sound.shared.play("click")
        showLevelUp()
    }

    func buttonName(at p: CGPoint) -> String? {
        for n in overlay.nodes(at: p) {
            var cur: SKNode? = n
            while let c = cur {
                if let name = c.name, name.hasPrefix("btn_") { return name }
                cur = c.parent
            }
        }
        return nil
    }

    override func mouseDown(with event: NSEvent) {
        guard let name = buttonName(at: event.location(in: overlay)) else { return }
        switch name {
        case "btn_play": startRun()
        case "btn_shop": Sound.shared.play("click"); showShop()
        case "btn_back", "btn_menu", "btn_quit": Sound.shared.play("click"); showMenu()
        case "btn_resume": resumeGame()
        case "btn_reroll": reroll()
        default:
            if name.hasPrefix("btn_card_"), let i = Int(name.dropFirst(9)) { chooseCard(i) }
            if name.hasPrefix("btn_meta_"), let i = Int(name.dropFirst(9)) { buyMeta(i) }
        }
    }

    var hovered: SKNode?
    override func mouseMoved(with event: NSEvent) {
        let name = buttonName(at: event.location(in: overlay))
        let node = name.flatMap { overlay.childNode(withName: $0) }
        if node !== hovered {
            hovered?.run(SKAction.scale(to: 1, duration: 0.08), withKey: "hov")
            node?.run(SKAction.scale(to: 1.06, duration: 0.08), withKey: "hov")
            hovered = node
            if node != nil { Sound.shared.play("click", vol: 0.3) }
        }
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = Sound.shared
        let rect = NSRect(x: 0, y: 0, width: 1280, height: 800)
        window = NSWindow(contentRect: rect, styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        window.title = "Prisma — Deriva de Neón"
        window.contentAspectRatio = NSSize(width: 16, height: 10)
        window.collectionBehavior = [.fullScreenPrimary]
        window.acceptsMouseMovedEvents = true
        window.backgroundColor = C.bg
        let view = SKView(frame: rect)
        view.preferredFramesPerSecond = 120
        view.ignoresSiblingOrder = true
        window.contentView = view
        window.center()
        window.makeKeyAndOrderFront(nil)
        let scene = GameScene(size: CGSize(width: 1280, height: 800))
        scene.scaleMode = .aspectFit
        view.presentScene(scene)
        window.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)

let mainMenu = NSMenu()
let appItem = NSMenuItem()
mainMenu.addItem(appItem)
let appMenu = NSMenu()
appMenu.addItem(withTitle: "Acerca de Prisma", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
appMenu.addItem(NSMenuItem.separator())
appMenu.addItem(withTitle: "Ocultar Prisma", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
appMenu.addItem(withTitle: "Salir de Prisma", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
appItem.submenu = appMenu
let viewItem = NSMenuItem()
mainMenu.addItem(viewItem)
let viewMenu = NSMenu(title: "Ventana")
let fs = NSMenuItem(title: "Pantalla completa", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
fs.keyEquivalentModifierMask = [.command, .control]
viewMenu.addItem(fs)
viewMenu.addItem(withTitle: "Minimizar", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
viewItem.submenu = viewMenu
app.mainMenu = mainMenu

let delegate = AppDelegate()
app.delegate = delegate
app.run()
