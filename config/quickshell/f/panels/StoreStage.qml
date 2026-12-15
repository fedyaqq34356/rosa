import QtQuick
import QtQuick.Effects
import QtQuick3D
import QtQuick3D.Helpers
import "root:/design"

Item {
    id: stage

    property var store: null
    property real t: 0
    property real sp: 0
    property real hold: 0
    property real spin: 0
    property real intro: 1
    property real dip: 0
    property color tone: "#8f7cff"
    property color tone2: "#47e5c8"
    property color glass: "#1c1a2c"
    property bool tiltLive: true
    property real load: 0
    property real glint: 0
    property real solo: 0
    property real clear: 0
    property color bad: "#ff5f87"

    readonly property var view: stage.store ? stage.store.view : []
    readonly property real lag: stage.store ? stage.store.pos - stage.store.trail : 0
    readonly property real lean: 0.85 * (Math.exp(2 * stage.lag / 1.6) - 1) / (Math.exp(2 * stage.lag / 1.6) + 1)
    readonly property real speed: Math.abs(stage.lean)
    readonly property real wide: Math.max(1, (stage.width / Math.max(1, stage.height)) / 2.27)

    signal tapped(int index, int mods)

    property real mx: 0
    property real my: 0
    Behavior on mx { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
    Behavior on my { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }

    function slab(w, h, d, r, b, seg) {
        const pts = [];
        const corners = [[w / 2 - r, h / 2 - r, 0], [-w / 2 + r, h / 2 - r, 90], [-w / 2 + r, -h / 2 + r, 180], [w / 2 - r, -h / 2 + r, 270]];
        for (const c of corners)
            for (let i = 0; i <= seg; i++) {
                const a = (c[2] + 90 * i / seg) * Math.PI / 180;
                pts.push([c[0], c[1], Math.cos(a), Math.sin(a)]);
            }
        const n = pts.length;
        const P = [], N = [], U = [], I = [];
        function v(x, y, z, nx, ny, nz) {
            P.push(Qt.vector3d(x, y, z));
            const l = Math.sqrt(nx * nx + ny * ny + nz * nz) || 1;
            N.push(Qt.vector3d(nx / l, ny / l, nz / l));
            U.push(Qt.vector2d(x / w + 0.5, y / h + 0.5));
            return P.length - 1;
        }
        function ring(rad, z, nOut, nz) {
            const s = P.length;
            for (const p of pts)
                v(p[0] + p[2] * rad, p[1] + p[3] * rad, z, p[2] * nOut, p[3] * nOut, nz);
            return s;
        }
        function strip(a, b2, flip) {
            for (let i = 0; i < n; i++) {
                const j = (i + 1) % n;
                if (flip)
                    I.push(a + i, b2 + j, b2 + i, a + i, a + j, b2 + j);
                else
                    I.push(a + i, b2 + i, b2 + j, a + i, b2 + j, a + j);
            }
        }
        const zf = d / 2, zb = -d / 2;
        const cf = v(0, 0, zf, 0, 0, 1);
        const rf = ring(r - b, zf, 0, 1);
        for (let i = 0; i < n; i++)
            I.push(cf, rf + i, rf + (i + 1) % n);
        const b1 = ring(r - b, zf, 0.35, 1);
        const b2 = ring(r, zf - b, 1, 0.55);
        const s1 = ring(r, zf - b, 1, 0);
        const s2 = ring(r, zb + b, 1, 0);
        const b3 = ring(r, zb + b, 1, -0.55);
        const b4 = ring(r - b, zb, 0.35, -1);
        strip(b1, b2, false);
        strip(s1, s2, false);
        strip(b3, b4, false);
        const rb = ring(r - b, zb, 0, -1);
        const cb = v(0, 0, zb, 0, 0, -1);
        for (let i = 0; i < n; i++)
            I.push(cb, rb + (i + 1) % n, rb + i);
        return { p: P, n: N, u: U, i: I };
    }

    readonly property var mesh: stage.slab(100, 100, 20, 26, 5, 8)

    property bool live: true

    Loader {
        id: v3dLoader
        anchors.fill: parent
        active: stage.live
        sourceComponent: v3dComp
    }

    Component {
        id: v3dComp
    View3D {
        id: v3d
        anchors.fill: parent
        renderMode: View3D.Offscreen

        environment: ExtendedSceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.VeryHigh
            tonemapMode: SceneEnvironment.TonemapModeLinear
            glowEnabled: true
            glowStrength: 1.1
            glowIntensity: (0.7 + 0.5 * Math.min(1, stage.speed)) * (1 - stage.clear)
            glowBloom: 0.25
            glowHDRMinimumValue: 0.9
            glowLevel: ExtendedSceneEnvironment.GlowLevel.Two | ExtendedSceneEnvironment.GlowLevel.Three | ExtendedSceneEnvironment.GlowLevel.Four
            glowQualityHigh: true
            depthOfFieldFocusDistance: 470
            depthOfFieldFocusRange: 260
            depthOfFieldBlurAmount: 3 * (1 - stage.clear)
            depthOfFieldEnabled: true
            lightProbe: Texture {
                source: Qt.resolvedUrl("../assets/store-studio.hdr")
                mappingMode: Texture.LightProbe
            }
            probeExposure: 1.6
            probeOrientation: Qt.vector3d(0, -20 + stage.mx * 25 - stage.lean * 40, 0)
        }

        ProceduralMesh {
            id: slabMesh
            positions: stage.mesh.p
            normals: stage.mesh.n
            uv0s: stage.mesh.u
            indexes: stage.mesh.i
        }

        PerspectiveCamera {
            id: cam
            position: Qt.vector3d(stage.mx * 18, 34 + stage.my * 10, 560)
            eulerRotation.x: -4
            fieldOfView: 30
            clipNear: 10
            clipFar: 3000
        }

        DirectionalLight {
            eulerRotation: Qt.vector3d(-32, -28, 0)
            brightness: 2.1
            color: "#fff6ec"
        }
        DirectionalLight {
            eulerRotation: Qt.vector3d(-12, 155, 0)
            brightness: 1.6
            color: stage.tone
        }
        PointLight {
            id: sweep
            position: Qt.vector3d(-stage.lean * 420 + 160 * Math.sin(stage.t * 0.35), 140, 220)
            brightness: 0.9 + 6 * Math.min(1, stage.speed) + 3 * stage.sp
            color: Qt.lighter(stage.tone2, 1.2)
            quadraticFade: 0.6
            linearFade: 0
        }

        PointLight {
            position: Qt.vector3d(-300 + 600 * stage.glint, 150 - 80 * stage.glint, 260)
            brightness: 14 * Math.sin(Math.PI * stage.glint)
            color: Qt.lighter(stage.tone, 1.35)
            quadraticFade: 0.9
            linearFade: 0
            visible: stage.glint > 0 && stage.glint < 1
        }

        Node {
            id: ring
            position: Qt.vector3d(0, 0, 0)

            Repeater3D {
                model: stage.view.length
                delegate: Node {
                    id: tile
                    required property int index
                    readonly property var app: stage.view[tile.index] || null
                    readonly property real rel: stage.store ? stage.store.relOf(tile.index) : 0
                    readonly property real ar: Math.abs(tile.rel)
                    readonly property bool near: tile.ar < 4.6 * stage.wide * stage.wide
                    readonly property real focus: Math.max(0, 1 - tile.ar)
                    readonly property real a: tile.rel * 23 / (stage.wide * stage.wide)
                    readonly property real arr: Math.max(0, Math.min(1, stage.intro * 1.6 - tile.ar * 0.12))
                    readonly property real ease: 1 - Math.pow(1 - tile.arr, 3)
                    readonly property real away: stage.solo * (1 - tile.focus)
                    readonly property real flash: Math.pow(Math.sin(Math.PI * Math.min(1, tile.arr * 1.15)), 3)
                    readonly property color col: stage.store ? stage.store.colorOf(tile.app) : stage.tone
                    readonly property bool mk: stage.store !== null && tile.app !== null && stage.store.marked[tile.app.pkg] !== undefined
                    property real mkA: tile.mk ? 1 : 0
                    Behavior on mkA { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }

                    visible: tile.near

                    Node {
                        id: body
                        position: Qt.vector3d(
                            Math.sin(tile.a * Math.PI / 180) * 430 * stage.wide * stage.wide * (1 + 0.35 * tile.away),
                            4 * Math.sin(stage.t * 0.9 + tile.index * 0.7) * (0.4 + 0.6 * tile.focus)
                            + 12 * stage.speed * Math.sin(tile.rel * 1.25 - stage.t * 7)
                            - 16 * stage.dip * tile.focus
                            + 22 * tile.mkA,
                            (Math.cos(tile.a * Math.PI / 180) - 1) * 430 * stage.wide * stage.wide + 95 * tile.focus - (1 - tile.ease) * 900 - 420 * tile.away - 20 * stage.solo * tile.focus
                        )
                        eulerRotation: Qt.vector3d(
                            (5 * Math.sin(stage.t * 0.45) - stage.my * 10) * tile.focus + stage.lean * 6,
                            tile.a + (9 * Math.sin(stage.t * 0.6) + stage.mx * 14) * tile.focus - stage.lean * (14 + 2 * Math.min(tile.ar, 3)) + stage.spin * 360 * tile.focus + (1 - tile.ease) * 180 + 6 * Math.sin(stage.t * 0.9) * stage.solo * tile.focus,
                            -stage.lean * (5 + Math.min(tile.ar, 3))
                        )
                        scale: Qt.vector3d(1, 1, 1).times((1 + 0.28 * tile.focus) * (1 - 0.12 * stage.hold * tile.focus))
                        opacity: Math.max(0, Math.min(1, (4.4 * stage.wide * stage.wide - tile.ar) / 1.4)) * tile.ease * (1 - 0.92 * tile.away)

                        Model {
                            geometry: slabMesh
                            pickable: true
                            objectName: "t" + tile.index
                            materials: PrincipledMaterial {
                                baseColor: Colors.mix(Colors.mix(stage.glass, tile.col, 0.12 + 0.12 * tile.focus + 0.18 * tile.mkA + 0.35 * stage.sp * tile.focus), stage.bad, stage.hold * tile.focus * 0.6)
                                emissiveFactor: Qt.vector3d(tile.col.r, tile.col.g, tile.col.b).times(0.03 + 0.05 * tile.focus + 0.9 * tile.flash + 0.16 * tile.mkA + stage.solo * tile.focus * (0.18 + 0.5 * stage.sp + 0.08 * Math.sin(stage.t * 3.2)))
                                metalness: 0.05
                                roughness: 0.07
                                clearcoatAmount: 1
                                clearcoatRoughnessAmount: 0.02
                                specularAmount: 1
                                cullMode: Material.NoCulling
                            }
                        }

                        Model {
                            source: "#Rectangle"
                            position: Qt.vector3d(0, 0, 10.6)
                            scale: Qt.vector3d(0.84, 0.84, 1)
                            materials: PrincipledMaterial {
                                lighting: PrincipledMaterial.NoLighting
                                alphaMode: PrincipledMaterial.Blend
                                baseColorMap: Texture {
                                    sourceItem: Item {
                                        width: 256
                                        height: 256

                                        Image {
                                            anchors.centerIn: parent
                                            width: 172
                                            height: 172
                                            sourceSize: Qt.size(256, 256)
                                            source: tile.near && stage.store ? stage.store.icon(tile.app) : ""
                                            asynchronous: true
                                            smooth: true
                                            mipmap: true
                                            opacity: Math.max(0, Math.min(1, (tile.arr - 0.45) / 0.4))
                                            scale: 0.86 + 0.14 * opacity
                                        }

                                        Rectangle {
                                            width: 58
                                            height: 58
                                            radius: 29
                                            x: 256 - 58 - 6
                                            y: 6
                                            color: tile.col
                                            border.width: 5
                                            border.color: "#0b0a12"
                                            scale: tile.mkA
                                            visible: tile.mkA > 0.01
                                            Text {
                                                anchors.centerIn: parent
                                                text: "\u2713"
                                                color: "#0b0a12"
                                                font.pixelSize: 34
                                                font.weight: Font.Black
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Node {
                        position: Qt.vector3d(body.position.x, -150 - body.position.y, body.position.z)
                        eulerRotation: Qt.vector3d(-body.eulerRotation.x, body.eulerRotation.y, -body.eulerRotation.z)
                        scale: Qt.vector3d(body.scale.x, -body.scale.y, body.scale.z)
                        opacity: body.opacity * 0.10 * Math.max(0, 1 - tile.ar / 5) * (1 - stage.solo)
                        visible: stage.solo < 0.99

                        Model {
                            geometry: slabMesh
                            materials: PrincipledMaterial {
                                baseColor: stage.glass
                                metalness: 0.15
                                roughness: 0.2
                                cullMode: Material.NoCulling
                            }
                        }
                        Model {
                            source: "#Rectangle"
                            position: Qt.vector3d(0, 0, 10.6)
                            scale: Qt.vector3d(0.84, 0.84, 1)
                            materials: PrincipledMaterial {
                                lighting: PrincipledMaterial.NoLighting
                                alphaMode: PrincipledMaterial.Blend
                                cullMode: Material.NoCulling
                                baseColorMap: Texture {
                                    sourceItem: Image {
                                        width: 128
                                        height: 128
                                        sourceSize: Qt.size(128, 128)
                                        source: tile.near && stage.store ? stage.store.icon(tile.app) : ""
                                        asynchronous: true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        opacity: (1 - stage.load) * (1 - stage.clear)
        height: parent.height * 0.3
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.7; color: "black" }
        }
    }

    HoverHandler {
        id: hover
        onPointChanged: {
            if (!stage.tiltLive || !hover.hovered)
                return;
            const p = hover.point.position;
            stage.mx = Math.max(-1, Math.min(1, (p.x / stage.width - 0.5) * 2));
            stage.my = Math.max(-1, Math.min(1, (p.y / stage.height - 0.5) * 2));
        }
        onHoveredChanged: if (!hover.hovered) { stage.mx = 0; stage.my = 0; }
    }

    TapHandler {
        onTapped: (ev) => {
            if (!v3dLoader.item)
                return;
            const r = v3dLoader.item.pick(ev.position.x, ev.position.y);
            if (r.objectHit && r.objectHit.objectName.startsWith("t"))
                stage.tapped(parseInt(r.objectHit.objectName.slice(1)), ev.modifiers);
        }
    }
}
