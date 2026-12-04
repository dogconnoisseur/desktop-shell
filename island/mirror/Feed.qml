import QtQuick
import QtMultimedia

// Live, mirrored webcam image. Loaded only while the mirror is open, so the
// camera (and its light) turns off as soon as it closes.
Item {
    CaptureSession {
        camera: Camera { active: true }
        videoOutput: output
    }
    VideoOutput {
        id: output
        anchors.fill: parent
        fillMode: VideoOutput.PreserveAspectCrop
        transform: Scale { origin.x: output.width / 2; xScale: -1 }   // mirror image
    }
}
