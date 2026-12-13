import QtQuick
import QtQuick.Shapes

/**
 * Conical rainbow of the bounce screensaver: the six colors evenly spaced, looping back to
 * the first. Shared by the corner marks and the finale's frame, so their pieces line up.
 */
ConicalGradient {
    id: root

    required property list<color> colors

    GradientStop { position: 0 / 6; color: root.colors[0] }
    GradientStop { position: 1 / 6; color: root.colors[1] }
    GradientStop { position: 2 / 6; color: root.colors[2] }
    GradientStop { position: 3 / 6; color: root.colors[3] }
    GradientStop { position: 4 / 6; color: root.colors[4] }
    GradientStop { position: 5 / 6; color: root.colors[5] }
    GradientStop { position: 6 / 6; color: root.colors[0] }
}
