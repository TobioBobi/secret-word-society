import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'data/word_catalog_loader.dart';
import 'game/game_session.dart';
import 'l10n/app_localizations.dart';
import 'platform/round_interstitial.dart';
import 'ui/party_theme.dart';
import 'ui/session_screen.dart';
import 'ui/start_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const storage = MethodChannel('secret_word_society/session');
  String? saved;
  try {
    saved = await storage.invokeMethod<String>('load');
  } on MissingPluginException {
    // Session persistence is supported by Android.
  } on PlatformException {
    saved = 'invalid';
  }
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Cutouts (DiceBear)',
    ], await rootBundle.loadString('assets/licenses/cutouts.txt'));
  });
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Photo capture and face detection (native)',
    ], await rootBundle.loadString('assets/licenses/photo-native.txt'));
  });
  runApp(
    MyApp(
      savedSession: saved,
      saveSession: (value) {
        unawaited(
          storage.invokeMethod<void>('save', value).catchError((Object error) {
            debugPrint('Session save unavailable');
          }),
        );
      },
      showRoundInterstitial: RoundInterstitial.enabled
          ? RoundInterstitial.showIfReady
          : null,
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.catalogLoader,
    this.savedSession,
    this.saveSession,
    this.now = DateTime.now,
    this.photoEditorLauncher,
    this.showRoundInterstitial,
  });

  final String? savedSession;
  final ValueChanged<String>? saveSession;
  final CatalogLoader? catalogLoader;
  final DateTime Function() now;
  final PhotoEditorLauncher? photoEditorLauncher;
  final Future<void> Function()? showRoundInterstitial;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late GameSession _session;
  bool _inGame = false;
  bool _restoreFailed = false;
  bool _saveScheduled = false;
  String _lastDraft = '';
  final _name = TextEditingController();

  @override
  void initState() {
    super.initState();
    _session = GameSession();
    final saved = widget.savedSession;
    if (saved != null) {
      try {
        final data = jsonDecode(saved) as Map<String, dynamic>;
        final restored = GameSession.restore(
          data['session'] as Map<String, dynamic>,
        );
        final name = data['name'] as String;
        final inGame = data['inGame'] as bool;
        if (!inGame && restored.round != null) {
          throw const FormatException('Round without game screen');
        }
        _name.text = name;
        _inGame = inGame;
        _session = restored;
      } catch (_) {
        _restoreFailed = true;
      }
    }
    _lastDraft = _name.text;
    _name.addListener(_onDraftChanged);
    _scheduleSave();
  }

  void _onDraftChanged() {
    if (_lastDraft == _name.text) return;
    _lastDraft = _name.text;
    _scheduleSave();
  }

  void _scheduleSave() {
    if (widget.saveSession == null || _saveScheduled) return;
    _saveScheduled = true;
    scheduleMicrotask(() {
      _saveScheduled = false;
      if (!mounted) return;
      widget.saveSession!(
        jsonEncode({
          'session': _session.snapshot(now: widget.now()),
          'name': _name.text,
          'inGame': _inGame,
        }),
      );
    });
  }

  Widget _buildSession(BuildContext context) => SessionScreen(
    session: _session,
    nameController: _name,
    catalogLoader: widget.catalogLoader ?? loadWordCatalog,
    now: widget.now,
    photoEditorLauncher: widget.photoEditorLauncher,
    showRoundInterstitial: widget.showRoundInterstitial,
    onSessionChanged: _scheduleSave,
    onEntered: () {
      _inGame = true;
      _scheduleSave();
    },
    onExited: () {
      _inGame = false;
      _scheduleSave();
    },
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildPartyTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      initialRoute: _inGame ? '/game' : '/',
      routes: {
        '/': (context) => StartScreen(
          buildSession: _buildSession,
          restorationFailed: _restoreFailed,
        ),
        '/game': _buildSession,
      },
    );
  }
}
