import QtQuick
import QtQuick.Shapes
import qs.config

// Чотирипроменева іскра -- спільний знак пульта: ручки повзунків, маркери, вибране.
Item {
    id: root

    property real size: 14
    property color color: Theme.text
    property real glow: 0.5 // м'яке світло навколо, 0 -- без нього
    readonly property real c: size / 2
    readonly property real w: size * 0.12

    width: size
    height: size

    Rectangle {
        anchors.centerIn: parent
        width: root.size * 0.9
        height: width
        radius: width / 2
        color: root.color
        opacity: root.glow * 0.35
        scale: 1.1
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: root.color
            startX: root.c
            startY: 0
            PathQuad { x: root.c + root.size / 2; y: root.c; controlX: root.c + root.w; controlY: root.c - root.w }
            PathQuad { x: root.c; y: root.size; controlX: root.c + root.w; controlY: root.c + root.w }
            PathQuad { x: 0; y: root.c; controlX: root.c - root.w; controlY: root.c + root.w }
            PathQuad { x: root.c; y: 0; controlX: root.c - root.w; controlY: root.c - root.w }
        }
    }
}
