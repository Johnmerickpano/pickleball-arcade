import 'package:flutter/material.dart';

import '../game/art/skins.dart';
import '../game/match_config.dart';
import 'arcade_theme.dart';

/// Character cards for every seat, team A vs team B.
class SeatLineup extends StatelessWidget {
  const SeatLineup({
    super.key,
    required this.mode,
    required this.names,
    required this.localSeat,
    required this.emptyLabel,
    this.kits = const {},
  });

  final MatchMode mode;

  /// seat -> player name for filled seats.
  final Map<String, String> names;
  final String? localSeat;

  /// What an empty seat says: "CPU" for the host (the CPU will fill it),
  /// "OPEN" for guests.
  final String emptyLabel;

  /// seat -> kit code, for players who chose one.
  final Map<String, String> kits;

  @override
  Widget build(BuildContext context) {
    final seats = seatOrderFor(mode);
    final teamA = seats.where((s) => s.startsWith('a')).toList()..sort();
    final teamB = seats.where((s) => s.startsWith('b')).toList()..sort();

    final resolved = Kit.resolve(seats, kits);
    Widget card(String s) {
      final name = names[s];
      final filled = name != null;
      final mine = s == localSeat;
      return Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            color: Arcade.panel.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: mine ? Arcade.lime : seatColor(s), width: mine ? 3 : 2),
          ),
          padding: const EdgeInsets.all(6),
          child: Column(children: [
            Expanded(
              child: Opacity(
                opacity: filled ? 1 : 0.35,
                child: CharacterPortrait(
                    seat: s,
                    kit: resolved[s],
                    facing: s.startsWith('a') ? 1 : -1,
                    glow: seatColor(s)),
              ),
            ),
            Text(name ?? emptyLabel,
                overflow: TextOverflow.ellipsis,
                style: Arcade.label(13,
                    color: filled ? Colors.white : Arcade.muted)),
            if (mine) Text('YOU', style: Arcade.label(10, color: Arcade.lime)),
          ]),
        ),
      );
    }

    return Row(children: [
      ...teamA.map(card),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Text('VS', style: Arcade.label(20, color: Arcade.cream)),
      ),
      ...teamB.map(card),
    ]);
  }
}

/// 1 V 1 / 2 V 2 switch.
class ModePicker extends StatelessWidget {
  const ModePicker({super.key, required this.value, required this.onChanged});
  final MatchMode value;
  final ValueChanged<MatchMode>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
          color: const Color(0xFF10153A),
          borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        for (final m in MatchMode.values)
          Expanded(
            child: GestureDetector(
              onTap: onChanged == null ? null : () => onChanged!(m),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: m == value ? Arcade.lime : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(m == MatchMode.singles ? '1 V 1' : '2 V 2',
                    textAlign: TextAlign.center,
                    style: Arcade.label(12,
                        color: m == value ? Arcade.ink : Arcade.muted)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Coral banner for an error message.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key});
  final String message;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Arcade.coral.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Arcade.coral),
        ),
        child: Text(message, style: const TextStyle(color: Colors.white)),
      );
}

/// Small spinner with a label, for "waiting" states.
class WaitingLabel extends StatelessWidget {
  const WaitingLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const SizedBox(
            width: 16,
            height: 16,
            child:
                CircularProgressIndicator(strokeWidth: 2, color: Arcade.lime)),
        const SizedBox(width: 10),
        Flexible(
            child: Text(text,
                textAlign: TextAlign.center,
                style: Arcade.label(12, color: Arcade.muted))),
      ]);
}
