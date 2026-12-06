import 'package:flutter/material.dart';

import '../app/settings.dart';
import '../game/art/skins.dart';
import '../game/match_config.dart';
import '../network/app_services.dart';
import 'arcade_theme.dart';
import 'game_screen.dart';
import 'how_to_play_screen.dart';
import 'lan_lobby_screen.dart';
import 'leaderboard_screen.dart';
import 'lobby_screen.dart';
import 'locker_screen.dart';
import 'matchmaking_screen.dart';
import 'rally_view.dart';
import 'settings_screen.dart';

class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  Difficulty _difficulty = Difficulty.normal;
  _Tab _tab = _Tab.cpu;
  final _services = AppServices.instance;
  late final _name = TextEditingController(text: _services.playerName);

  @override
  void initState() {
    super.initState();
    // First launch: show the rules once before anything else.
    if (!AppSettings.instance.seenHowTo) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _push(const HowToPlayScreen());
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _playAi(MatchMode mode) {
    _push(GameScreen(
        config: MatchConfig(
            mode: mode,
            difficulty: _difficulty,
            seatKits: {'a0': _services.playerKit})));
  }

  void _push(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ArcadeBackground(
        child: SafeArea(
          child: Row(
            children: [
              // Left: logo, the two stars of the show, your name.
              Expanded(
                flex: 11,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 4, 10),
                  child: Column(children: [
                    const FittedBox(child: TitleLogo(scale: 0.75)),
                    Expanded(
                        child: _Showcase(
                            onTap: () => _push(const LockerScreen()))),
                    SizedBox(
                      width: 250,
                      child: TextField(
                        controller: _name,
                        style: Arcade.label(14),
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(
                          labelText: 'YOUR NAME',
                          isDense: true,
                          prefixIcon: Icon(Icons.badge_outlined,
                              color: Arcade.lime, size: 20),
                        ),
                        onChanged: (v) => _services.playerName =
                            v.trim().isEmpty ? 'Player' : v.trim(),
                      ),
                    ),
                  ]),
                ),
              ),
              // Right: pick a way to play (tabs), then only that mode's options.
              Expanded(
                flex: 10,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 10, 20, 10),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          _IconChip(
                            icon: Icons.checkroom_rounded,
                            label: 'LOCKER',
                            onTap: () => _push(const LockerScreen()),
                          ),
                          const SizedBox(width: 8),
                          _IconChip(
                            icon: Icons.help_outline_rounded,
                            label: 'HOW TO PLAY',
                            onTap: () => _push(const HowToPlayScreen()),
                          ),
                          const SizedBox(width: 8),
                          _IconChip(
                            icon: Icons.settings_rounded,
                            onTap: () => _push(const SettingsScreen()),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _ModeTabs(
                          value: _tab,
                          onChanged: (t) => setState(() => _tab = t)),
                      const SizedBox(height: 10),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: KeyedSubtree(
                            key: ValueKey(_tab), child: _tabCard()),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tabCard() {
    final online = _services.online;
    const gap = SizedBox(width: 10);
    Widget button(String label, IconData icon, Color color,
            VoidCallback? onPressed) =>
        Expanded(
          child: ArcadeButton(
            label: label,
            icon: icon,
            color: color,
            compact: true,
            height: 48,
            onPressed: onPressed,
          ),
        );
    Widget card(Color accent, String note, List<Widget> rows) => ArcadePanel(
          accent: accent,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(note,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Arcade.muted, fontSize: 12)),
            const SizedBox(height: 10),
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              rows[i],
            ],
          ]),
        );

    return switch (_tab) {
      _Tab.cpu => card(
            Arcade.lime, 'Practice against the computer. No internet needed.', [
          _DifficultyPicker(
              value: _difficulty,
              onChanged: (d) => setState(() => _difficulty = d)),
          Row(children: [
            button('SINGLES', Icons.person_rounded, Arcade.lime,
                () => _playAi(MatchMode.singles)),
            gap,
            button('DOUBLES', Icons.groups_rounded, Arcade.lime,
                () => _playAi(MatchMode.doubles)),
          ]),
        ]),
      _Tab.hotspot => card(
            Arcade.orange,
            'Friends on the same Wi-Fi or phone hotspot. No internet needed, not ranked.',
            [
              Row(children: [
                button('1 V 1', Icons.wifi_tethering_rounded, Arcade.orange,
                    () => _push(const LanLobbyScreen(mode: MatchMode.singles))),
                gap,
                button('2 V 2', Icons.wifi_tethering_rounded, Arcade.orange,
                    () => _push(const LanLobbyScreen(mode: MatchMode.doubles))),
              ]),
            ]),
      _Tab.online => card(
          Arcade.teal,
          online
              ? 'Ranked matches against players anywhere.'
              : 'Online play needs an internet connection.',
          [
            Row(children: [
              button(
                  'QUICK 1V1',
                  Icons.bolt_rounded,
                  Arcade.teal,
                  online
                      ? () => _push(
                          const MatchmakingScreen(mode: MatchMode.singles))
                      : null),
              gap,
              button(
                  'QUICK 2V2',
                  Icons.bolt_rounded,
                  Arcade.teal,
                  online
                      ? () => _push(
                          const MatchmakingScreen(mode: MatchMode.doubles))
                      : null),
            ]),
            Row(children: [
              button('PRIVATE', Icons.vpn_key_rounded, const Color(0xFF7B8CFF),
                  online ? () => _push(const LobbyScreen()) : null),
              gap,
              button(
                  'RANKING',
                  Icons.emoji_events_rounded,
                  const Color(0xFFFFD447),
                  online ? () => _push(const LeaderboardScreen()) : null),
            ]),
          ],
        ),
    };
  }
}

