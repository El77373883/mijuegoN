import UIKit
import SceneKit

// MARK: - App
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = GameViewController()
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

// MARK: - Arte procedural
enum Art {
    static func sky() -> UIImage {
        let size = CGSize(width: 4, height: 512)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [
                UIColor(red: 0.01, green: 0.0, blue: 0.06, alpha: 1).cgColor,
                UIColor(red: 0.45, green: 0.06, blue: 0.42, alpha: 1).cgColor,
                UIColor(red: 0.12, green: 0.03, blue: 0.22, alpha: 1).cgColor
            ] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.48, 0.62])!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 512), options: [])
        }
    }

    static func softDot() -> UIImage {
        let size = CGSize(width: 64, height: 64)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor.white.cgColor, UIColor.white.withAlphaComponent(0).cgColor] as CFArray
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1])!
            let c = CGPoint(x: 32, y: 32)
            ctx.cgContext.drawRadialGradient(g, startCenter: c, startRadius: 0, endCenter: c, endRadius: 32, options: [])
        }
    }

    static func lanes() -> UIImage {
        let size = CGSize(width: 512, height: 64)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor(red: 0.1, green: 0.8, blue: 1.0, alpha: 0.9).setFill()
            ctx.fill(CGRect(x: 168, y: 0, width: 5, height: 64))
            ctx.fill(CGRect(x: 339, y: 0, width: 5, height: 64))
        }
    }

    static func windows() -> UIImage {
        let palette: [UIColor] = [
            UIColor(red: 0.1, green: 0.9, blue: 1.0, alpha: 1),
            UIColor(red: 1.0, green: 0.2, blue: 0.8, alpha: 1),
            UIColor(red: 1.0, green: 0.7, blue: 0.2, alpha: 1),
            UIColor(red: 0.6, green: 0.35, blue: 1.0, alpha: 1)
        ]
        let main = palette.randomElement()!
        let size = CGSize(width: 128, height: 640)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            for row in 0..<40 {
                for col in 0..<8 {
                    if Int.random(in: 0..<100) < 36 {
                        let useMain = Int.random(in: 0..<100) < 80
                        let color: UIColor = useMain ? main : palette.randomElement()!
                        color.setFill()
                        ctx.fill(CGRect(x: col * 16 + 3, y: row * 16 + 3, width: 10, height: 10))
                    }
                }
            }
        }
    }

    static func glow(_ color: UIColor, intensity: CGFloat = 1.5) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .physicallyBased
        m.diffuse.contents = UIColor(white: 0.05, alpha: 1)
        m.emission.contents = color
        m.emission.intensity = intensity
        m.metalness.contents = 0.6
        m.roughness.contents = 0.3
        return m
    }

    static func neon(_ color: UIColor) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .constant
        m.diffuse.contents = color
        return m
    }
    
    static func trail() -> SCNParticleSystem {
        let ps = SCNParticleSystem()
        ps.birthRate = 120
        ps.particleLifeSpan = 0.8
        ps.particleLifeSpanVariation = 0.3
        ps.particleSize = 0.15
        ps.particleSizeVariation = 0.1
        ps.particleColor = UIColor(red: 0.0, green: 1.0, blue: 0.8, alpha: 1)
        ps.particleColorVariation = SCNVector4(0.1, 0.1, 0, 0)
        ps.emitterShape = SCNSphere(radius: 0.1)
        ps.emittingDirection = SCNVector3(0, 0.1, 1)
        ps.spreadingAngle = 45
        ps.particleVelocity = 5
        ps.particleVelocityVariation = 3
        ps.blendMode = .additive
        ps.isLightingEnabled = true
        ps.isLocal = false

        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1.0
        fade.toValue = 0.0
        fade.duration = 1.0
        ps.propertyControllers = [.opacity: SCNParticlePropertyController(animation: fade)]
        return ps
    }
}

// MARK: - Objetos
final class Item {
    let node: SCNNode
    let halfW: Float
    let halfD: Float
    let height: Float
    init(node: SCNNode, halfW: Float, halfD: Float, height: Float) {
        self.node = node
        self.halfW = halfW
        self.halfD = halfD
        self.height = height
    }
}

enum GameState {
    case lobby
    case playing
    case gameOver
}

// MARK: - Juego Principal
final class GameViewController: UIViewController, SCNSceneRendererDelegate {

