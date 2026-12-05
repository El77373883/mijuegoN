
import UIKit
import SceneKit

// MARK: - APP
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = GameViewController()
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

// MARK: - ARTE PROCEDURAL
enum Art {

    static func sky() -> UIImage {
        let size = CGSize(width: 4, height: 512)

        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [
                UIColor(red: 0.01, green: 0, blue: 0.06, alpha: 1).cgColor,
                UIColor(red: 0.45, green: 0.06, blue: 0.42, alpha: 1).cgColor,
                UIColor(red: 0.12, green: 0.03, blue: 0.22, alpha: 1).cgColor
            ] as CFArray

            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 0.48, 0.62]
            )!

            ctx.cgContext.drawLinearGradient(
                gradient,
                start: .zero,
                end: CGPoint(x: 0, y: 512),
                options: []
            )
        }
    }

    static func softDot() -> UIImage {
        let size = CGSize(width: 64, height: 64)

        return UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [
                UIColor.white.cgColor,
                UIColor.white.withAlphaComponent(0).cgColor
            ] as CFArray

            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 1]
            )!

            let center = CGPoint(x: 32, y: 32)

            ctx.cgContext.drawRadialGradient(
                gradient,
                startCenter: center,
                startRadius: 0,
                endCenter: center,
                endRadius: 32,
                options: []
            )
        }
    }

    static func lanes() -> UIImage {
        let size = CGSize(width: 512, height: 64)

        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            UIColor(red: 0.1, green: 0.8, blue: 1, alpha: 0.9).setFill()
            ctx.fill(CGRect(x: 168, y: 0, width: 5, height: 64))
            ctx.fill(CGRect(x: 339, y: 0, width: 5, height: 64))
        }
    }

    static func windows() -> UIImage {
        let palette: [UIColor] = [
            UIColor(red: 0.1, green: 0.9, blue: 1, alpha: 1),
            UIColor(red: 1, green: 0.2, blue: 0.8, alpha: 1),
            UIColor(red: 1, green: 0.7, blue: 0.2, alpha: 1),
            UIColor(red: 0.6, green: 0.35, blue: 1, alpha: 1)
        ]

        let main = palette.randomElement()!
        let size = CGSize(width: 128, height: 640)

        return UIGraphicsImageRenderer(size: size).image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            for row in 0..<40 {
                for col in 0..<8 {
                    if Int.random(in: 0..<100) < 36 {
                        let color = Int.random(in: 0..<100) < 80
                            ? main
                            : palette.randomElement()!

                        color.setFill()

                        ctx.fill(
                            CGRect(
                                x: col * 16 + 3,
                                y: row * 16 + 3,
                                width: 10,
                                height: 10
                            )
                        )
                    }
                }
            }
        }
    }

    static func glow(_ color: UIColor, intensity: CGFloat = 1.5) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = UIColor(white: 0.05, alpha: 1)
        material.emission.contents = color
        material.emission.intensity = intensity
        material.metalness.contents = 0.6
        material.roughness.contents = 0.3
        return material
    }

    static func neon(_ color: UIColor) -> SCNMaterial {
        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = color
        return material
    }

    static func trail() -> SCNParticleSystem {
        let ps = SCNParticleSystem()

        ps.birthRate = 120
        ps.particleLifeSpan = 0.8
        ps.particleLifeSpanVariation = 0.3
        ps.particleSize = 0.15
        ps.particleSizeVariation = 0.1
        ps.particleColor = UIColor(red: 0, green: 1, blue: 0.8, alpha: 1)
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
        fade.fromValue = 1
        fade.toValue = 0
        fade.duration = 1

        ps.propertyControllers = [
            .opacity: SCNParticlePropertyController(animation: fade)
        ]

        return ps
    }
}

// MARK: - OBJETOS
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