enum _Tab { cpu, hotspot, online }

/// Small rounded button for the menu's top corner.
class _IconChip extends StatelessWidget {
  const _IconChip({required this.icon, required this.onTap, this.label});
  final IconData icon;
  final String? label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        padding: EdgeInsets.symmetric(horizontal: label == null ? 8 : 12),
        decoration: BoxDecoration(
          color: const Color(0xE6141A46),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Arcade.panelEdge, width: 2),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 18, color: Arcade.lime),
          if (label != null) ...[
            const SizedBox(width: 6),
            Text(label!, style: Arcade.label(11, spacing: 1)),
          ],
        ]),
      ),
    );
  }
}

/// VS CPU / HOTSPOT / ONLINE switch at the top of the menu.
class _ModeTabs extends StatelessWidget {
  const _ModeTabs({required this.value, required this.onChanged});
  final _Tab value;
  final ValueChanged<_Tab> onChanged;

  static const _tabs = [
    (_Tab.cpu, 'VS CPU', Icons.smart_toy_rounded, Arcade.lime),
    (_Tab.hotspot, 'HOTSPOT', Icons.wifi_tethering_rounded, Arcade.orange),
    (_Tab.online, 'ONLINE', Icons.public_rounded, Arcade.teal),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xE610153A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Arcade.panelEdge, width: 2),
      ),
      child: Row(children: [
        for (final (tab, label, icon, color) in _tabs)
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(tab),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(
                  color: tab == value ? color : Colors.transparent,
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(icon,
                      size: 16,
                      color: tab == value ? Arcade.ink : Arcade.muted),
                  const SizedBox(width: 6),
                  Text(label,
                      style: Arcade.label(12,
                          color: tab == value ? Arcade.ink : Arcade.muted,
                          spacing: 1)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// You (left, in your Locker kit) rallying against a rival. Tap to open the
/// Locker.
class _Showcase extends StatelessWidget {
  const _Showcase({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.instance;
    return GestureDetector(
      onTap: onTap,
      child: ListenableBuilder(
        listenable: Listenable.merge([settings.characterId, settings.paddleId]),
        builder: (context, _) {
          final me = settings.kit;
          final rival =
              Kit.resolve(const ['a0', 'b0'], {'a0': me.encode()})['b0']!;
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: RallyView(left: me, right: rival),
          );
        },
      ),
    );
  }
}

class _DifficultyPicker extends StatelessWidget {
  const _DifficultyPicker({required this.value, required this.onChanged});
  final Difficulty value;
  final ValueChanged<Difficulty> onChanged;

  @override
  Widget build(BuildContext context) {
    const colors = {
      Difficulty.easy: Color(0xFF6EE7A8),
      Difficulty.normal: Arcade.lime,
      Difficulty.hard: Arcade.coral,
    };
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
          color: const Color(0xFF10153A),
          borderRadius: BorderRadius.circular(10)),
      child: Row(children: [
        for (final d in Difficulty.values)
          Expanded(
            child: GestureDetector(
              onTap: () => onChanged(d),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: d == value ? colors[d] : Colors.transparent,
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(d.name.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: Arcade.label(10,
                        color: d == value ? Arcade.ink : Arcade.muted,
                        spacing: 0.8)),
              ),
            ),
          ),
      ]),
    );
  }
}
