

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

        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = GameViewController()
        window.makeKeyAndVisible()
        self.window = window

        return true
    }
}

// MARK: - ARTE

enum Art {

    static func sky() -> UIImage {

        let size = CGSize(width: 4, height: 512)

        return UIGraphicsImageRenderer(size: size).image { context in

            let colors = [
                UIColor(red: 0.005, green: 0, blue: 0.035, alpha: 1).cgColor,
                UIColor(red: 0.25, green: 0.025, blue: 0.3, alpha: 1).cgColor,
                UIColor(red: 0.035, green: 0.015, blue: 0.12, alpha: 1).cgColor
            ] as CFArray

            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 0.48, 1]
            )!

            context.cgContext.drawLinearGradient(
                gradient,
                start: .zero,
                end: CGPoint(x: 0, y: 512),
                options: []
            )
        }
    }

    static func glow(
        _ color: UIColor,
        intensity: CGFloat = 2
    ) -> SCNMaterial {

        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = UIColor(white: 0.07, alpha: 1)
        material.emission.contents = color
        material.emission.intensity = intensity
        material.metalness.contents = 0.8
        material.roughness.contents = 0.25

        return material
    }

    static func neon(_ color: UIColor) -> SCNMaterial {

        let material = SCNMaterial()
        material.lightingModel = .constant
        material.diffuse.contents = color
        material.emission.contents = color

        return material
    }

    static func dot() -> UIImage {

        let size = CGSize(width: 64, height: 64)

        return UIGraphicsImageRenderer(size: size).image { context in

            let colors = [
                UIColor.white.cgColor,
                UIColor.white.withAlphaComponent(0).cgColor
            ] as CFArray

            let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 1]
            )!

            context.cgContext.drawRadialGradient(
                gradient,
                startCenter: CGPoint(x: 32, y: 32),
                startRadius: 0,
                endCenter: CGPoint(x: 32, y: 32),
                endRadius: 32,
                options: []
            )
        }
    }

    static func trail() -> SCNParticleSystem {

        let particle = SCNParticleSystem()

        particle.birthRate = 130
        particle.particleLifeSpan = 0.7
        particle.particleSize = 0.12
        particle.particleSizeVariation = 0.08
        particle.particleColor = UIColor.cyan
        particle.particleVelocity = 4
        particle.particleVelocityVariation = 2
        particle.spreadingAngle = 40
        particle.blendMode = .additive
        particle.isLightingEnabled = false

        return particle
    }
}

// MARK: - ESTADO

enum GameState {
    case lobby
    case playing
    case gameOver
}

final class Item {

    let node: SCNNode
    let halfW: Float
    let halfD: Float
    let height: Float

    init(
        node: SCNNode,
        halfW: Float,
        halfD: Float,
        height: Float
    ) {

        self.node = node
        self.halfW = halfW
        self.halfD = halfD
        self.height = height
    }
}

// MARK: - JUEGO

final class GameViewController: UIViewController, SCNSceneRendererDelegate {

    private let scnView = SCNView()
    private let scene = SCNScene()

    private let cameraRig = SCNNode()
    private let cameraNode = SCNNode()

    private let player = SCNNode()
    private let ball = SCNNode()
    private let ringNode = SCNNode()

    private let particleTrail = Art.trail()
    private let particleImage = Art.dot()

    private var obstacles: [Item] = []
    private var coins: [Item] = []

    private var buildings: [SCNNode] = []
    private var stripes: [SCNNode] = []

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
    private var nextGap: Float = 19

    private var pendingMove = 0
    private var jumpRequested = false

    private var shownScore = -1
    private var shownCoins = -1

    private let menuCameraPos = SCNVector3(0, 2, 5)
    private let gameCameraPos = SCNVector3(0, 2.8, 7)

    // UI

    private let scoreLabel = UILabel()
    private let titleLabel = UILabel()
    private let messageLabel = UILabel()

    private let playButton = UIButton(type: .system)
    private let retryButton = UIButton(type: .system)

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

        configureSceneView()
        buildScene()
        buildHUD()
        setupLobby()
        buildGestures()