    // Escena
    private let scnView = SCNView()
    private let scene = SCNScene()
    private let cameraRig = SCNNode()
    private let cameraNode = SCNNode()
    private let player = SCNNode()
    private let ball = SCNNode()
    private let ringNode = SCNNode()
    private let trail = Art.trail()
    private let softDot = Art.softDot()

    // Geometrías
    private let tallGeo: SCNBox = {
        let g = SCNBox(width: 2.0, height: 2.4, length: 1.2, chamferRadius: 0.08)
        g.materials = [Art.glow(UIColor(red: 1.0, green: 0.12, blue: 0.3, alpha: 1), intensity: 1.6)]
        return g
    }()
    private let lowGeo: SCNBox = {
        let g = SCNBox(width: 2.0, height: 0.9, length: 1.0, chamferRadius: 0.08)
        g.materials = [Art.glow(UIColor(red: 1.0, green: 0.6, blue: 0.1, alpha: 1), intensity: 1.6)]
        return g
    }()
    private let coinGeo: SCNCylinder = {
        let g = SCNCylinder(radius: 0.38, height: 0.08)
        g.materials = [Art.glow(UIColor(red: 1.0, green: 0.82, blue: 0.15, alpha: 1), intensity: 1.8)]
        return g
    }()

    // Mundo
    private var obstacles: [Item] = []
    private var coins: [Item] = []
    private var buildings: [SCNNode] = []
    private var stripes: [SCNNode] = []
    private let stripeSpan: Float = 160
    private let buildSpan: Float = 160

    // Estado
    private var currentState: GameState = .lobby
    private let laneWidth: Float = 2.4
    private var lane = 0
    private var velocityY: Float = 0
    private var onGround = true
    private var speed: Float = 14
    private var score: Float = 0
    private var coinCount = 0
    private var alive = false
    private var lastTime: TimeInterval = 0
    private var distSinceSpawn: Float = 0
    private var nextGap: Float = 20
    private var shownScore = -1
    private var shownCoins = -1
    private var crashTime: TimeInterval = 0
    
    // Cámara Lobby
    private let menuCameraPos = SCNVector3(0, 2.0, 5.0)
    private let gameCameraPos = SCNVector3(0, 2.8, 7.0)

    // Entrada
    private var startRequested = false
    private var pendingMove = 0
    private var jumpRequested = false

