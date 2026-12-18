import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/account.dart';
import '../services/assistant.dart';
import '../services/spotter.dart';
import '../services/voice.dart';
import '../state/kitchen.dart';
import 'screens/pantry_screen.dart';
import 'screens/shopping_screen.dart';
import 'screens/thali_screen.dart';
import 'theme/tokens.dart';
import 'widgets/controls.dart';
import 'widgets/icons.dart';

/// Everything the app talks to. Swap any of it in a test.
class Services {
  const Services({
    required this.account,
    required this.assistant,
    required this.spotter,
    required this.speaker,
    required this.microphone,
  });

  final Account account;
  final Assistant assistant;
  final Spotter spotter;
  final Speaker speaker;
  final Microphone microphone;
}

class AlfredoApp extends StatelessWidget {
  const AlfredoApp({super.key, required this.kitchen, required this.services});

  final Kitchen kitchen;
  final Services services;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<Kitchen>.value(value: kitchen),
      Provider<Account>.value(value: services.account),
      Provider<Assistant>.value(value: services.assistant),
      Provider<Spotter>.value(value: services.spotter),
      Provider<Speaker>.value(value: services.speaker),
      Provider<Microphone>.value(value: services.microphone),
    ],
    child: MaterialApp(
      title: 'Alfredo',
      // A mouse can pull the shelf along too.
      scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: PointerDeviceKind.values.toSet()),
      debugShowCheckedModeBanner: false,
      color: Tone.steel,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Anek',
        fontFamilyFallback: const ['Anek Devanagari'],
        scaffoldBackgroundColor: Tone.steel,
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Tone.turmeric,
          primary: Tone.tamarind,
          onPrimary: Tone.bright,
          secondary: Tone.turmeric,
          onSecondary: Tone.tamarind,
          surface: Tone.bright,
          onSurface: Tone.tamarind,
          error: Tone.chilli,
        ),
        textSelectionTheme: const TextSelectionThemeData(
          cursorColor: Tone.tamarind,
          selectionColor: Color(0x66F0AC12),
          selectionHandleColor: Tone.turmericDeep,
        ),
        tooltipTheme: TooltipThemeData(
          decoration: BoxDecoration(color: Tone.tamarind, borderRadius: BorderRadius.circular(8)),
          textStyle: anek(14.5, weight: 540, color: Tone.bright),
        ),
      ),
      home: const Shell(),
    ),
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  late final Timer _minute;

  @override
  void initState() {
    super.initState();
    // "As soon as possible" moves on with the clock.
    var last = DateTime.now().minute;
    _minute = Timer.periodic(const Duration(seconds: 5), (_) {
      final m = DateTime.now().minute;
      if (m != last) context.read<Kitchen>().touch();
      last = m;
    });
  }

  @override
  void dispose() {
    _minute.cancel();
    super.dispose();
  }

  static const _tabs = [(Glyph.thali, 'Thali'), (Glyph.jar, 'Pantry'), (Glyph.bag, 'Shopping')];

  void _go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final wide = sideBySide(context);
    final low = MediaQuery.sizeOf(context).height < 600;
    final toBuy = context.select<Kitchen, int>((k) => k.shopping.length - k.shopping.where((m) => k.isTicked(m.ingredient.id)).length);
    final pages = IndexedStack(
      index: _tab,
      children: [
        for (final (i, page) in [
          const ThaliScreen(),
          const PantryScreen(),
          ShoppingScreen(onThali: () => _go(0)),
        ].indexed)
          // Pages that are not on screen do not animate.
          TickerMode(enabled: i == _tab, child: page),
      ],
    );
    final items = [
      for (final (i, (glyph, text)) in _tabs.indexed)
        _Tab(glyph, text, on: i == _tab, onPressed: () => _go(i), count: i == 2 ? toBuy : 0, wide: wide),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Tone.steel,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: PopScope(
        canPop: _tab == 0,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _go(0);
        },
        child: Scaffold(
          backgroundColor: Tone.steel,
          body: SafeArea(
            bottom: false,
            child: wide
                ? Row(
                    children: [
                      SizedBox(
                        width: low ? 84 : 112,
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, spacing: 10, children: items),
                      ),
                      Expanded(child: pages),
                    ],
                  )
                : pages,
          ),
          bottomNavigationBar: wide
              ? null
              : DecoratedBox(
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: Tone.line, width: 1.2))),
                  child: SafeArea(
                    top: false,
                    child: Row(children: [for (final t in items) Expanded(child: t)]),
                  ),
                ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab(this.glyph, this.text, {required this.on, required this.onPressed, required this.count, required this.wide});
  final Glyph glyph;
  final String text;
  final bool on;
  final VoidCallback onPressed;
  final int count;
  final bool wide;

  @override
  Widget build(BuildContext context) => Press(
    onPressed: onPressed,
    selected: on,
    label: count > 0 ? '$text, $count to buy' : text,
    excludeChild: true,
    give: .94,
    child: Container(
      height: wide ? 78 : 58,
      width: wide ? 88 : null,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              GlyphIcon(glyph, size: wide ? 29 : 26, weight: on ? 2.5 : 1.9, color: on ? Tone.tamarind : Tone.wet),
              if (count > 0)
                Positioned(
                  left: wide ? 21 : 18,
                  top: -5,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 19),
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(color: Tone.turmeric, borderRadius: BorderRadius.circular(10)),
                    child: Text('$count', textAlign: TextAlign.center, textScaler: TextScaler.noScaling, style: anek(12.5, weight: 760, height: 1.2)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            text,
            textScaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2),
            style: anek(14, weight: on ? 720 : 520, width: 96, height: 1.2, color: on ? Tone.tamarind : Tone.wet),
          ),
        ],
      ),
    ),
  );
}
