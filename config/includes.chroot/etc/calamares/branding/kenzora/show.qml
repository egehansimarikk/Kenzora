import QtQuick 2.0
import calamares.slideshow 1.0

Presentation {
    id: presentation

    function nextSlide() {
        presentation.goToNextSlide();
    }

    Timer {
        id: advanceTimer
        interval: 8000
        running: presentation.activatedInCalamares
        repeat: true
        onTriggered: nextSlide()
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#0d1117"

            Column {
                anchors.centerIn: parent
                spacing: 16
                width: parent.width * 0.8

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Kenzora 13 (Trixie)"
                    color: "#e6edf3"
                    font.pixelSize: 32
                    font.bold: true
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    text: "Debian 13 (Trixie) tabanlı, temiz ve performans odaklı Cinnamon masaüstü deneyimi. APT ve Flathub ile hızlı ve güvenilir uygulama yönetimi."
                    color: "#8b949e"
                    font.pixelSize: 16
                }
            }
        }
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#0d1117"

            Column {
                anchors.centerIn: parent
                spacing: 16
                width: parent.width * 0.8

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Yüksek Çözünürlüklü & Düşük Gecikmeli Ses"
                    color: "#58a6ff"
                    font.pixelSize: 26
                    font.bold: true
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    text: "PipeWire ve WirePlumber altyapısı, harici USB DAC ve IEM cihazları için 24-bit / 44.1kHz–192kHz dinamik örnekleme geçişiyle kutudan çıktığı gibi hazırdır."
                    color: "#8b949e"
                    font.pixelSize: 16
                }
            }
        }
    }

    Slide {
        Rectangle {
            anchors.fill: parent
            color: "#0d1117"

            Column {
                anchors.centerIn: parent
                spacing: 16
                width: parent.width * 0.8

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Oyun ve Çevre Birimi Uyumluluğu"
                    color: "#58a6ff"
                    font.pixelSize: 26
                    font.bold: true
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    wrapMode: Text.WordWrap
                    horizontalAlignment: Text.AlignHCenter
                    text: "Düşük gecikmeli ağ (BBR), oyun sysctl iyileştirmeleri ve WebHID fare/klavye udev kuralları önyüklü olarak gelir."
                    color: "#8b949e"
                    font.pixelSize: 16
                }
            }
        }
    }

    function onActivate() {
        presentation.currentSlide = 0;
    }

    function onLeave() {
    }
}
