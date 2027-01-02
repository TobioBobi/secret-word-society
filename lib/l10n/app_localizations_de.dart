// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get sessionRestoreFailed =>
      'Die vorherige Spielsitzung konnte nicht wiederhergestellt werden. Ihr könnt ein neues Spiel starten.';

  @override
  String get play => 'Spielen';

  @override
  String get gameGuide => 'Spielanleitung';

  @override
  String get guideRevealTitle => 'Rollenverteilung';

  @override
  String get guideReveal =>
      'Schaut reihum auf eure Karte und gebt das Handy weiter.';

  @override
  String get guideGroupCard => 'Wort';

  @override
  String get guideImposterCard => 'Imposter';

  @override
  String get guideExampleWord => 'Popcorn';

  @override
  String get guideExampleHint => 'Kino';

  @override
  String get guideFirstPlayer => 'Anna';

  @override
  String get guideSecondPlayer => 'Ben';

  @override
  String get guideThirdPlayer => 'Cleo';

  @override
  String get guideDiscussTitle => 'Hinweise geben';

  @override
  String get guideDiscuss =>
      'Gebt reihum einen Hinweis, ohne das Wort zu verraten.';

  @override
  String get guideCrunchy => 'knusprig';

  @override
  String get guideSalty => 'salzig';

  @override
  String get guideMovieBreak => 'Filmpause';

  @override
  String get guideVoteTitle => 'Verdacht bestätigen';

  @override
  String get guideVote =>
      'Stimmt ab, wer der Imposter ist, und bestätigt euren Verdacht in der App.';

  @override
  String get guideResultWord => 'Popcorn!';

  @override
  String get guideResultRole => 'Imposter enttarnt.';

  @override
  String get guideResultWin => 'Die Gruppe gewinnt.';

  @override
  String get settings => 'Einstellungen';

  @override
  String get imposterCount => 'Imposter-Anzahl';

  @override
  String get moreImposters => 'Mehr Imposter';

  @override
  String get fewerImposters => 'Weniger Imposter';

  @override
  String selectedImposters(String count) {
    return 'Imposter-Anzahl: $count';
  }

  @override
  String get appTitle => 'Secret Word Society';

  @override
  String get groupPhase => 'Eure Gruppe';

  @override
  String get groupTitle => 'Wer ist dabei?';

  @override
  String get groupIntro =>
      'Ab drei Personen wird geblufft. Tragt euch der Reihe nach ein.';

  @override
  String get nameLabel => 'Name';

  @override
  String get nameHint => 'Wer spielt noch mit?';

  @override
  String get addName => 'Name hinzufügen';

  @override
  String get nameEmpty => 'Bitte gib einen Namen ein.';

  @override
  String get nameDuplicate =>
      'Dieser Name ist schon dabei. Wählt einen anderen Namen oder Spitznamen.';

  @override
  String get emptyGroup => 'Euer Geheimbund wartet auf die erste Person.';

  @override
  String playerCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Personen',
      one: '1 Person',
      zero: 'Noch keine Personen',
    );
    return '$_temp0';
  }

  @override
  String removePlayer(String name) {
    return '$name entfernen';
  }

  @override
  String playersMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Noch $count Personen bis zum Start.',
      one: 'Noch 1 Person bis zum Start.',
    );
    return '$_temp0';
  }

  @override
  String roundSummary(String imposters) {
    return '$imposters Imposter';
  }

  @override
  String get startRound => 'Runde starten';

  @override
  String get roundDuration => 'Rundendauer';

  @override
  String get shortenDuration => '15 Sekunden kürzer';

  @override
  String get extendDuration => '15 Sekunden länger';

  @override
  String selectedDuration(String duration) {
    return 'Rundendauer: $duration Minuten';
  }

  @override
  String get startingRound => 'Runde wird vorbereitet …';

  @override
  String get catalogFailed =>
      'Die Wörter konnten nicht geladen werden. Bitte versuche den Rundenstart erneut.';

  @override
  String handoffProgress(int current, int total) {
    return 'Person $current von $total';
  }

  @override
  String handoffTitle(String name) {
    return 'Handy an $name.';
  }

  @override
  String handoffNextTitle(String name) {
    return 'Gib weiter an $name.';
  }

  @override
  String get handoffFirstPrompt => 'Handy an';

  @override
  String get handoffNextPrompt => 'Gib weiter an';

  @override
  String get handoffIntro => 'Nur du schaust auf den Bildschirm.';

  @override
  String get secretConcealed => 'Dein Geheimnis bleibt verdeckt.';

  @override
  String get editGroup => 'Gruppe bearbeiten';

  @override
  String get peekSecret => 'Geheimnis kurz ansehen';

  @override
  String get peekAccessibilityHint =>
      'Aktivieren zum Ansehen und Vorlesen. Wird nach acht Sekunden automatisch verdeckt.';

  @override
  String get curtainYourTurn => 'Du bist dran';

  @override
  String get curtainInstruction => 'Hochziehen und halten';

  @override
  String get curtainRelease => 'Loslassen verdeckt';

  @override
  String get nextPlayer => 'Weiter';

  @override
  String get concealAndHandoff => 'Verdecken und weitergeben';

  @override
  String privateTitle(String name) {
    return 'Nur für $name.';
  }

  @override
  String get privateIntro => 'Nur du schaust auf den Bildschirm.';

  @override
  String get secretWord => 'Dein geheimes Wort';

  @override
  String get imposterTitle => 'IMPOSTER';

  @override
  String get imposterRole => 'Du bist der Imposter';

  @override
  String get secretHint => 'Dein Hinweis';

  @override
  String get readyPhase => 'Eure Runde';

  @override
  String get readyTitle => 'Alle eingeweiht?';

  @override
  String get readyIntro =>
      'Gebt reihum einen Hinweis. Verratet das Wort nicht.';

  @override
  String get readyCard => 'Alle Geheimnisse sind verteilt.';

  @override
  String get timeUpTitle => 'Zeit ist um!';

  @override
  String startDiscussion(String duration) {
    return '$duration starten';
  }

  @override
  String get discussionPhase => 'Hinweise & Bluff';

  @override
  String get discussionTitle => 'Jetzt wird geblufft.';

  @override
  String discussionRemaining(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds Sekunden',
      one: '1 Sekunde',
    );
    return 'Noch $_temp0';
  }

  @override
  String get votingPhase => 'Eure Abstimmung';

  @override
  String get votingTitle => 'Wem vertraut ihr nicht?';

  @override
  String get votingIntro =>
      'Stimmt mündlich ab, wer der Imposter ist. Bei Gleichstand stimmt ihr erneut ab.';

  @override
  String get votingCard => 'Die Zeit ist um. Einigt euch auf eine Person.';

  @override
  String get selectSuspect => 'Person auswählen';

  @override
  String confirmSuspect(String name) {
    return '$name verdächtigen';
  }

  @override
  String get revealPhase => 'Gleich wird enthüllt';

  @override
  String get revealTitle => 'Wer hat geblufft?';

  @override
  String get revealIntro =>
      'Euer Verdacht steht fest. Gleich erfahrt ihr die Wahrheit.';

  @override
  String revealRemaining(int seconds) {
    String _temp0 = intl.Intl.pluralLogic(
      seconds,
      locale: localeName,
      other: '$seconds Sekunden',
      one: '1 Sekunde',
    );
    return 'Enthüllung in $_temp0';
  }

  @override
  String get resultPhase => 'Die Auflösung';

  @override
  String get groupWinTitle => 'Erwischt!';

  @override
  String get imposterWinTitle => 'Gut geblufft!';

  @override
  String groupWinIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ihr habt alle Imposter entlarvt.',
      one: 'Ihr habt den Imposter entlarvt.',
    );
    return '$_temp0';
  }

  @override
  String imposterWinIntro(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die Imposter haben euch ausgetrickst.',
      one: 'Der Imposter hat euch ausgetrickst.',
    );
    return '$_temp0';
  }

  @override
  String get groupWins => 'Die Gruppe gewinnt.';

  @override
  String imposterWins(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die Imposter gewinnen.',
      one: 'Der Imposter gewinnt.',
    );
    return '$_temp0';
  }

  @override
  String get resultSuspect => 'Euer Verdacht';

  @override
  String resultImposter(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Die Imposter waren',
      one: 'Der Imposter war',
    );
    return '$_temp0';
  }

  @override
  String resultImposterPlayer(String name) {
    return '$name, Imposter';
  }

  @override
  String resultCorrectSuspect(String name) {
    return '$name, richtig verdächtigt';
  }

  @override
  String resultIncorrectSuspect(String name) {
    return '$name, falsch verdächtigt';
  }

  @override
  String get resultWord => 'Das geheime Wort';

  @override
  String get nextRound => 'Noch eine Runde';

  @override
  String get leaveRoundTitle => 'Runde verlassen?';

  @override
  String get skipTimer => 'Timer überspringen';

  @override
  String get skipTimerTitle => 'Timer überspringen?';

  @override
  String get leaveRoundBody =>
      'Die aktuelle Runde wird verworfen. Eure Namen bleiben erhalten.';

  @override
  String get keepPlaying => 'Weiterspielen';

  @override
  String get leaveRound => 'Runde verlassen';

  @override
  String rerollAvatar(String name) {
    return 'Neuer Avatar für $name';
  }

  @override
  String get renamePlayer => 'Name ändern';

  @override
  String get cancelEdit => 'Abbrechen';

  @override
  String get saveName => 'Übernehmen';

  @override
  String get groupFull => 'Eure Gruppe ist mit 14 Personen vollständig.';

  @override
  String get multipleImposterRole => 'Du bist ein Imposter';

  @override
  String get multipleVotingIntro =>
      'Findet alle Imposter. Stimmt mündlich ab und wählt nur die Personen aus, die ihr verdächtigt. Bei Gleichstand stimmt ihr erneut ab.';

  @override
  String get multipleVotingCard =>
      'Die Zeit ist um. Für den Gruppensieg müsst ihr alle Imposter und keine andere Person auswählen.';

  @override
  String confirmSuspects(int count) {
    return '$count Personen verdächtigen';
  }

  @override
  String photoFor(String name) {
    return 'Foto für $name';
  }

  @override
  String get photoPosition =>
      'Halte dein Gesicht in den ovalen Rahmen und löse selbst aus.';

  @override
  String get photoPreview => 'Vorschau des Spielerfotos';

  @override
  String get photoWorking => 'Foto wird verarbeitet';

  @override
  String get photoPermission =>
      'Kein Kamerazugriff. Du kannst mit deinem bisherigen Bild weiterspielen. Erlaube die Kamera bei Bedarf in den Android-App-Einstellungen.';

  @override
  String get photoNoCamera =>
      'Keine Frontkamera verfügbar. Spiele mit deinem bisherigen Bild weiter.';

  @override
  String get photoNoFace =>
      'Kein Gesicht erkannt. Halte dein Gesicht gut beleuchtet in den Rahmen und nimm erneut auf.';

  @override
  String get photoManyFaces =>
      'Mehrere Gesichter erkannt. Bitte nur eine Person aufnehmen.';

  @override
  String get photoLandmarks =>
      'Gesicht nicht deutlich erkannt. Schau gerade in die Kamera und nimm erneut auf.';

  @override
  String get photoFailed =>
      'Das Foto konnte nicht verarbeitet werden. Bitte erneut versuchen.';

  @override
  String get takePhoto => 'Foto aufnehmen';

  @override
  String get photoRetry => 'Erneut versuchen';

  @override
  String get usePhoto => 'Übernehmen';

  @override
  String get rollEffect => 'Effekt würfeln';

  @override
  String get retakePhoto => 'Neu aufnehmen';

  @override
  String get cancelPhoto => 'Abbrechen';

  @override
  String get removePhoto => 'Foto entfernen';

  @override
  String get effectNose => 'Große Nase';

  @override
  String get effectEyes => 'Große Augen';

  @override
  String get effectWide => 'Breites Gesicht';

  @override
  String get effectSwirl => 'Strudel';

  @override
  String get privacyAndLicenses => 'Datenschutz und Lizenzen';

  @override
  String get licenses => 'Lizenzen';

  @override
  String get photoPrivacy =>
      'Spielerfotos sind freiwillig. Die Kamera wird nur für deine Aufnahme geöffnet. Bilder und erkannte Gesichtsmerkmale werden auf diesem Gerät verarbeitet und nicht hochgeladen. Spielsitzung, Ausgangsfoto, Gesichtsmerkmale und gefiltertes Bild werden zur Wiederherstellung nach Systemunterbrechungen im privaten App-Speicher gesichert. Sie sind von Cloud-Sicherungen und Geräteübertragungen ausgeschlossen. Beim Ersetzen oder Entfernen eines Fotos werden seine Daten aus der Sicherung entfernt. Beim bewussten Sitzungsende oder Geräteneustart wird die Sicherung verworfen, spätestens beim nächsten App-Start. Es gibt keine Galerieablage und keinen Export. Temporäre Aufnahmedateien werden nach der Verarbeitung gelöscht; nach einem unerwarteten Prozessende beim nächsten App-Start.\n\nDie Gesichtserkennung verwendet Google ML Kit mit einem mitgelieferten Modell und funktioniert auch bei der ersten Nutzung offline. Laut Google kann das SDK Geräte- und App-Informationen sowie Nutzungs- und Leistungsmetriken an Google senden und Server für Updates kontaktieren. Fotos und Erkennungsergebnisse werden dabei nicht an Google gesendet. Google verarbeitet diese Metriken für Diagnose, Wartung und Verbesserung der APIs.\n\nWeitere Informationen: https://developers.google.com/ml-kit/terms und https://policies.google.com/privacy. Die Lizenzansicht enthält außerdem die Bedingungen und Quellen der verwendeten Bibliotheken.';

  @override
  String get photoCaptureFailed =>
      'Die Kamera konnte kein Foto aufnehmen. Bitte erneut versuchen.';

  @override
  String get photoDecodeFailed =>
      'Das aufgenommene Bild konnte nicht gelesen werden. Bitte neu aufnehmen.';

  @override
  String get photoDetectionFailed =>
      'Die Gesichtserkennung konnte nicht gestartet werden. Bitte erneut versuchen.';

  @override
  String get photoEffectFailed =>
      'Der Fotoeffekt konnte nicht berechnet werden. Bitte erneut würfeln oder neu aufnehmen.';

  @override
  String get effectAlien => 'Alien';

  @override
  String get effectCheeks => 'Hamsterbacken';

  @override
  String get effectGrin => 'Riesengrinsen';

  @override
  String get effectEgghead => 'Eierkopf';

  @override
  String get effectSquashed => 'Quetschkopf';

  @override
  String get effectAsymmetric => 'Schiefgesicht';

  @override
  String get effectMini => 'Mini-Gesicht';

  @override
  String get effectMirror => 'Spiegelgesicht';

  @override
  String get effectJelly => 'Wackelpudding';

  @override
  String get effectFisheye => 'Fischauge';

  @override
  String get effectGreen => 'Grüner Alien';

  @override
  String get effectIce => 'Eisaugen';

  @override
  String get effectPink => 'Pinke Hamsterbacken';

  @override
  String get effectMono => 'Schwarzweiß-Fischauge';

  @override
  String get effectSepia => 'Sepia-Schnurrbart';

  @override
  String get effectRetro => 'Retro-Brille';

  @override
  String get effectSunset => 'Sonnenparty';

  @override
  String get effectComic => 'Comicgrinsen';

  @override
  String get effectSunglasses => 'Riesensonnenbrille';

  @override
  String get effectMoustache => 'Schnurrbart';

  @override
  String get effectClown => 'Clownsnase';

  @override
  String get effectPatch => 'Augenklappe';

  @override
  String get effectCrown => 'Krone';

  @override
  String get effectPartyHat => 'Partyhut';

  @override
  String get effectCatEars => 'Katzenohren';

  @override
  String get effectBunnyEars => 'Hasenohren';

  @override
  String get effectFlower => 'Blume';

  @override
  String get effectStars => 'Sternenrahmen';

  @override
  String get effectConfetti => 'Konfetti';

  @override
  String get effectBurst => 'Comicexplosion';

  @override
  String get effectPirate => 'Pirat';

  @override
  String get effectAstronaut => 'Astronaut';

  @override
  String get effectRoyal => 'Königlich';

  @override
  String get effectDiscoAlien => 'Disco-Alien';
}