// MARK: - JUEGO PRINCIPAL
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
        let g = SCNBox(width: 2, height: 2.4, length: 1.2, chamferRadius: 0.08)
        g.materials = [
            Art.glow(
                UIColor(red: 1, green: 0.12, blue: 0.3, alpha: 1),
                intensity: 1.6
            )
        ]
        return g
    }()

    private let lowGeo: SCNBox = {
        let g = SCNBox(width: 2, height: 0.9, length: 1, chamferRadius: 0.08)
        g.materials = [
            Art.glow(
                UIColor(red: 1, green: 0.6, blue: 0.1, alpha: 1),
                intensity: 1.6
            )
        ]
        return g
    }()

    private let coinGeo: SCNCylinder = {
        let g = SCNCylinder(radius: 0.38, height: 0.08)
        g.materials = [
            Art.glow(
                UIColor(red: 1, green: 0.82, blue: 0.15, alpha: 1),
                intensity: 1.8
            )
        ]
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

    // Cámara
    private let menuCameraPos = SCNVector3(0, 2, 5)
    private let gameCameraPos = SCNVector3(0, 2.8, 7)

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

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        .portrait
    }

    // MARK: CICLO DE VIDA
    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .black

        scnView.frame = view.bounds
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scnView.scene = scene
        scnView.delegate = self
        scnView.isPlaying = true
        scnView.rendersContinuously = true

        // Objetivo de 120 FPS en dispositivos compatibles.
        scnView.preferredFramesPerSecond = 120

        scnView.antialiasingMode = .multisampling4X
        scnView.backgroundColor = .black

        // Iluminación global corregida.
        scene.lightingEnvironment.contents = Art.sky()
        scene.lightingEnvironment.intensity = 2.0

        view.addSubview(scnView)

        buildScene()
        buildHUD()
        setupLobby()
        buildGestures()

        impact.prepare()
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        scnView.isPlaying = false
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        scnView.isPlaying = true
    }

    // MARK: ESCENA
    private func buildScene() {

        scene.background.contents = Art.sky()

        // Cámara
        let cam = SCNCamera()

        cam.zNear = 0.5
        cam.zFar = 300
        cam.fieldOfView = 60

        cam.wantsHDR = true
        cam.bloomIntensity = 0.5
        cam.bloomThreshold = 0.9
        cam.vignettingIntensity = 0.8
        cam.vignettingPower = 1.5
        cam.saturation = 1.1
        cam.contrast = 0.2
        cam.wantsExposureAdaptation = true

        cameraNode.camera = cam
        cameraNode.eulerAngles.x = -0.1

        cameraRig.position = menuCameraPos
        cameraRig.addChildNode(cameraNode)

        scene.rootNode.addChildNode(cameraRig)

        // Luz ambiental
        let ambient = SCNNode()
        let ambientLight = SCNLight()

        ambientLight.type = .ambient
        ambientLight.color = UIColor(
            red: 0.05,
            green: 0.02,
            blue: 0.1,
            alpha: 1
        )
        ambientLight.intensity = 300

        ambient.light = ambientLight
        scene.rootNode.addChildNode(ambient)

        // Luz direccional
        let sun = SCNNode()
        let sunLight = SCNLight()

        sunLight.type = .directional
        sunLight.color = UIColor(
            red: 0.4,
            green: 0.5,
            blue: 1,
            alpha: 1
        )

        sunLight.intensity = 1200
        sunLight.castsShadow = true
        sunLight.shadowMode = .forward
        sunLight.shadowColor = UIColor(white: 0, alpha: 0.8)
        sunLight.shadowRadius = 5
        sunLight.shadowSampleCount = 16
        sunLight.shadowMapSize = CGSize(width: 2048, height: 2048)
        sunLight.orthographicScale = 40

        sun.light = sunLight
        sun.eulerAngles = SCNVector3(
            -Float.pi / 2.5,
            Float.pi / 4,
            0
        )

        scene.rootNode.addChildNode(sun)

        // Carretera
        let road = SCNPlane(width: 7.2, height: 400)

        let roadMaterial = SCNMaterial()
        roadMaterial.lightingModel = .physicallyBased
        roadMaterial.diffuse.contents = UIColor(
            red: 0.01,
            green: 0.01,
            blue: 0.03,
            alpha: 1
        )
        roadMaterial.roughness.contents = 0.8
        roadMaterial.metalness.contents = 0.1
        roadMaterial.emission.contents = Art.lanes()
        roadMaterial.emission.intensity = 0.6

        road.materials = [roadMaterial]

        let roadNode = SCNNode(geometry: road)
        roadNode.eulerAngles.x = -Float.pi / 2
        roadNode.position = SCNVector3(0, 0, -190)

        scene.rootNode.addChildNode(roadNode)

        // Suelo
        let floor = SCNPlane(width: 160, height: 400)

        let floorMaterial = SCNMaterial()
        floorMaterial.lightingModel = .physicallyBased
        floorMaterial.diffuse.contents = UIColor(
            red: 0.01,
            green: 0.005,
            blue: 0.03,
            alpha: 1
        )
        floorMaterial.roughness.contents = 0.8

        floor.materials = [floorMaterial]

        let floorNode = SCNNode(geometry: floor)
        floorNode.eulerAngles.x = -Float.pi / 2
        floorNode.position = SCNVector3(0, -0.03, -190)

        scene.rootNode.addChildNode(floorNode)

        // Barandillas
        let railGeo = SCNBox(
            width: 0.15,
            height: 0.3,
            length: 400,
            chamferRadius: 0
        )

        let left = SCNNode(geometry: railGeo.copy() as? SCNGeometry)
        left.geometry?.materials = [
            Art.neon(UIColor(red: 0.1, green: 0.9, blue: 1, alpha: 1))
        ]
        left.position = SCNVector3(-3.7, 0.15, -190)

        scene.rootNode.addChildNode(left)

        let right = SCNNode(geometry: railGeo.copy() as? SCNGeometry)
        right.geometry?.materials = [
            Art.neon(UIColor(red: 1, green: 0.2, blue: 0.8, alpha: 1))
        ]
        right.position = SCNVector3(3.7, 0.15, -190)

        scene.rootNode.addChildNode(right)

        // Rayas de velocidad
        let stripeGeo = SCNBox(
            width: 7.2,
            height: 0.02,
            length: 0.12,
            chamferRadius: 0
        )

        stripeGeo.materials = [
            Art.neon(UIColor(red: 0.05, green: 0.45, blue: 0.6, alpha: 1))
        ]

        for i in 0..<40 {
            let stripe = SCNNode(geometry: stripeGeo)
            stripe.position = SCNVector3(
                0,
                0.03,
                4 - Float(i) * 4
            )

            scene.rootNode.addChildNode(stripe)
            stripes.append(stripe)
        }

        // Edificios
        var windowMaterials: [SCNMaterial] = []

        for _ in 0..<4 {
            let material = SCNMaterial()

            material.lightingModel = .physicallyBased
            material.diffuse.contents = UIColor(
                red: 0.04,
                green: 0.04,
                blue: 0.08,
                alpha: 1
            )
            material.emission.contents = Art.windows()
            material.emission.intensity = 1.3
            material.metalness.contents = 0.3
            material.roughness.contents = 0.6

            windowMaterials.append(material)
        }

        for i in 0..<16 {
            for side in ["L", "R"] {
                let box = SCNBox(
                    width: 1,
                    height: 1,
                    length: 1,
                    chamferRadius: 0
                )

                box.materials = [windowMaterials.randomElement()!]

                let building = SCNNode(geometry: box)
                building.name = side

                placeBuilding(
                    building,
                    z: 10 - Float(i) * 10 - Float.random(in: 0...3)
                )

                scene.rootNode.addChildNode(building)
                buildings.append(building)
            }
        }

        // Jugador
        let sphere = SCNSphere(radius: 0.5)
        sphere.segmentCount = 64

        let playerMaterial = SCNMaterial()
        playerMaterial.lightingModel = .physicallyBased
        playerMaterial.diffuse.contents = UIColor(
            red: 0.1,
            green: 0.15,
            blue: 0.2,
            alpha: 1
        )
        playerMaterial.emission.contents = UIColor(
            red: 0.1,
            green: 0.9,
            blue: 1,
            alpha: 1
        )
        playerMaterial.emission.intensity = 0.3
        playerMaterial.metalness.contents = 1.0
        playerMaterial.roughness.contents = 0.15

        // IMPORTANTE: lightingEnvironment pertenece a SCNScene,
        // no a SCNMaterial.
        scene.lightingEnvironment.contents = Art.sky()
        scene.lightingEnvironment.intensity = 2.0

        sphere.materials = [playerMaterial]

        ball.geometry = sphere
        player.addChildNode(ball)

        // Anillo
        let torus = SCNTorus(
            ringRadius: 0.75,
            pipeRadius: 0.035
        )

        torus.materials = [
            Art.neon(UIColor(red: 1, green: 0.2, blue: 0.85, alpha: 1))
        ]

        let ringTilt = SCNNode(geometry: torus)
        ringTilt.eulerAngles.x = 0.5

        ringNode.addChildNode(ringTilt)

        ringNode.runAction(
            .repeatForever(
                .rotateBy(
                    x: 0,
                    y: .pi * 2,
                    z: 0,
                    duration: 1.4
                )
            )
        )

        player.addChildNode(ringNode)

        // Luz del jugador
        let playerLightNode = SCNNode()
        let playerLight = SCNLight()

        playerLight.type = .omni
        playerLight.color = UIColor(
            red: 0.2,
            green: 0.9,
            blue: 1,
            alpha: 1
        )
        playerLight.intensity = 700
        playerLight.attenuationStartDistance = 1
        playerLight.attenuationEndDistance = 14

        playerLightNode.light = playerLight
        playerLightNode.position = SCNVector3(0, 1.2, 0)

        player.addChildNode(playerLightNode)

        // Partículas
        let trailNode = SCNNode()
        trailNode.position = SCNVector3(0, 0, 0.4)

        trail.particleImage = softDot
        trailNode.addParticleSystem(trail)

        player.addChildNode(trailNode)

        player.position = SCNVector3(0, 0.5, 0)

        scene.rootNode.addChildNode(player)

        trail.birthRate = 0
    }

    // MARK: EDIFICIOS
    private func placeBuilding(_ building: SCNNode, z: Float) {

        let w = Float.random(in: 3...5)
        let h = Float.random(in: 8...28)
        let d = Float.random(in: 4...7)

        let side: Float = building.name == "L" ? -1 : 1

        building.scale = SCNVector3(w, h, d)

        building.position = SCNVector3(
            side * (6.5 + w / 2 + Float.random(in: 0...2.5)),
            h / 2,
            z
        )
    }

    // MARK: HUD
    private func buildHUD() {

        scoreLabel.font = UIFont.monospacedSystemFont(
            ofSize: 22,
            weight: .heavy
        )
        scoreLabel.textColor = .white
        scoreLabel.layer.shadowColor = UIColor.cyan.cgColor
        scoreLabel.layer.shadowRadius = 6
        scoreLabel.layer.shadowOpacity = 0.9
        scoreLabel.layer.shadowOffset = .zero
        scoreLabel.text = "0 m   ◆ 0"
        scoreLabel.translatesAutoresizingMaskIntoConstraints = false
        scoreLabel.isHidden = true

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
            scoreLabel.leadingAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.leadingAnchor,
                constant: 20
            ),

            scoreLabel.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 24
            ),

            messageLabel.centerYAnchor.constraint(
                equalTo: view.centerYAnchor,
                constant: -40
            ),

            messageLabel.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 24
            ),

            messageLabel.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -24
            )
        ])
    }

    // MARK: LOBBY
    private func setupLobby() {

        lobbyTitleLabel.text = "NEON\nRUNNER"
        lobbyTitleLabel.numberOfLines = 2
        lobbyTitleLabel.textAlignment = .center
        lobbyTitleLabel.font = UIFont.systemFont(
            ofSize: 64,
            weight: .black
        )
        lobbyTitleLabel.textColor = .white
        lobbyTitleLabel.layer.shadowColor = UIColor.cyan.cgColor
        lobbyTitleLabel.layer.shadowRadius = 20
        lobbyTitleLabel.layer.shadowOpacity = 1
        lobbyTitleLabel.layer.shadowOffset = .zero
        lobbyTitleLabel.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(lobbyTitleLabel)

        playButton.setTitle("INICIAR", for: .normal)
        playButton.titleLabel?.font = UIFont.systemFont(
            ofSize: 28,
            weight: .bold
        )
        playButton.setTitleColor(.cyan, for: .normal)
        playButton.layer.borderColor = UIColor.cyan.cgColor
        playButton.layer.borderWidth = 3
        playButton.layer.cornerRadius = 15
        playButton.backgroundColor = UIColor.black.withAlphaComponent(0.5)

        playButton.addTarget(
            self,
            action: #selector(startGameFromLobby),
            for: .touchUpInside
        )

        playButton.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(playButton)

        NSLayoutConstraint.activate([
            lobbyTitleLabel.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),

            lobbyTitleLabel.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 80
            ),

            playButton.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),

            playButton.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -80
            ),

            playButton.widthAnchor.constraint(equalToConstant: 200),
            playButton.heightAnchor.constraint(equalToConstant: 60)
        ])

        UIView.animate(
            withDuration: 1.5,
            delay: 0,
            options: [.repeat, .autoreverse],
            animations: {
                self.playButton.transform = CGAffineTransform(
                    scaleX: 1.05,
                    y: 1.05
                )
            }
        )
    }

    private func setMessage(title: String, body: String) {

        let attributed = NSMutableAttributedString(
            string: title + "\n\n",
            attributes: [
                .font: UIFont.systemFont(ofSize: 38, weight: .black),
                .foregroundColor: UIColor.white
            ]
        )

        attributed.append(
            NSAttributedString(
                string: body,
                attributes: [
                    .font: UIFont.systemFont(
                        ofSize: 17,
                        weight: .semibold
                    ),
                    .foregroundColor: UIColor(white: 0.92, alpha: 1)
                ]
            )
        )

        messageLabel.attributedText = attributed
        messageLabel.isHidden = false
    }

    // MARK: INICIAR
    @objc private func startGameFromLobby() {

        guard currentState == .lobby else { return }

        currentState = .playing

        UIView.animate(
            withDuration: 0.5,
            animations: {
                self.lobbyTitleLabel.alpha = 0
                self.playButton.alpha = 0
                self.playButton.transform = CGAffineTransform(
                    scaleX: 0.8,
                    y: 0.8
                )
            },
            completion: { _ in
                self.lobbyTitleLabel.isHidden = true
                self.playButton.isHidden = true
            }
        )

        let moveCamera = SCNAction.move(
            to: gameCameraPos,
            duration: 1.5
        )

        moveCamera.timingMode = .easeInEaseOut

        let tiltCamera = SCNAction.rotateTo(
            x: CGFloat(-0.24),
            y: 0,
            z: 0,
            duration: 1.5
        )

        tiltCamera.timingMode = .easeInEaseOut

        cameraRig.runAction(moveCamera)
        cameraNode.runAction(tiltCamera)

        activateRealisticGraphics()

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self = self,
                  self.currentState == .playing else { return }

            self.resetGame()
        }
    }

    // MARK: GRÁFICOS
    private func activateRealisticGraphics() {

        guard let camera = cameraNode.camera else { return }

        camera.bloomIntensity = 1.2
        camera.bloomThreshold = 0.7
        camera.motionBlurIntensity = 0.6

        scene.rootNode.enumerateChildNodes { node, _ in

            if let light = node.light,
               light.type == .directional {

                light.shadowMode = .deferred
                light.shadowMapSize = CGSize(
                    width: 2048,
                    height: 2048
                )
            }

            if let geometry = node.geometry as? SCNPlane,
               geometry.width == 7.2,
               let material = geometry.firstMaterial {

                material.roughness.contents = 0.1
                material.metalness.contents = 0.8
                material.emission.intensity = 0.8
            }
        }

        ball.geometry?.firstMaterial?.metalness.contents = 1.0
        ball.geometry?.firstMaterial?.roughness.contents = 0.05

        scene.fogStartDistance = 20
        scene.fogEndDistance = 150
        scene.fogDensityExponent = 2.0
    }

    // MARK: GAME OVER
    private func showGameOver() {

        currentState = .gameOver

        let meters = Int(score)
        let collected = coinCount

        let best = max(
            UserDefaults.standard.integer(forKey: "best"),
            meters
        )

        UserDefaults.standard.set(best, forKey: "best")

        DispatchQueue.main.async {

            UINotificationFeedbackGenerator()
                .notificationOccurred(.error)

            self.scoreLabel.text = "\(meters) m   ◆ \(collected)"

            self.setMessage(
                title: "¡CHOCASTE!",
                body: "\(meters) m  ·  ◆ \(collected)\nMejor: \(best) m\n\nToca para reintentar"
            )
        }
    }

    // MARK: GESTOS
    private func buildGestures() {

        let tap = UITapGestureRecognizer(
            target: self,
            action: #selector(onTap)
        )

        // Evita cancelar los toques de los botones.
        tap.cancelsTouchesInView = false

        view.addGestureRecognizer(tap)

        for direction in [
            UISwipeGestureRecognizer.Direction.left,
            .right,
            .up
        ] {

            let swipe = UISwipeGestureRecognizer(
                target: self,
                action: #selector(onSwipe(_:))
            )

            swipe.direction = direction
            view.addGestureRecognizer(swipe)
        }
    }

    @objc private func onTap() {

        if currentState == .gameOver,
           CACurrentMediaTime() - crashTime > 0.7 {

            startRequested = true
        }
    }

    @objc private func onSwipe(_ gesture: UISwipeGestureRecognizer) {

        guard currentState == .playing, alive else { return }

        switch gesture.direction {

        case .left:
            pendingMove = -1

        case .right:
            pendingMove = 1

        case .up:
            jumpRequested = true

        default:
            break
        }
    }

    // MARK: BUCLE PRINCIPAL
    func renderer(
        _ renderer: SCNSceneRenderer,
        updateAtTime time: TimeInterval
    ) {

        var dt: Float = 0

        if lastTime != 0 {
            dt = min(Float(time - lastTime), 0.05)
        }

        lastTime = time

        if currentState == .lobby {

            let t = Float(time)

            cameraRig.position.x = sin(t * 0.5) * 0.5

            cameraRig.position.y =
                menuCameraPos.y + cos(t * 0.8) * 0.1

            player.eulerAngles.y += 0.5 * dt

        } else if currentState == .playing {

            if startRequested {
                startRequested = false
                resetGame()
            }

            if alive {
                updateGame(dt)
            }

            scrollWorld(dt)

            cameraRig.position.x +=
                (player.position.x * 0.5 - cameraRig.position.x)
                * min(1, 5 * dt)

            if alive {
                cameraNode.camera?.fieldOfView =
                    CGFloat(68 + (speed - 14) * 0.5)
            }
        }
    }

    // MARK: MUNDO EN MOVIMIENTO
    private func scrollWorld(_ dt: Float) {

        let movement: Float =
            (currentState == .playing && alive) ? speed : 0

        for stripe in stripes {

            stripe.position.z += movement * dt

            if stripe.position.z > 8 {
                stripe.position.z -= stripeSpan
            }
        }

        for building in buildings {

            building.position.z += movement * dt

            if building.position.z > 12 {
                placeBuilding(
                    building,
                    z: building.position.z - buildSpan
                )
            }
        }
    }

    // MARK: REINICIAR
    private func resetGame() {

        obstacles.forEach {
            $0.node.removeFromParentNode()
        }

        coins.forEach {
            $0.node.removeFromParentNode()
        }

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
        player.eulerAngles.y = 0

        ball.isHidden = false
        ringNode.isHidden = false

        trail.birthRate = 160

        distSinceSpawn = 0
        nextGap = 20

        shownScore = -1
        shownCoins = -1

        alive = true
        currentState = .playing

        cameraNode.removeAllActions()
        cameraRig.removeAllActions()

        cameraNode.eulerAngles = SCNVector3(-0.24, 0, 0)
        cameraRig.position = gameCameraPos

        cameraNode.camera?.fieldOfView = 68

        DispatchQueue.main.async {
            self.messageLabel.isHidden = true
            self.scoreLabel.isHidden = false
            self.scoreLabel.text = "0 m   ◆ 0"
        }
    }

    // MARK: ACTUALIZAR JUEGO
    private func updateGame(_ dt: Float) {

        // Cambiar carril
        if pendingMove != 0 {

            lane = max(-1, min(1, lane + pendingMove))
            pendingMove = 0
        }

        // Saltar
        if jumpRequested {

            if onGround {
                velocityY = 11.5
                onGround = false
            }

            jumpRequested = false
        }

        // Velocidad progresiva
        speed = 14 + min(18, score / 120)

        score += speed * dt

        // Movimiento lateral
        let targetX = Float(lane) * laneWidth
        let dx = targetX - player.position.x

        player.position.x += dx * min(1, 14 * dt)
        player.eulerAngles.z = -dx * 0.12

        // Física del salto
        if !onGround {

            velocityY -= 28 * dt
            player.position.y += velocityY * dt

            if player.position.y <= 0.5 {

                player.position.y = 0.5
                velocityY = 0
                onGround = true
            }
        }

        // Rotación de la esfera
        ball.eulerAngles.x -= speed * dt * 2

        // Generación de obstáculos
        distSinceSpawn += speed * dt

        if distSinceSpawn >= nextGap {

            distSinceSpawn = 0
            nextGap = Float.random(in: 10...16)

            spawnPattern()
        }

        // Colisiones con obstáculos
        var remainingObstacles: [Item] = []

        for obstacle in obstacles {

            obstacle.node.position.z += speed * dt

            let position = obstacle.node.position

            if abs(position.z) < obstacle.halfD + 0.4
                && abs(position.x - player.position.x) < obstacle.halfW + 0.38
                && (player.position.y - 0.5) < obstacle.height {

                crash()
                return
            }

            if position.z > 8 {
                obstacle.node.removeFromParentNode()
            } else {
                remainingObstacles.append(obstacle)
            }
        }

        obstacles = remainingObstacles

        // Monedas
        var remainingCoins: [Item] = []

        for coin in coins {

            coin.node.position.z += speed * dt

            let position = coin.node.position

            if abs(position.z) < 0.9
                && abs(position.x - player.position.x) < 1.0
                && abs(position.y - player.position.y) < 1.2 {

                coinCount += 1

                burst(
                    at: position,
                    color: UIColor(
                        red: 1,
                        green: 0.85,
                        blue: 0.2,
                        alpha: 1
                    ),
                    rate: 600,
                    velocity: 4,
                    life: 0.5
                )

                coin.node.removeFromParentNode()

                DispatchQueue.main.async {
                    self.impact.impactOccurred()
                }

                continue
            }

            if position.z > 8 {
                coin.node.removeFromParentNode()
                continue
            }

            remainingCoins.append(coin)
        }

        coins = remainingCoins

        // Actualizar HUD
        let meters = Int(score)
        let collected = coinCount

        if meters != shownScore || collected != shownCoins {

            shownScore = meters
            shownCoins = collected

            DispatchQueue.main.async {
                self.scoreLabel.text = "\(meters) m   ◆ \(collected)"
            }
        }
    }

    // MARK: GENERAR OBSTÁCULOS
    private func spawnPattern() {

        let z: Float = -120
        let lanes = [-1, 0, 1].shuffled()

        let count = Int.random(in: 1...2)

        for i in 0..<count {
            addObstacle(
                lane: lanes[i],
                z: z,
                tall: Bool.random()
            )
        }

        if count < 3,
           Int.random(in: 0..<100) < 70 {

            let freeLane = lanes[count]

            for k in 0..<5 {
                addCoin(
                    lane: freeLane,
                    z: z - Float(k) * 2.4
                )
            }
        }
    }

    private func addObstacle(
        lane: Int,
        z: Float,
        tall: Bool
    ) {

        let height: Float = tall ? 2.4 : 0.9

        let node = SCNNode(
            geometry: tall ? tallGeo : lowGeo
        )

        node.position = SCNVector3(
            Float(lane) * laneWidth,
            height / 2,
            z
        )

        scene.rootNode.addChildNode(node)

        obstacles.append(
            Item(
                node: node,
                halfW: 1.0,
                halfD: tall ? 0.6 : 0.5,
                height: height
            )
        )
    }

    // MARK: MONEDAS
    private func addCoin(lane: Int, z: Float) {

        let holder = SCNNode()

        let disc = SCNNode(geometry: coinGeo)
        disc.eulerAngles.x = .pi / 2

        holder.addChildNode(disc)

        holder.position = SCNVector3(
            Float(lane) * laneWidth,
            1.0,
            z
        )

        holder.runAction(
            .repeatForever(
                .rotateBy(
                    x: 0,
                    y: .pi * 2,
                    z: 0,
                    duration: 1.1
                )
            )
        )

        scene.rootNode.addChildNode(holder)

        coins.append(
            Item(
                node: holder,
                halfW: 0.4,
                halfD: 0.4,
                height: 0.8
            )
        )
    }

    // MARK: CHOQUE
    private func crash() {

        guard alive else { return }

        alive = false
        crashTime = CACurrentMediaTime()

        ball.isHidden = true
        ringNode.isHidden = true
        trail.birthRate = 0

        burst(
            at: player.position,
            color: UIColor(
                red: 1,
                green: 0.35,
                blue: 0.2,
                alpha: 1
            ),
            rate: 2500,
            velocity: 9,
            life: 1.0
        )

        burst(
            at: player.position,
            color: UIColor(
                red: 0.2,
                green: 0.9,
                blue: 1,
                alpha: 1
            ),
            rate: 1200,
            velocity: 6,
            life: 1.2
        )

        let shake = SCNAction.sequence([

            .move(by: SCNVector3(0.35, 0.2, 0), duration: 0.04),

            .move(by: SCNVector3(-0.7, -0.4, 0), duration: 0.06),

            .move(by: SCNVector3(0.6, 0.3, 0), duration: 0.06),

            .move(by: SCNVector3(-0.4, -0.1, 0), duration: 0.06),

            .move(by: SCNVector3(0.15, 0, 0), duration: 0.06)
        ])

        cameraNode.runAction(shake)

        showGameOver()
    }

    // MARK: PARTÍCULAS
    private func burst(
        at position: SCNVector3,
        color: UIColor,
        rate: CGFloat,
        velocity: CGFloat,
        life: CGFloat
    ) {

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
        ps.particleColorVariation = SCNVector4(
            0.2,
            0.2,
            0.2,
            0
        )

        ps.emitterShape = SCNSphere(radius: 0.3)
        ps.spreadingAngle = 180
        ps.emittingDirection = SCNVector3(0, 1, 0)

        ps.particleVelocity = velocity
        ps.particleVelocityVariation = velocity * 0.5

        ps.acceleration = SCNVector3(0, -6, 0)
        ps.blendMode = .additive
        ps.isLightingEnabled = false

        let node = SCNNode()
        node.position = position
        node.addParticleSystem(ps)

        scene.rootNode.addChildNode(node)

        node.runAction(
            .sequence([
                .wait(duration: 2.5),
                .removeFromParentNode()
            ])
        )
    }
}
