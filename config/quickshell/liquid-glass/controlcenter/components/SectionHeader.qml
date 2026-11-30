import QtQuick
import "../../themes"

// Eyebrow + title + description block shown atop each section's content
// (≈ JSX section header: "Personalization · Appearance & Themes").
Column {
    id: root

    property string eyebrow: ""
    property string title: ""
    property string description: ""

    spacing: 4

    Text {
        visible: root.eyebrow !== ""
        // Editorial themes: a quiet caption, no HUD brackets.
        text: Material3.chromeEdges ? root.eyebrow : "[ " + root.eyebrow.toUpperCase() + " ]"
        color: Material3.chromeEdges ? Material3.on.surfaceVariant : Material3.tertiary
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.labelSize
        font.weight: Font.Bold
        font.letterSpacing: 1.4
    }
    Text {
        text: root.title
        color: Material3.on.surface
        font.family: Material3.chromeEdges ? Material3.fontFamily : Material3.fontFamilyMono
        font.pixelSize: Material3.chromeEdges ? 34 : Material3.headlineSize
        font.weight: Material3.chromeEdges ? Font.Light : Font.Bold
        font.letterSpacing: Material3.chromeEdges ? -0.5 : 0.5
    }
    Text {
        visible: root.description !== ""
        width: root.width
        text: root.description
        color: Material3.on.surfaceVariant
        font.family: Material3.fontFamilyMono
        font.pixelSize: Material3.bodySize
        wrapMode: Text.WordWrap
    }
}