    // UI
    private let scoreLabel = UILabel()
    private let messageLabel = UILabel()
    private let lobbyTitleLabel = UILabel()
    private let playButton = UIButton(type: .system)
    private let impact = UIImpactFeedbackGenerator(style: .light)

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }

    // MARK: Ciclo de vida
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        scnView.frame = view.bounds
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scnView.scene = scene
        scnView.delegate = self
        scnView.isPlaying = true
        scnView.rendersContinuously = true
        scnView.preferredFramesPerSecond = 120 // Aprovechando el 16 Pro
        scnView.antialiasingMode = .multisampling4X
        scnView.backgroundColor = .black
        view.addSubview(scnView)

        buildScene()
        buildHUD()
        setupLobby()
        buildGestures()
        impact.prepare()
    }

    // MARK: Escena
    private func buildScene() {
        scene.background.contents = Art.sky()
        
        // Cámara
        let cam = SCNCamera()
        cam.zNear = 0.5
        cam.zFar = 300
        cam.fieldOfView = 60
        cam.wantsHDR = true
        cam.bloomIntensity = 0.5 // Inicial bajo
        cam.bloomThreshold = 0.9
        cam.vignettingIntensity = 0.8
        cam.vignettingPower = 1.5
        cam.saturation = 1.1
        cam.contrast = 0.2
        cam.wantsExposureAdaptation = true
        cameraNode.camera = cam
        cameraNode.eulerAngles.x = -0.1 // Tilt lobby
        cameraRig.position = menuCameraPos
        cameraRig.addChildNode(cameraNode)
        scene.rootNode.addChildNode(cameraRig)

        // Luces
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light!.type = .ambient
        ambient.light!.color = UIColor(red: 0.05, green: 0.02, blue: 0.1, alpha: 1)
        ambient.light!.intensity = 300
        scene.rootNode.addChildNode(ambient)

        let sun = SCNNode()
        let sl = SCNLight()
        sl.type = .directional
        sl.color = UIColor(red: 0.4, green: 0.5, blue: 1.0, alpha: 1)
        sl.intensity = 1200
        sl.castsShadow = true
        sl.shadowMode = .forward // Deferred a veces falla en simulador
        sl.shadowColor = UIColor(white: 0, alpha: 0.8)
        sl.shadowRadius = 5
        sl.shadowSampleCount = 16
        sl.shadowMapSize = CGSize(width: 2048, height: 2048)
        sl.orthographicScale = 40
        sun.light = sl
        sun.eulerAngles = SCNVector3(-Float.pi / 2.5, Float.pi / 4, 0)
        scene.rootNode.addChildNode(sun)

        // Suelo (Plane normal, cambiaremos material en transición)
        let road = SCNPlane(width: 7.2, height: 400)
        let rm = SCNMaterial()
        rm.lightingModel = .physicallyBased
        rm.diffuse.contents = UIColor(red: 0.01, green: 0.01, blue: 0.03, alpha: 1)
        rm.roughness.contents = 0.8
        rm.metalness.contents = 0.1
        rm.emission.contents = Art.lanes()
        rm.emission.intensity = 0.6
        road.materials = [rm]
        let roadNode = SCNNode(geometry: road)
        roadNode.eulerAngles.x = -Float.pi / 2
        roadNode.position = SCNVector3(0, 0, -190)
        scene.rootNode.addChildNode(roadNode)

        let floor = SCNPlane(width: 160, height: 400)
        let fm = SCNMaterial()
        fm.lightingModel = .physicallyBased
        fm.diffuse.contents = UIColor(red: 0.01, green: 0.005, blue: 0.03, alpha: 1)
        fm.roughness.contents = 0.8
        floor.materials = [fm]
        let floorNode = SCNNode(geometry: floor)
        floorNode.eulerAngles.x = -Float.pi / 2
        floorNode.position = SCNVector3(0, -0.03, -190)
        scene.rootNode.addChildNode(floorNode)

        // Barandillas
        let railGeo = SCNBox(width: 0.15, height: 0.3, length: 400, chamferRadius: 0)
        let left = SCNNode(geometry: railGeo.copy() as? SCNGeometry)
        left.geometry?.materials = [Art.neon(UIColor(red: 0.1, green: 0.9, blue: 1.0, alpha: 1))]
        left.position = SCNVector3(-3.7, 0.15, -190)
        scene.rootNode.addChildNode(left)
        let right = SCNNode(geometry: railGeo.copy() as? SCNGeometry)
        right.geometry?.materials = [Art.neon(UIColor(red: 1.0, green: 0.2, blue: 0.8, alpha: 1))]
        right.position = SCNVector3(3.7, 0.15, -190)
        scene.rootNode.addChildNode(right)

        // Rayas velocidad
        let stripeGeo = SCNBox(width: 7.2, height: 0.02, length: 0.12, chamferRadius: 0)
        stripeGeo.materials = [Art.neon(UIColor(red: 0.05, green: 0.45, blue: 0.6, alpha: 1))]
        for i in 0..<40 {
            let s = SCNNode(geometry: stripeGeo)
            s.position = SCNVector3(0, 0.03, 4 - Float(i) * 4)
            scene.rootNode.addChildNode(s)
            stripes.append(s)
        }

        // Edificios
        var winMats: [SCNMaterial] = []
        for _ in 0..<4 {
            let m = SCNMaterial()
            m.lightingModel = .physicallyBased
            m.diffuse.contents = UIColor(red: 0.04, green: 0.04, blue: 0.08, alpha: 1)
            m.emission.contents = Art.windows()
            m.emission.intensity = 1.3
            m.metalness.contents = 0.3
            m.roughness.contents = 0.6
            winMats.append(m)
        }
        for i in 0..<16 {
            for side in ["L", "R"] {
                let box = SCNBox(width: 1, height: 1, length: 1, chamferRadius: 0)
                box.materials = [winMats.randomElement()!]
                let b = SCNNode(geometry: box)
                b.name = side
                placeBuilding(b, z: 10 - Float(i) * 10 - Float.random(in: 0...3))
                scene.rootNode.addChildNode(b)
                buildings.append(b)
            }
        }

        // Jugador
        let sphere = SCNSphere(radius: 0.5)
        sphere.segmentCount = 64
        let pm = SCNMaterial()
        pm.lightingModel = .physicallyBased
        pm.diffuse.contents = UIColor(red: 0.1, green: 0.15, blue: 0.2, alpha: 1)
        pm.emission.contents = UIColor(red: 0.1, green: 0.9, blue: 1.0, alpha: 1)
        pm.emission.intensity = 0.3
        pm.metalness.contents = 1.0
        pm.roughness.contents = 0.15
        pm.lightingEnvironment.contents = Art.sky()
        pm.lightingEnvironment.intensity = 2.0
        sphere.materials = [pm]
        ball.geometry = sphere
        player.addChildNode(ball)

        let torus = SCNTorus(ringRadius: 0.75, pipeRadius: 0.035)
        torus.materials = [Art.neon(UIColor(red: 1.0, green: 0.2, blue: 0.85, alpha: 1))]
        let ringTilt = SCNNode(geometry: torus)
        ringTilt.eulerAngles.x = 0.5
        ringNode.addChildNode(ringTilt)
        ringNode.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 1.4)))
        player.addChildNode(ringNode)

        let pl = SCNNode()
        let plight = SCNLight()
        plight.type = .omni
        plight.color = UIColor(red: 0.2, green: 0.9, blue: 1.0, alpha: 1)
        plight.intensity = 700
        plight.attenuationStartDistance = 1
        plight.attenuationEndDistance = 14
        pl.light = plight
        pl.position = SCNVector3(0, 1.2, 0)
        player.addChildNode(pl)

        let trailNode = SCNNode()
        trailNode.position = SCNVector3(0, 0, 0.4)
        trail.particleImage = softDot
        trailNode.addParticleSystem(trail)
        player.addChildNode(trailNode)

        player.position = SCNVector3(0, 0.5, 0)
        scene.rootNode.addChildNode(player)
        trail.birthRate = 0
    }

    private func placeBuilding(_ b: SCNNode, z: Float) {
        let w = Float.random(in: 3...5)
        let h = Float.random(in: 8...28)
        let d = Float.random(in: 4...7)
        let side: Float = (b.name == "L") ? -1 : 1
        b.scale = SCNVector3(w, h, d)
        b.position = SCNVector3(side * (6.5 + w / 2 + Float.random(in: 0...2.5)), h / 2, z)
    }

    // MARK: UI & HUD
    private func buildHUD() {
        scoreLabel.font = UIFont.monospacedSystemFont(ofSize: 22, weight: .heavy)
        scoreLabel.textColor = .white
        scoreLabel.layer.shadowColor = UIColor.cyan.cgColor
        scoreLabel.layer.shadowRadius = 6
        scoreLabel.layer.shadowOpacity = 0.9
        scoreLabel.layer.shadowOffset = .zero
        scoreLabel.text = "0 m   ◆ 0"
        scoreLabel.translatesAutoresizingMaskIntoConstraints = false
        scoreLabel.isHidden = true // Oculto en el lobby
        view.addSubview(scoreLabel)

        messageLabel.numberOfLines = 0
        messageLabel.textAlignment = .center
        messageLabel.textColor = .white
        messageLabel.layer.shadowColor = UIColor.magenta.cgColor
        messageLabel.layer.shadowRadius = 8
        messageLabel.layer.shadowOpacity = 0.9
        messageLabel.layer.shadowOffset = .zero
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.isHidden = true
        view.addSubview(messageLabel)

        NSLayoutConstraint.activate([
            scoreLabel.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 20),
            scoreLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            messageLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -40),
            messageLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            messageLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }

    private func setupLobby() {
        lobbyTitleLabel.text = "NEON\nRUNNER"
        lobbyTitleLabel.numberOfLines = 2
        lobbyTitleLabel.textAlignment = .center
        lobbyTitleLabel.font = UIFont.systemFont(ofSize: 64, weight: .black)
        lobbyTitleLabel.textColor = .white
        lobbyTitleLabel.layer.shadowColor = UIColor.cyan.cgColor
        lobbyTitleLabel.layer.shadowRadius = 20
        lobbyTitleLabel.layer.shadowOpacity = 1.0
        lobbyTitleLabel.layer.shadowOffset = .zero
        lobbyTitleLabel.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(lobbyTitleLabel)
        
        playButton.setTitle("INICIAR", for: .normal)
        playButton.titleLabel?.font = UIFont.systemFont(ofSize: 28, weight: .bold)
        playButton.setTitleColor(.cyan, for: .normal)
        playButton.layer.borderColor = UIColor.cyan.cgColor
        playButton.layer.borderWidth = 3
        playButton.layer.cornerRadius = 15
        playButton.backgroundColor = UIColor.black.withAlphaComponent(0.5)
        playButton.addTarget(self, action: #selector(startGameFromLobby), for: .touchUpInside)
        playButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(playButton)
        
        NSLayoutConstraint.activate([
            lobbyTitleLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            lobbyTitleLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 80),
            playButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            playButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -80),
            playButton.widthAnchor.constraint(equalToConstant: 200),
            playButton.heightAnchor.constraint(equalToConstant: 60)
        ])
        
        UIView.animate(withDuration: 1.5, delay: 0, options: [.repeat, .autoreverse], animations: {
            self.playButton.transform = CGAffineTransform(scaleX: 1.05, y: 1.05)
        })
    }

    private func setMessage(title: String, body: String) {
        let t = NSMutableAttributedString(
            string: title + "\n\n",
            attributes: [.font: UIFont.systemFont(ofSize: 38, weight: .black), .foregroundColor: UIColor.white])
        t.append(NSAttributedString(
            string: body,
            attributes: [.font: UIFont.systemFont(ofSize: 17, weight: .semibold),
                         .foregroundColor: UIColor(white: 0.92, alpha: 1)]))
        messageLabel.attributedText = t
        messageLabel.isHidden = false
    }

    // MARK: Acciones de UI
    @objc private func startGameFromLobby() {
        guard currentState == .lobby else { return }
        currentState = .playing
        
        UIView.animate(withDuration: 0.5, animations: {
            self.lobbyTitleLabel.alpha = 0
            self.playButton.alpha = 0
            self.playButton.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        }) { _ in
            self.lobbyTitleLabel.isHidden = true
            self.playButton.isHidden = true
        }
        
        let moveCam = SCNAction.move(to: gameCameraPos, duration: 1.5)
        moveCam.timingMode = .easeInEaseOut
        let tiltCam = SCNAction.rotateTo(x: CGFloat(-0.24), y: 0, z: 0, duration: 1.5)
        tiltCam.timingMode = .easeInEaseOut
        
        cameraRig.runAction(moveCam)
        cameraNode.runAction(tiltCam)
        
        activateRealisticGraphics()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            self.resetGame()
        }
    }

    private func activateRealisticGraphics() {
        guard let cam = cameraNode.camera else { return }
        cam.bloomIntensity = 1.2
        cam.bloomThreshold = 0.7
        cam.motionBlurIntensity = 0.6
        
        scene.rootNode.enumerateChildNodes { (node, _) in
            if let light = node.light, light.type == .directional {
                light.shadowMode = .deferred
                light.shadowMapSize = CGSize(width: 2048, height: 2048)
            }
            if let geometry = node.geometry as? SCNPlane, geometry.width == 7.2 {
                if let material = geometry.firstMaterial {
                    material.roughness.contents = 0.1
                    material.metalness.contents = 0.8
                    material.emission.intensity = 0.8
                }
            }
        }
        
        ball.geometry?.firstMaterial?.metalness.contents = 1.0
        ball.geometry?.firstMaterial?.roughness.contents = 0.05
        
        scene.fogStartDistance = 20
        scene.fogEndDistance = 150
        scene.fogDensityExponent = 2.0
    }

    private func showGameOver() {
        currentState = .gameOver
        let m = Int(score)
        let c = coinCount
        let best = max(UserDefaults.standard.integer(forKey: "best"), m)
        UserDefaults.standard.set(best, forKey: "best")
        
        DispatchQueue.main.async {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            self.scoreLabel.text = "\(m) m   ◆ \(c)"
            self.setMessage(title: "¡CHOCASTE!",
                            body: "\(m) m  ·  ◆ \(c)\nMejor: \(best) m\n\nToca para reintentar")
        }
    }

    // MARK: Gestos
    private func buildGestures() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(onTap))
        view.addGestureRecognizer(tap)
        for dir in [UISwipeGestureRecognizer.Direction.left, .right, .up] {
            let s = UISwipeGestureRecognizer(target: self, action: #selector(onSwipe(_:)))
            s.direction = dir
            view.addGestureRecognizer(s)
        }
    }

    @objc private func onTap() {
        if currentState == .gameOver && CACurrentMediaTime() - crashTime > 0.7 {
            startRequested = true
        }
    }

    @objc private func onSwipe(_ g: UISwipeGestureRecognizer) {
        if currentState != .playing { return }
        if !alive { return }
        
        switch g.direction {
        case .left: pendingMove = -1
        case .right: pendingMove = 1
        case .up: jumpRequested = true
        default: break
        }
    }

    // MARK: Bucle principal
    func renderer(_ renderer: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        var dt: Float = 0
        if lastTime != 0 { dt = min(Float(time - lastTime), 0.05) }
        lastTime = time

        if currentState == .lobby {
            let t = Float(time)
            cameraRig.position.x = sin(t * 0.5) * 0.5
            cameraRig.position.y = menuCameraPos.y + cos(t * 0.8) * 0.1
            player.eulerAngles.y += 0.5 * dt
            
        } else if currentState == .playing {
            if startRequested {
                startRequested = false
                resetGame()
            }
            if alive { updateGame(dt) }
            scrollWorld(dt)

            cameraRig.position.x += (player.position.x * 0.5 - cameraRig.position.x) * min(1, 5 * dt)
            if alive {
                cameraNode.camera?.fieldOfView = CGFloat(68 + (speed - 14) * 0.5)
            }
        } else if currentState == .gameOver {
            // Mundo congelado
        }
    }

    private func scrollWorld(_ dt: Float) {
        let m: Float = (currentState == .playing && alive) ? speed : 0
        for s in stripes {
            s.position.z += m * dt
            if s.position.z > 8 { s.position.z -= stripeSpan }
        }
        for b in buildings {
            b.position.z += m * dt
            if b.position.z > 12 { placeBuilding(b, z: b.position.z - buildSpan) }
        }
    }

    private func resetGame() {
        obstacles.forEach { $0.node.removeFromParentNode() }
        coins.forEach { $0.node.removeFromParentNode() }
        obstacles.removeAll()
        coins.removeAll()
        score = 0
        coinCount = 0
        speed = 14
        lane = 0
        velocityY = 0
        onGround = true
        pendingMove = 0
        jumpRequested = false
        player.position = SCNVector3(0, 0.5, 0)
        player.eulerAngles.z = 0
        player.eulerAngles.y = 0 // Reset rotación lobby
        ball.isHidden = false
        ringNode.isHidden = false
        trail.birthRate = 160
        distSinceSpawn = 0
        nextGap = 20
        shownScore = -1
        alive = true
        currentState = .playing
        
        cameraNode.removeAllActions()
        cameraNode.eulerAngles = SCNVector3(-0.24, 0, 0)
        cameraRig.position = gameCameraPos
        
        DispatchQueue.main.async { 
            self.messageLabel.isHidden = true
            self.scoreLabel.isHidden = false
        }
    }

    private func updateGame(_ dt: Float) {
        if pendingMove != 0 {
            lane = max(-1, min(1, lane + pendingMove))
            pendingMove = 0
        }
        if jumpRequested {
            if onGround {
                velocityY = 11.5 // Salto mejorado para esquivar
                onGround = false
            }
            jumpRequested = false
        }

        speed = 14 + min(18, score / 120)
        score += speed * dt

        let targetX = Float(lane) * laneWidth
        let dx = targetX - player.position.x
        player.position.x += dx * min(1, 14 * dt)
        player.eulerAngles.z = -dx * 0.12

        if !onGround {
            velocityY -= 28 * dt // Gravedad ajustada
            player.position.y += velocityY * dt
            if player.position.y <= 0.5 {
                player.position.y = 0.5
                velocityY = 0
                onGround = true
            }
        }
        ball.eulerAngles.x -= speed * dt * 2

        distSinceSpawn += speed * dt
        if distSinceSpawn >= nextGap {
            distSinceSpawn = 0
            nextGap = Float.random(in: 10...16)
            spawnPattern()
        }

        var keepO: [Item] = []
        for o in obstacles {
            o.node.position.z += speed * dt
            let p = o.node.position
            if abs(p.z) < o.halfD + 0.4
                && abs(p.x - player.position.x) < o.halfW + 0.38
                && (player.position.y - 0.5) < o.height {
                crash()
                return
            }
            if p.z > 8 {
                o.node.removeFromParentNode()
            } else {
                keepO.append(o)
            }
        }
        obstacles = keepO

        var keepC: [Item] = []
        for c in coins {
            c.node.position.z += speed * dt
            let p = c.node.position
            if abs(p.z) < 0.9 && abs(p.x - player.position.x) < 1.0 && abs(p.y - player.position.y) < 1.2 {
                coinCount += 1
                burst(at: p, color: UIColor(red: 1.0, green: 0.85, blue: 0.2, alpha: 1), rate: 600, velocity: 4, life: 0.5)
                c.node.removeFromParentNode()
                DispatchQueue.main.async { self.impact.impactOccurred() }
                continue
            }
            if p.z > 8 {
                c.node.removeFromParentNode()
                continue
            }
            keepC.append(c)
        }
        coins = keepC

        let m = Int(score)
        let c = coinCount
        if m != shownScore || c != shownCoins {
            shownScore = m
            shownCoins = c
            DispatchQueue.main.async { self.scoreLabel.text = "\(m) m   ◆ \(c)" }
        }
    }

    private func spawnPattern() {
        let z: Float = -120
        let lanes = [-1, 0, 1].shuffled()
        let count = Int.random(in: 1...2)
        for i in 0..<count {
            addObstacle(lane: lanes[i], z: z, tall: Bool.random())
        }
        if count < 3, Int.random(in: 0..<100) < 70 {
            let free = lanes[count]
            for k in 0..<5 {
                addCoin(lane: free, z: z - Float(k) * 2.4)
            }
        }
    }

    private func addObstacle(lane l: Int, z: Float, tall: Bool) {
        let h: Float = tall ? 2.4 : 0.9
        let n = SCNNode(geometry: tall ? tallGeo : lowGeo)
        n.position = SCNVector3(Float(l) * laneWidth, h / 2, z)
        scene.rootNode.addChildNode(n)
        obstacles.append(Item(node: n, halfW: 1.0, halfD: tall ? 0.6 : 0.5, height: h))
    }

    private func addCoin(lane l: Int, z: Float) {
        let holder = SCNNode()
        let disc = SCNNode(geometry: coinGeo)
        disc.eulerAngles.x = .pi / 2
        holder.addChildNode(disc)
        holder.position = SCNVector3(Float(l) * laneWidth, 1.0, z)
        holder.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 1.1)))
        scene.rootNode.addChildNode(holder)
        coins.append(Item(node: holder, halfW: 0.4, halfD: 0.4, height: 0.8))
    }

    private func crash() {
        alive = false
        crashTime = CACurrentMediaTime()
        ball.isHidden = true
        ringNode.isHidden = true
        trail.birthRate = 0
        burst(at: player.position, color: UIColor(red: 1.0, green: 0.35, blue: 0.2, alpha: 1),
              rate: 2500, velocity: 9, life: 1.0)
        burst(at: player.position, color: UIColor(red: 0.2, green: 0.9, blue: 1.0, alpha: 1),
              rate: 1200, velocity: 6, life: 1.2)

        let shake = SCNAction.sequence([
            .move(by: SCNVector3(0.35, 0.2, 0), duration: 0.04),
            .move(by: SCNVector3(-0.7, -0.4, 0), duration: 0.06),
            .move(by: SCNVector3(0.6, 0.3, 0), duration: 0.06),
            .move(by: SCNVector3(-0.4, -0.1, 0), duration: 0.06),
            .move(by: SCNVector3(0.15, 0.0, 0), duration: 0.06)
        ])
        cameraNode.runAction(shake)
        
        showGameOver()
    }

    private func burst(at pos: SCNVector3, color: UIColor, rate: CGFloat, velocity: CGFloat, life: CGFloat) {
        let ps = SCNParticleSystem()
        ps.particleImage = softDot
        ps.birthRate = rate
        ps.emissionDuration = 0.12
        ps.loops = false
        ps.particleLifeSpan = life
        ps.particleLifeSpanVariation = life * 0.5
        ps.particleSize = 0.22
        ps.particleSizeVariation = 0.15
        ps.particleColor = color
        ps.particleColorVariation = SCNVector4(0.2, 0.2, 0.2, 0)
        ps.emitterShape = SCNSphere(radius: 0.3)
        ps.spreadingAngle = 180
        ps.emittingDirection = SCNVector3(0, 1, 0)
        ps.particleVelocity = velocity
        ps.particleVelocityVariation = velocity * 0.5
        ps.acceleration = SCNVector3(0, -6, 0)
        ps.blendMode = .additive
        ps.isLightingEnabled = false
        let node = SCNNode()
        node.position = pos
        node.addParticleSystem(ps)
        scene.rootNode.addChildNode(node)
        node.runAction(.sequence([.wait(duration: 2.5), .removeFromParentNode()]))
    }
}
