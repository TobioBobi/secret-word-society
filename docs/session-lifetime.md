# Sitzungslebensdauer (Issue #114)

Die Android-App sichert die Gruppe und die aktuelle Runde einschließlich übernommener Fotos im privaten, von Sicherungen ausgeschlossenen App-Verzeichnis. Die Sicherung enthält nur eine Sitzung. Ein Android-Task-Kennzeichen und der Boot-Zähler begrenzen die Wiederherstellung auf dieselbe Sitzung. Beim bewussten Beenden wird die Sicherung verworfen; verwaiste Daten werden beim nächsten Start entfernt. Unvollständige oder ungültige Sicherungen führen zu einer Meldung am Startbildschirm.

Der Diskussionstimer verwendet weiterhin seine absolute Endzeit. Ein nativer, abbrechbarer Timer versucht das Signal auch im Hintergrund abzuspielen, solange Android dem Prozess Laufzeit gewährt. Bei eingefrorenem oder beendetem Prozess, Geräteschlaf oder unterdrückter Audioausgabe kann das Signal ausfallen. Es wird nicht verspätet nachgeholt. Die Abstimmung bleibt unabhängig von der Audioausgabe erreichbar. Der Auflösungs-Countdown speichert seine verbleibende Zeit und setzt sich nach einer Unterbrechung fort.

Der Android-Fensterstatus hält die Anzeige während der sichtbaren aktiven Runde wach (Übergabe, Geheimnis, Bereit-Ansicht, Diskussion, Abstimmung und Auflösung). Die Auflösung beendet das Wachhalten. Der Power-Knopf bleibt verfügbar.

Die bisherige Regel zum Verwerfen eines Spielstands bei jedem Prozessende aus den MVP-Dokumenten ist durch diese Sitzungslebensdauer ersetzt.
