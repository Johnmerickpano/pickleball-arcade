import 'package:flutter/material.dart';

import '../network/app_services.dart';
import '../network/leaderboard_service.dart';
import 'arcade_theme.dart';

class LeaderboardScreen extends StatelessWidget {
  const LeaderboardScreen({super.key});

  static const _medals = [
    Color(0xFFFFD447),
    Color(0xFFD9DEF0),
    Color(0xFFE09A5B)
  ];

  @override
  Widget build(BuildContext context) {
    final services = AppServices.instance;
    return Scaffold(
      body: ArcadeBackground(
        child: SafeArea(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const ArcadeTopBar(
              title: 'LEADERBOARD',
              trailing: Icon(Icons.emoji_events_rounded,
                  color: Arcade.orange, size: 30),
            ),
            Expanded(
              child: StreamBuilder<List<LeaderboardEntry>>(
                stream: services.leaderboard.top(),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Center(
                        child: Text('Could not load: ${snap.error}',
                            style: const TextStyle(color: Arcade.coral)));
                  }
                  if (!snap.hasData)
                    return const Center(
                        child: CircularProgressIndicator(color: Arcade.lime));
                  final rows = snap.data!;
                  if (rows.isEmpty) {
                    return Center(
                      child: Text(
                          'NO MATCHES YET\nWin an online match to get on the board.',
                          textAlign: TextAlign.center,
                          style: Arcade.label(14, color: Arcade.muted)),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                    itemCount: rows.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final e = rows[i];
                      final me = e.uid == services.auth.uid;
                      final medal = i < 3 ? _medals[i] : null;
                      return Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: Arcade.panel.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                              color: me
                                  ? Arcade.lime
                                  : (medal ?? Arcade.panelEdge),
                              width: me ? 3 : 2),
                        ),
                        child: Row(children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: medal ?? const Color(0xFF10153A),
                            ),
                            child: Text('${i + 1}',
                                style: Arcade.label(15,
                                    color: medal != null
                                        ? Arcade.ink
                                        : Colors.white)),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(me ? '${e.name}  (YOU)' : e.name,
                                overflow: TextOverflow.ellipsis,
                                style: Arcade.label(15, spacing: 0.5)),
                          ),
                          _Stat(
                              label: 'W',
                              value: '${e.wins}',
                              color: Arcade.lime),
                          _Stat(
                              label: 'L',
                              value: '${e.losses}',
                              color: Arcade.coral),
                          _Stat(
                              label: 'WIN %',
                              value: (e.winRate * 100).toStringAsFixed(0),
                              color: Arcade.teal),
                        ]),
                      );
                    },
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 64,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(value, style: Arcade.label(18, color: color)),
          Text(label, style: Arcade.label(9, color: Arcade.muted)),
        ]),
      );
}
