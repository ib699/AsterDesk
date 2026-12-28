import QtQuick
import "."

Text {
    property bool subdued: false
    color: subdued ? Theme.muted : Theme.text
    font.family: Theme.uiFont
    font.pixelSize: 14
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
}