        impact.prepare()
    }

    override func viewDidAppear(_ animated: Bool) {

        super.viewDidAppear(animated)
        scnView.isPlaying = true
    }

    override func viewDidDisappear(_ animated: Bool) {

        super.viewDidDisappear(animated)
        scnView.isPlaying = false
    }

    private func configureSceneView() {

        scnView.frame = view.bounds
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]

        scnView.scene = scene
        scnView.delegate = self
        scnView.isPlaying = true
        scnView.rendersContinuously = true

        scnView.preferredFramesPerSecond = 60
        scnView.antialiasingMode = .multisampling4X
        scnView.backgroundColor = .black

        view.addSubview(scnView)
    }

    // MARK: ESCENA

    private func buildScene() {

        scene.background.contents = Art.sky()

        scene.lightingEnvironment.contents = Art.sky()
        scene.lightingEnvironment.intensity = 1.5

        scene.fogColor = UIColor(
            red: 0.035,
            green: 0.01,
            blue: 0.08,
            alpha: 1
        )

        scene.fogStartDistance = 35
        scene.fogEndDistance = 160
        scene.fogDensityExponent = 2

        buildCamera()
        buildLights()
        buildRoad()
        buildBuildings()
        buildPlayer()
    }

    // MARK: CÁMARA

    private func buildCamera() {

        let camera = SCNCamera()

        camera.zNear = 0.1
        camera.zFar = 300
        camera.fieldOfView = 60

        camera.wantsHDR = true
        camera.bloomIntensity = 0.8
        camera.bloomThreshold = 0.8
        camera.vignettingIntensity = 0.7
        camera.vignettingPower = 1.5
        camera.saturation = 1.15

        cameraNode.camera = camera
        cameraNode.eulerAngles.x = -0.1

        cameraRig.position = menuCameraPos
        cameraRig.addChildNode(cameraNode)

        scene.rootNode.addChildNode(cameraRig)
    }

    // MARK: ILUMINACIÓN

    private func buildLights() {

        let ambient = SCNNode()
        let ambientLight = SCNLight()

        ambientLight.type = .ambient
        ambientLight.color = UIColor(
            red: 0.2,
            green: 0.16,
            blue: 0.35,
            alpha: 1
        )
        ambientLight.intensity = 350

        ambient.light = ambientLight
        scene.rootNode.addChildNode(ambient)

        let directional = SCNNode()
        let light = SCNLight()

        light.type = .directional
        light.color = UIColor(
            red: 0.45,
            green: 0.55,
            blue: 1,
            alpha: 1
        )

        light.intensity = 1100
        light.castsShadow = true
        light.shadowMode = .forward
        light.shadowRadius = 5
        light.shadowSampleCount = 8
        light.shadowMapSize = CGSize(width: 1024, height: 1024)

        directional.light = light
        directional.eulerAngles = SCNVector3(-0.9, 0.6, 0)

        scene.rootNode.addChildNode(directional)
    }

    // MARK: CARRETERA

    private func buildRoad() {

        let road = SCNPlane(width: 7.2, height: 400)

        let material = SCNMaterial()
        material.lightingModel = .physicallyBased
        material.diffuse.contents = UIColor(
            red: 0.012,
            green: 0.012,
            blue: 0.025,
            alpha: 1
        )
        material.metalness.contents = 0.35
        material.roughness.contents = 0.4

        road.materials = [material]

        let roadNode = SCNNode(geometry: road)
        roadNode.eulerAngles.x = -.pi / 2
        roadNode.position = SCNVector3(0, 0, -190)

        scene.rootNode.addChildNode(roadNode)

        let floor = SCNPlane(width: 160, height: 400)

        let floorMaterial = SCNMaterial()
        floorMaterial.diffuse.contents = UIColor(
            red: 0.012,
            green: 0.005,
            blue: 0.035,
            alpha: 1
        )
        floorMaterial.roughness.contents = 0.9

        floor.materials = [floorMaterial]

        let floorNode = SCNNode(geometry: floor)
        floorNode.eulerAngles.x = -.pi / 2
        floorNode.position = SCNVector3(0, -0.04, -190)

        scene.rootNode.addChildNode(floorNode)

        // Límites de la pista

        for side: Float in [-1, 1] {

            let rail = SCNBox(
                width: 0.13,
                height: 0.25,
                length: 400,
                chamferRadius: 0.02
            )

            rail.materials = [
                Art.neon(
                    side < 0 ? .cyan : .magenta
                )
            ]

            let node = SCNNode(geometry: rail)

            node.position = SCNVector3(
                side * 3.7,
                0.13,
                -190
            )

            scene.rootNode.addChildNode(node)
        }

        // Rayas de velocidad

        let stripeGeometry = SCNBox(
            width: 7.1,
            height: 0.025,
            length: 0.12,
            chamferRadius: 0
        )

        stripeGeometry.materials = [
            Art.neon(
                UIColor(
                    red: 0.05,
                    green: 0.5,
                    blue: 0.8,
                    alpha: 1
                )
            )
        ]

        for index in 0..<40 {

            let stripe = SCNNode(geometry: stripeGeometry)

            stripe.position = SCNVector3(
                0,
                0.025,
                4 - Float(index) * 4
            )

            scene.rootNode.addChildNode(stripe)
            stripes.append(stripe)
        }
    }

    // MARK: CIUDAD

    private func buildBuildings() {

        for _ in 0..<16 {

            for side in ["L", "R"] {

                let geometry = SCNBox(
                    width: 1,
                    height: 1,
                    length: 1,
                    chamferRadius: 0.02
                )

                let material = SCNMaterial()
                material.lightingModel = .physicallyBased

                material.diffuse.contents = UIColor(
                    red: 0.035,
                    green: 0.035,
                    blue: 0.075,
                    alpha: 1
                )

                material.emission.contents = UIColor(
                    red: 0.15,
                    green: 0.12,
                    blue: 0.3,
                    alpha: 1
                )

                material.emission.intensity = 0.3

                geometry.materials = [material]

                let building = SCNNode(geometry: geometry)
                building.name = side

                placeBuilding(
                    building,
                    z: -Float.random(in: 0...150)
                )

                scene.rootNode.addChildNode(building)
                buildings.append(building)
            }
        }
    }

    private func placeBuilding(_ building: SCNNode, z: Float) {

        let width = Float.random(in: 3...5)
        let height = Float.random(in: 8...28)
        let depth = Float.random(in: 4...8)

        let side: Float = building.name == "L" ? -1 : 1

        building.scale = SCNVector3(width, height, depth)

        building.position = SCNVector3(
            side * (6.5 + width / 2 + Float.random(in: 0...2)),
            height / 2,
            z
        )
    }

    // MARK: JUGADOR

    private func buildPlayer() {

        let sphere = SCNSphere(radius: 0.5)
        sphere.segmentCount = 64

        let material = SCNMaterial()
        material.lightingModel = .physicallyBased

        material.diffuse.contents = UIColor(
            red: 0.05,
            green: 0.12,
            blue: 0.2,
            alpha: 1
        )

        material.emission.contents = UIColor.cyan
        material.emission.intensity = 0.45

        material.metalness.contents = 1
        material.roughness.contents = 0.12

        sphere.materials = [material]

        ball.geometry = sphere
        player.addChildNode(ball)

        // Anillo de energía

        let torus = SCNTorus(
            ringRadius: 0.75,
            pipeRadius: 0.035
        )

        torus.materials = [
            Art.neon(.magenta)
        ]

        let ring = SCNNode(geometry: torus)
        ring.eulerAngles.x = 0.5

        ringNode.addChildNode(ring)

        ringNode.runAction(
            .repeatForever(
                .rotateBy(
                    x: 0,
                    y: CGFloat.pi * 2,
                    z: 0,
                    duration: 1.4
                )
            )
        )

        player.addChildNode(ringNode)

        // Luz del jugador

        let lightNode = SCNNode()
        let light = SCNLight()

        light.type = .omni
        light.color = .cyan
        light.intensity = 650
        light.attenuationEndDistance = 12

        lightNode.light = light
        lightNode.position = SCNVector3(0, 1, 0)

        player.addChildNode(lightNode)

        // Estela

        let trailNode = SCNNode()
        trailNode.position = SCNVector3(0, 0, 0.35)

        particleTrail.particleImage = particleImage
        trailNode.addParticleSystem(particleTrail)

        player.addChildNode(trailNode)

        player.position = SCNVector3(0, 0.5, 0)

        scene.rootNode.addChildNode(player)

        particleTrail.birthRate = 0
    }

    // MARK: INTERFAZ

    private func buildHUD() {

        scoreLabel.font = UIFont.monospacedSystemFont(
            ofSize: 22,
            weight: .heavy
        )

        scoreLabel.textColor = .white
        scoreLabel.text = "0 m   ◆ 0"
        scoreLabel.translatesAutoresizingMaskIntoConstraints = false
        scoreLabel.isHidden = true

        scoreLabel.layer.shadowColor = UIColor.cyan.cgColor
        scoreLabel.layer.shadowRadius = 8
        scoreLabel.layer.shadowOpacity = 1

        view.addSubview(scoreLabel)

        messageLabel.textAlignment = .center
        messageLabel.numberOfLines = 0
        messageLabel.textColor = .white
        messageLabel.translatesAutoresizingMaskIntoConstraints = false
        messageLabel.isHidden = true

        view.addSubview(messageLabel)

        retryButton.setTitle("REINTENTAR", for: .normal)
        retryButton.titleLabel?.font = UIFont.systemFont(
            ofSize: 23,
            weight: .black
        )

        retryButton.setTitleColor(.white, for: .normal)
        retryButton.backgroundColor = UIColor(
            red: 0.02,
            green: 0.32,
            blue: 0.42,
            alpha: 0.95
        )

        retryButton.layer.cornerRadius = 15
        retryButton.layer.borderWidth = 2
        retryButton.layer.borderColor = UIColor.cyan.cgColor
        retryButton.layer.shadowColor = UIColor.cyan.cgColor
        retryButton.layer.shadowRadius = 12
        retryButton.layer.shadowOpacity = 0.9

        retryButton.translatesAutoresizingMaskIntoConstraints = false
        retryButton.isHidden = true

        retryButton.addTarget(
            self,
            action: #selector(retryGame),
            for: .touchUpInside
        )

        view.addSubview(retryButton)

        NSLayoutConstraint.activate([

            scoreLabel.leadingAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.leadingAnchor,
                constant: 20
            ),

            scoreLabel.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 22
            ),

            messageLabel.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),

            messageLabel.centerYAnchor.constraint(
                equalTo: view.centerYAnchor,
                constant: -65
            ),

            messageLabel.leadingAnchor.constraint(
                equalTo: view.leadingAnchor,
                constant: 20
            ),

            messageLabel.trailingAnchor.constraint(
                equalTo: view.trailingAnchor,
                constant: -20
            ),

            retryButton.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),

            retryButton.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -75
            ),

            retryButton.widthAnchor.constraint(equalToConstant: 230),
            retryButton.heightAnchor.constraint(equalToConstant: 65)
        ])
    }

    // MARK: MENÚ

    private func setupLobby() {

        titleLabel.text = "NEON\nRUNNER"
        titleLabel.numberOfLines = 2
        titleLabel.textAlignment = .center

        titleLabel.font = UIFont.systemFont(
            ofSize: 64,
            weight: .black
        )

        titleLabel.textColor = .white
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.layer.shadowColor = UIColor.cyan.cgColor
        titleLabel.layer.shadowRadius = 20
        titleLabel.layer.shadowOpacity = 1

        view.addSubview(titleLabel)

        playButton.setTitle("JUGAR", for: .normal)

        playButton.titleLabel?.font = UIFont.systemFont(
            ofSize: 28,
            weight: .black
        )

        playButton.setTitleColor(.cyan, for: .normal)
        playButton.backgroundColor = UIColor.black.withAlphaComponent(0.65)

        playButton.layer.borderColor = UIColor.cyan.cgColor
        playButton.layer.borderWidth = 3
        playButton.layer.cornerRadius = 15

        playButton.translatesAutoresizingMaskIntoConstraints = false

        playButton.addTarget(
            self,
            action: #selector(startGame),
            for: .touchUpInside
        )

        view.addSubview(playButton)

        NSLayoutConstraint.activate([

            titleLabel.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),

            titleLabel.topAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.topAnchor,
                constant: 100
            ),

            playButton.centerXAnchor.constraint(
                equalTo: view.centerXAnchor
            ),

            playButton.bottomAnchor.constraint(
                equalTo: view.safeAreaLayoutGuide.bottomAnchor,
                constant: -85
            ),

            playButton.widthAnchor.constraint(equalToConstant: 210),
            playButton.heightAnchor.constraint(equalToConstant: 65)
        ])

        UIView.animate(
            withDuration: 1.3,
            delay: 0,
            options: [.repeat, .autoreverse],
            animations: {
                self.playButton.transform = CGAffineTransform(
                    scaleX: 1.06,
                    y: 1.06
                )
            }
        )
    }

    // MARK: INICIAR PARTIDA

    @objc private func startGame() {

        guard currentState == .lobby else { return }

        currentState = .playing

        playButton.isUserInteractionEnabled = false

        UIView.animate(
            withDuration: 0.25,
            animations: {
                self.titleLabel.alpha = 0
                self.playButton.alpha = 0
            },
            completion: { _ in
                self.titleLabel.isHidden = true
                self.playButton.isHidden = true
            }
        )

        cameraRig.removeAllActions()
        cameraNode.removeAllActions()

        let cameraMove = SCNAction.move(
            to: self.gameCameraPos,
            duration: 0.7
        )

        cameraMove.timingMode = .easeInEaseOut

        cameraRig.runAction(cameraMove)

        let cameraTilt = SCNAction.rotateTo(
            x: -0.24,
            y: 0,
            z: 0,
            duration: 0.7
        )

        cameraTilt.timingMode = .easeInEaseOut

        cameraNode.runAction(cameraTilt)

        activateGraphics()

        resetGame()
    }

    // MARK: GRÁFICOS

    private func activateGraphics() {

        guard let camera = cameraNode.camera else { return }

        camera.bloomIntensity = 1.15
        camera.bloomThreshold = 0.7

        scene.fogStartDistance = 25
        scene.fogEndDistance = 150

        ball.geometry?.firstMaterial?.metalness.contents = 1
        ball.geometry?.firstMaterial?.roughness.contents = 0.08
    }

    // MARK: REINTENTAR

    @objc private func retryGame() {

        guard currentState == .gameOver else { return }

        retryButton.isUserInteractionEnabled = false

        UIView.animate(
            withDuration: 0.2,
            animations: {
                self.retryButton.alpha = 0
                self.retryButton.transform = CGAffineTransform(
                    scaleX: 0.8,
                    y: 0.8
                )
            },
            completion: { _ in

                self.retryButton.isHidden = true
                self.messageLabel.isHidden = true

                self.resetGame()

                self.retryButton.alpha = 1
                self.retryButton.transform = .identity
                self.retryButton.isUserInteractionEnabled = true
            }
        )
    }

    // MARK: REINICIAR

    private func resetGame() {

        for obstacle in obstacles {
            obstacle.node.removeFromParentNode()
        }

        for coin in coins {
            coin.node.removeFromParentNode()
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

        distSinceSpawn = 0
        nextGap = 19

        shownScore = -1
        shownCoins = -1

        alive = true
        currentState = .playing

        player.position = SCNVector3(0, 0.5, 0)
        player.eulerAngles = SCNVector3Zero

        ball.isHidden = false
        ringNode.isHidden = false

        particleTrail.birthRate = 150

        cameraRig.removeAllActions()
        cameraNode.removeAllActions()

        cameraRig.position = gameCameraPos
        cameraNode.eulerAngles = SCNVector3(-0.24, 0, 0)

        cameraNode.camera?.fieldOfView = 68

        DispatchQueue.main.async {

            self.scoreLabel.text = "0 m   ◆ 0"
            self.scoreLabel.isHidden = false

            self.messageLabel.isHidden = true
            self.retryButton.isHidden = true
        }
    }

    // MARK: GESTOS

    private func buildGestures() {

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
            swipe.cancelsTouchesInView = false

            view.addGestureRecognizer(swipe)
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

    // MARK: BUCLE

    func renderer(
        _ renderer: SCNSceneRenderer,
        updateAtTime time: TimeInterval
    ) {

        var dt: Float = 0

        if lastTime > 0 {
            dt = min(Float(time - lastTime), 0.04)
        }

        lastTime = time

        guard dt > 0 else { return }

        if currentState == .lobby {

            let t = Float(time)

            cameraRig.position.x = sin(t * 0.5) * 0.4
            cameraRig.position.y = menuCameraPos.y + cos(t * 0.7) * 0.1

            player.eulerAngles.y += dt * 0.5

            return
        }

        guard currentState == .playing else { return }

        if alive {
            updateGame(dt)
        }

        scrollWorld(dt)
    }

    // MARK: MUNDO

    private func scrollWorld(_ dt: Float) {

        let movement: Float = alive ? speed : 0

        for stripe in stripes {

            stripe.position.z += movement * dt

            if stripe.position.z > 8 {
                stripe.position.z -= 160
            }
        }

        for building in buildings {

            building.position.z += movement * dt

            if building.position.z > 12 {

                placeBuilding(
                    building,
                    z: building.position.z - 160
                )
            }
        }

        cameraRig.position.x += (
            player.position.x * 0.45 - cameraRig.position.x
        ) * min(1, 4 * dt)
    }

    // MARK: ACTUALIZAR PARTIDA

    private func updateGame(_ dt: Float) {

        // CAMBIO DE CARRIL

        if pendingMove != 0 {

            lane = max(-1, min(1, lane + pendingMove))
            pendingMove = 0
        }

        // SALTO

        if jumpRequested {

            if onGround {

                velocityY = 11.5
                onGround = false
            }

            jumpRequested = false
        }

        // VELOCIDAD

        speed = 14 + min(18, score / 120)

        score += speed * dt

        // MOVIMIENTO LATERAL

        let targetX = Float(lane) * laneWidth
        let dx = targetX - player.position.x

        player.position.x += dx * min(1, 14 * dt)
        player.eulerAngles.z = -dx * 0.12

        // SALTO

        if !onGround {

            velocityY -= 28 * dt
            player.position.y += velocityY * dt

            if player.position.y <= 0.5 {

                player.position.y = 0.5
                velocityY = 0
                onGround = true
            }
        }

        // ROTACIÓN

        ball.eulerAngles.x -= speed * dt * 2

        // GENERAR OBSTÁCULOS

        distSinceSpawn += speed * dt

        if distSinceSpawn >= nextGap {

            distSinceSpawn = 0
            nextGap = Float.random(in: 13...18)

            spawnPattern()
        }

        // COLISIONES

        var remainingObstacles: [Item] = []

        for obstacle in obstacles {

            obstacle.node.position.z += speed * dt

            let position = obstacle.node.position

            let playerBottom = player.position.y - 0.5
            let playerTop = player.position.y + 0.5

            let horizontalCollision =
                abs(position.z) < obstacle.halfD + 0.35 &&
                abs(position.x - player.position.x) < obstacle.halfW + 0.35

            let verticalCollision =
                playerBottom < obstacle.height &&
                playerTop > 0

            if horizontalCollision && verticalCollision {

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

        // MONEDAS

        var remainingCoins: [Item] = []

        for coin in coins {

            coin.node.position.z += speed * dt

            let position = coin.node.position

            if abs(position.z) < 0.9 &&
                abs(position.x - player.position.x) < 1 &&
                abs(position.y - player.position.y) < 1.2 {

                coinCount += 1

                burst(
                    at: position,
                    color: UIColor(
                        red: 1,
                        green: 0.8,
                        blue: 0.1,
                        alpha: 1
                    ),
                    rate: 500,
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

            } else {

                remainingCoins.append(coin)
            }
        }

        coins = remainingCoins

        // PUNTUACIÓN

        let meters = Int(score)

        if meters != shownScore || coinCount != shownCoins {

            shownScore = meters
            shownCoins = coinCount

            DispatchQueue.main.async {

                self.scoreLabel.text =
                    "\(meters) m   ◆ \(self.coinCount)"
            }
        }
    }

    // MARK: GENERAR PATRONES

    private func spawnPattern() {

        let z: Float = -100

        let availableLanes = [-1, 0, 1].shuffled()

        let count = Int.random(in: 1...2)

        for index in 0..<count {

            addObstacle(
                lane: availableLanes[index],
                z: z,
                tall: Bool.random()
            )
        }

        if count < 3 {

            let freeLane = availableLanes[count]

            if Int.random(in: 0..<100) < 75 {

                for index in 0..<5 {

                    addCoin(
                        lane: freeLane,
                        z: z - Float(index) * 2.5
                    )
                }
            }
        }
    }

    // MARK: OBSTÁCULOS 3D

    private func addObstacle(
        lane: Int,
        z: Float,
        tall: Bool
    ) {

        let container = SCNNode()

        let red = UIColor(
            red: 1,
            green: 0.06,
            blue: 0.2,
            alpha: 1
        )

        let orange = UIColor(
            red: 1,
            green: 0.45,
            blue: 0.04,
            alpha: 1
        )

        let cyan = UIColor.cyan

        let metal = SCNMaterial()
        metal.lightingModel = .physicallyBased
        metal.diffuse.contents = UIColor(
            red: 0.055,
            green: 0.075,
            blue: 0.11,
            alpha: 1
        )
        metal.metalness.contents = 0.95
        metal.roughness.contents = 0.25

        let redGlow = Art.glow(red, intensity: 2.8)
        let orangeGlow = Art.glow(orange, intensity: 2.5)
        let cyanGlow = Art.glow(cyan, intensity: 2.3)

        if tall {

            // BARRERA INDUSTRIAL ALTA

            let body = SCNBox(
                width: 1.65,
                height: 2,
                length: 0.85,
                chamferRadius: 0.12
            )

            body.materials = [metal]

            let bodyNode = SCNNode(geometry: body)
            bodyNode.position.y = 1.2

            container.addChildNode(bodyNode)

            // PLACA FRONTAL

            let plate = SCNBox(
                width: 1.35,
                height: 0.18,
                length: 0.045,
                chamferRadius: 0.025
            )

            plate.materials = [redGlow]

            let plateNode = SCNNode(geometry: plate)
            plateNode.position = SCNVector3(0, 1.65, 0.45)

            container.addChildNode(plateNode)

            // LUCES VERTICALES

            for side: Float in [-1, 1] {

                let light = SCNBox(
                    width: 0.12,
                    height: 1.6,
                    length: 0.06,
                    chamferRadius: 0.025
                )

                light.materials = [orangeGlow]

                let node = SCNNode(geometry: light)

                node.position = SCNVector3(
                    side * 0.83,
                    1.2,
                    0.46
                )

                container.addChildNode(node)

                // TORNILLOS

                let bolt = SCNCylinder(
                    radius: 0.065,
                    height: 0.04
                )

                bolt.materials = [cyanGlow]

                let boltNode = SCNNode(geometry: bolt)

                boltNode.position = SCNVector3(
                    side * 0.62,
                    0.65,
                    0.49
                )

                boltNode.eulerAngles.x = .pi / 2

                container.addChildNode(boltNode)
            }

            // PARTE SUPERIOR

            let top = SCNBox(
                width: 1.9,
                height: 0.13,
                length: 1,
                chamferRadius: 0.04
            )

            top.materials = [redGlow]

            let topNode = SCNNode(geometry: top)
            topNode.position.y = 2.25

            container.addChildNode(topNode)

            // BASE METÁLICA

            let base = SCNBox(
                width: 2,
                height: 0.15,
                length: 1.1,
                chamferRadius: 0.04
            )

            base.materials = [metal]

            let baseNode = SCNNode(geometry: base)
            baseNode.position.y = 0.12

            container.addChildNode(baseNode)

        } else {

            // BARRERA BAJA

            let body = SCNBox(
                width: 1.8,
                height: 0.55,
                length: 0.75,
                chamferRadius: 0.09
            )

            body.materials = [metal]

            let bodyNode = SCNNode(geometry: body)
            bodyNode.position.y = 0.48

            container.addChildNode(bodyNode)

            // BARRA SUPERIOR

            let top = SCNBox(
                width: 2,
                height: 0.12,
                length: 0.85,
                chamferRadius: 0.04
            )

            top.materials = [orangeGlow]

            let topNode = SCNNode(geometry: top)
            topNode.position.y = 0.85

            container.addChildNode(topNode)

            // SOPORTES

            for side: Float in [-1, 1] {

                let leg = SCNBox(
                    width: 0.16,
                    height: 0.9,
                    length: 0.18,
                    chamferRadius: 0.025
                )

                leg.materials = [metal]

                let legNode = SCNNode(geometry: leg)

                legNode.position = SCNVector3(
                    side * 0.72,
                    0.45,
                    0
                )

                container.addChildNode(legNode)

                // SEÑALES LUMINOSAS

                let warning = SCNBox(
                    width: 0.12,
                    height: 0.18,
                    length: 0.04,
                    chamferRadius: 0.02
                )

                warning.materials = [redGlow]

                let warningNode = SCNNode(geometry: warning)

                warningNode.position = SCNVector3(
                    side * 0.55,
                    0.5,
                    0.4
                )

                container.addChildNode(warningNode)
            }

            // DETALLES FRONTALES

            for index in 0..<3 {

                let detail = SCNBox(
                    width: 0.28,
                    height: 0.08,
                    length: 0.035,
                    chamferRadius: 0.01
                )

                detail.materials = [cyanGlow]

                let detailNode = SCNNode(geometry: detail)

                detailNode.position = SCNVector3(
                    Float(index - 1) * 0.48,
                    0.48,
                    0.4
                )

                container.addChildNode(detailNode)
            }
        }

        container.position = SCNVector3(
            Float(lane) * laneWidth,
            0,
            z
        )

        scene.rootNode.addChildNode(container)

        obstacles.append(
            Item(
                node: container,
                halfW: 1,
                halfD: 0.6,
                height: tall ? 2.4 : 0.9
            )
        )
    }

    // MARK: MONEDAS

    private func addCoin(lane: Int, z: Float) {

        let holder = SCNNode()

        let geometry = SCNCylinder(
            radius: 0.38,
            height: 0.08
        )

        geometry.radialSegmentCount = 48

        geometry.materials = [
            Art.glow(
                UIColor(
                    red: 1,
                    green: 0.8,
                    blue: 0.1,
                    alpha: 1
                ),
                intensity: 3
            )
        ]

        let disc = SCNNode(geometry: geometry)

        disc.eulerAngles.x = .pi / 2

        holder.addChildNode(disc)

        holder.position = SCNVector3(
            Float(lane) * laneWidth,
            1,
            z
        )

        holder.runAction(
            .repeatForever(
                .rotateBy(
                    x: 0,
                    y: CGFloat.pi * 2,
                    z: 0,
                    duration: 1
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
        currentState = .gameOver

        ball.isHidden = true
        ringNode.isHidden = true

        particleTrail.birthRate = 0

        burst(
            at: player.position,
            color: .orange,
            rate: 1800,
            velocity: 8,
            life: 1
        )

        burst(
            at: player.position,
            color: .cyan,
            rate: 1000,
            velocity: 6,
            life: 1.2
        )

        let shake = SCNAction.sequence([

            .move(by: SCNVector3(0.3, 0.2, 0), duration: 0.04),
            .move(by: SCNVector3(-0.6, -0.3, 0), duration: 0.06),
            .move(by: SCNVector3(0.5, 0.2, 0), duration: 0.06),
            .move(by: SCNVector3(-0.2, -0.1, 0), duration: 0.06)
        ])

        cameraNode.runAction(shake)

        showGameOver()
    }

    // MARK: GAME OVER

    private func showGameOver() {

        let meters = Int(score)
        let collected = coinCount

        let best = max(
            UserDefaults.standard.integer(forKey: "best"),
            meters
        )

        UserDefaults.standard.set(
            best,
            forKey: "best"
        )

        DispatchQueue.main.async {

            UINotificationFeedbackGenerator()
                .notificationOccurred(.error)

            self.scoreLabel.text = "\(meters) m   ◆ \(collected)"

            let title = NSMutableAttributedString(
                string: "¡CHOCASTE!\n\n",
                attributes: [
                    .font: UIFont.systemFont(
                        ofSize: 39,
                        weight: .black
                    ),
                    .foregroundColor: UIColor.white
                ]
            )

            title.append(
                NSAttributedString(
                    string: "\(meters) metros\n◆ \(collected) monedas\nRécord: \(best) m",
                    attributes: [
                        .font: UIFont.systemFont(
                            ofSize: 20,
                            weight: .semibold
                        ),
                        .foregroundColor: UIColor.white
                    ]
                )
            )

            self.messageLabel.attributedText = title
            self.messageLabel.isHidden = false

            self.retryButton.isHidden = false
            self.retryButton.alpha = 0
            self.retryButton.transform = CGAffineTransform(
                scaleX: 0.7,
                y: 0.7
            )

            UIView.animate(
                withDuration: 0.4,
                delay: 0.1,
                usingSpringWithDamping: 0.65,
                initialSpringVelocity: 0.5,
                options: [],
                animations: {
                    self.retryButton.alpha = 1
                    self.retryButton.transform = .identity
                }
            )
        }
    }

    // MARK: PARTÍCULAS

    private func burst(
        at position: SCNVector3,
        color: UIColor,
        rate: CGFloat,
        velocity: CGFloat,
        life: CGFloat
    ) {

        let particles = SCNParticleSystem()

        particles.particleImage = particleImage
        particles.birthRate = rate
        particles.emissionDuration = 0.12
        particles.loops = false

        particles.particleLifeSpan = life
        particles.particleLifeSpanVariation = life * 0.4

        particles.particleSize = 0.2
        particles.particleSizeVariation = 0.12

        particles.particleColor = color
        particles.particleVelocity = velocity
        particles.particleVelocityVariation = velocity * 0.5

        particles.spreadingAngle = 180
        particles.emitterShape = SCNSphere(radius: 0.3)
        particles.acceleration = SCNVector3(0, -5, 0)

        particles.blendMode = .additive
        particles.isLightingEnabled = false

        let node = SCNNode()
        node.position = position

        node.addParticleSystem(particles)

        scene.rootNode.addChildNode(node)

        node.runAction(
            .sequence([
                .wait(duration: 2.5),
                .removeFromParentNode()
            ])
        )
    }
}
