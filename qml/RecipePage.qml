import QtQuick 2.0
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0
import QtQuick.LocalStorage 2.0
import "recipeparser.js" as Parser

Page {
    id: page

    property string fotoSti: ""

    function aabenDb() {
        return LocalStorage.openDatabaseSync("todo8", "1.0", "Lister", 10000)
    }

    function findIngredienser() {
        fundne.clear()
        var liste = Parser.parseIngredienser(opskriftTekst.text)
        for (var i = 0; i < liste.length; i++) {
            fundne.append({ tekst: liste[i], brug: true })
        }
        fundneLabel.text = fundne.count === 1
                ? "Fandt 1 ingrediens:"
                : "Fandt " + fundne.count + " ingredienser:"
    }

    function antalValgte() {
        var n = 0
        for (var i = 0; i < fundne.count; i++) {
            if (fundne.get(i).brug) n++
        }
        return n
    }

    function opretListe() {
        var navn = listeNavn.text.length > 0 ? listeNavn.text : "Indkøbsliste"
        var nyId = 0
        var db = aabenDb()
        db.transaction(function (tx) {
            tx.executeSql("INSERT INTO lister (navn) VALUES (?)", [navn])
            var r = tx.executeSql("SELECT last_insert_rowid() AS id")
            nyId = r.rows.item(0).id
            for (var i = 0; i < fundne.count; i++) {
                var o = fundne.get(i)
                if (o.brug) {
                    tx.executeSql("INSERT INTO punkter (liste_id, beskrivelse, faerdig, frist) VALUES (?, ?, 0, '')", [nyId, o.tekst])
                }
            }
        })
        pageStack.pop()
    }

    ListModel { id: fundne }

    Component {
        id: fotoPicker
        FilePickerPage {
            nameFilters: [ "*.png", "*.jpg", "*.jpeg" ]
            onSelectedContentPropertiesChanged: page.fotoSti = selectedContentProperties.filePath
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: kolonne.height + Theme.paddingLarge

        Column {
            id: kolonne
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader { title: "Opskrift → indkøbsliste" }

            TextField {
                id: listeNavn
                width: parent.width
                placeholderText: "Indkøbsliste"
                label: "Navn på listen"
                inputMethodHints: Qt.ImhNoPredictiveText
            }

            TextArea {
                id: opskriftTekst
                width: parent.width
                height: Math.max(Theme.itemSizeExtraLarge * 3, implicitHeight)
                placeholderText: "Indsæt opskriftsteksten her...\n(kopiér fx fra Madens Verden)"
                label: "Opskriftstekst"
                wrapMode: TextEdit.Wrap
            }

            Button {
                text: "Find ingredienser"
                preferredWidth: Theme.buttonWidthMedium
                anchors.horizontalCenter: parent.horizontalCenter
                onClicked: findIngredienser()
            }

            ValueButton {
                width: parent.width
                label: "Foto af opskrift"
                value: fotoSti === "" ? "Intet valgt" : "Valgt"
                onClicked: pageStack.push(fotoPicker)
            }

            Image {
                visible: page.fotoSti !== ""
                source: page.fotoSti === "" ? "" : "file://" + page.fotoSti
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                fillMode: Image.PreserveAspectFit
                smooth: true
                cache: false
            }

            Label {
                id: fundneLabel
                visible: fundne.count > 0
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                text: ""
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeSmall
            }

            Column {
                visible: fundne.count > 0
                width: parent.width
                Repeater {
                    model: fundne
                    TextSwitch {
                        text: model.tekst
                        checked: model.brug
                        onCheckedChanged: {
                            fundne.setProperty(index, "brug", checked)
                            opretKnap.text = "Opret indkøbsliste (" + antalValgte() + ")"
                        }
                    }
                }
            }

            Button {
                id: opretKnap
                visible: fundne.count > 0
                text: "Opret indkøbsliste (" + antalValgte() + ")"
                preferredWidth: Theme.buttonWidthMedium
                anchors.horizontalCenter: parent.horizontalCenter
                onClicked: opretListe()
            }
        }
    }
}
