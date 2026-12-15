import QtQuick
import QtQuick3D
import QtQuick3D.Helpers
import "root:/design"

Item {
    id: field

    property real t: 0
    property real load: 0
    property var mesh: null
    property color glass: "#1c1a2c"
    property color c1: "#47e5c8"
    property color c2: "#8f7cff"
    property color c3: "#ff5f87"

    readonly property int cols: 24
    readonly property int rows: 13
    readonly property real gap: 58

    property var drops: []
    property real seed: 0.37

    function rnd() {
        field.seed = (field.seed * 9301 + 49297) % 233280;
        return field.seed / 233280;
    }

    function drop() {
        const d = field.drops.slice(-4);
        const cx = (field.rnd() - 0.5) * field.cols * field.gap * 0.62;
        const cz = -field.rnd() * field.rows * field.gap * 0.7 + 60;
        d.push({ x: cx, z: cz, t0: field.t });
        field.drops = d;
    }

    function surf(x, z) {
        let h = 5 * Math.sin(x * 0.011 + field.t * 1.1) * Math.sin(z * 0.014 - field.t * 0.8);
        for (const d of field.drops) {
            const age = field.t - d.t0;
            if (age < 0)
                continue;
            const r = Math.sqrt((x - d.x) * (x - d.x) + (z - d.z) * (z - d.z));
            const u = r - 300 * age;
            h += 46 * Math.exp(-age * 0.55) * Math.exp(-u * u / 9000) * Math.cos(u * 0.045);
        }
        return h;
    }

    function impact(x, z) {
        let k = 0;
        for (const d of field.drops) {
            const age = field.t - d.t0;
            if (age < 0 || age > 0.8)
                continue;
            k += Math.exp(-age * 5) * Math.exp(-((x - d.x) * (x - d.x) + (z - d.z) * (z - d.z)) / 5000);
        }
        return k;
    }

    function tint(x, z) {
        const u = 0.5 + 0.5 * Math.sin(x * 0.0024 + field.t * 0.35 + Math.cos(z * 0.004 - field.t * 0.22) * 1.6);
        return u < 0.5 ? Colors.mix(field.c1, field.c2, u * 2) : Colors.mix(field.c2, field.c3, (u - 0.5) * 2);
    }

    Timer {
        interval: 760
        repeat: true
        running: field.load > 0.01
        triggeredOnStart: true
        onTriggered: field.drop()
    }

    View3D {
        anchors.fill: parent
        renderMode: View3D.Offscreen
        opacity: Math.min(1, field.load * 2.5)

        environment: ExtendedSceneEnvironment {
            backgroundMode: SceneEnvironment.Transparent
            antialiasingMode: SceneEnvironment.MSAA
            antialiasingQuality: SceneEnvironment.High
            tonemapMode: SceneEnvironment.TonemapModeNone
            glowEnabled: true
            glowStrength: 1.25
            glowIntensity: 0.9
            glowBloom: 0.35
            glowHDRMinimumValue: 0.55
            glowLevel: ExtendedSceneEnvironment.GlowLevel.Two | ExtendedSceneEnvironment.GlowLevel.Three | ExtendedSceneEnvironment.GlowLevel.Four | ExtendedSceneEnvironment.GlowLevel.Five
            glowQualityHigh: true
            depthOfFieldEnabled: true
            depthOfFieldFocusDistance: 700
            depthOfFieldFocusRange: 420
            depthOfFieldBlurAmount: 4
            lightProbe: Texture {
                source: Qt.resolvedUrl("../assets/store-studio.hdr")
                mappingMode: Texture.LightProbe
            }
            probeExposure: 0.9
            probeOrientation: Qt.vector3d(0, field.t * 6, 0)
            vignetteEnabled: true
            vignetteRadius: 0.38
            vignetteStrength: 6
            vignetteColor: "black"
        }

        ProceduralMesh {
            id: tileMesh
            positions: field.mesh ? field.mesh.p : []
            normals: field.mesh ? field.mesh.n : []
            uv0s: field.mesh ? field.mesh.u : []
            indexes: field.mesh ? field.mesh.i : []
        }

        PerspectiveCamera {
            position: Qt.vector3d(0, 430, 560)
            eulerRotation.x: -34
            fieldOfView: 44
            clipNear: 10
            clipFar: 4000
        }

        DirectionalLight {
            eulerRotation: Qt.vector3d(-50, -30, 0)
            brightness: 1.2
            color: "#fff4ea"
        }

        PointLight {
            position: Qt.vector3d(520 * Math.sin(field.t * 0.5), 300, -260 + 200 * Math.cos(field.t * 0.37))
            brightness: 3.2
            color: Qt.lighter(field.tint(520 * Math.sin(field.t * 0.5), -200), 1.3)
            quadraticFade: 0.7
            linearFade: 0
        }

        Repeater3D {
            model: field.cols * field.rows
            delegate: Node {
                id: tile
                required property int index
                readonly property int c: tile.index % field.cols
                readonly property int r: Math.floor(tile.index / field.cols)
                readonly property real bx: (tile.c - (field.cols - 1) / 2) * field.gap + (tile.r % 2) * field.gap * 0.5
                readonly property real bz: 150 - tile.r * field.gap
                readonly property real dc: Math.sqrt(tile.bx * tile.bx + (tile.bz + 250) * (tile.bz + 250))
                readonly property real sink: Math.max(0, Math.min(1, (1 - field.load) * 2.2 - (1 - tile.dc / 1100) * 1.2))
                readonly property real h: field.surf(tile.bx, tile.bz)
                readonly property real gx: field.surf(tile.bx + 8, tile.bz) - tile.h
                readonly property real gz: field.surf(tile.bx, tile.bz + 8) - tile.h
                readonly property real crest: Math.max(0, Math.min(1.3, (tile.h - 3) / 20))
                readonly property real hit: field.impact(tile.bx, tile.bz)
                readonly property color col: field.tint(tile.bx, tile.bz)

                position: Qt.vector3d(tile.bx, tile.h - 320 * tile.sink * tile.sink, tile.bz)
                eulerRotation: Qt.vector3d(-90 + Math.atan(tile.gz / 16) * 57.3, 0, -Math.atan(tile.gx / 16) * 57.3 + 40 * tile.sink)
                scale: Qt.vector3d(0.48, 0.48, 0.48).times(1 - tile.sink)
                visible: tile.sink < 0.999

                Model {
                    geometry: tileMesh
                    materials: PrincipledMaterial {
                        baseColor: Colors.mix(Qt.color("#07060d"), tile.col, 0.06 + 0.2 * Math.min(1, tile.crest))
                        emissiveFactor: Qt.vector3d(tile.col.r + 0.4 * tile.hit, tile.col.g + 0.4 * tile.hit, tile.col.b + 0.4 * tile.hit).times(0.03 + 1.9 * Math.pow(tile.crest, 1.3) + 1.8 * tile.hit)
                        metalness: 0.2
                        roughness: 0.1
                        clearcoatAmount: 1
                        clearcoatRoughnessAmount: 0.03
                    }
                }
            }
        }
    }
}
