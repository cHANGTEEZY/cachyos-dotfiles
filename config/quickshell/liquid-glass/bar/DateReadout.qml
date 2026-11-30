import QtQuick
import Quickshell
import "../themes"

// Today's date, bracketed and uppercased so it reads as a HUD readout rather
// than a caption.
//
// This is the widget that used to live in WindowTitle.qml — the module was
// named for a window title but has always rendered the date. Splitting them
// lets the name mean what it says and makes both independently toggleable.
Item {
    id: root
    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    SystemClock {
        id: clk
        precision: SystemClock.Minutes
    }

    Text {
        id: label
        // Editorial themes drop the HUD brackets.
        text: Material3.chromeEdges
            ? Qt.formatDate(clk.date, "ddd d MMM").toUpperCase()
            : "[ " + Qt.formatDate(clk.date, "ddd MMM d").toUpperCase() + " ]"
        color: Material3.on.surfaceVariant
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.labelSize
        font.letterSpacing: 1.2
        horizontalAlignment: Text.AlignHCenter
    }
}
