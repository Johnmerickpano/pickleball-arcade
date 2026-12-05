import 'package:flutter/material.dart';

import '../app/settings.dart';
import '../app/sfx.dart';
import 'arcade_theme.dart';

/// Sound, music, vibration, control size and left-handed layout. Changes
/// save immediately and apply to the next match.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppSettings.instance;
    return Scaffold(
      body: ArcadeBackground(
        child: SafeArea(
          child: Column(children: [
            const ArcadeTopBar(title: 'SETTINGS'),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ArcadePanel(
                        title: 'SOUND',
                        accent: Arcade.teal,
                        child: Column(children: [
                          _Toggle(
                            icon: Icons.volume_up_rounded,
                            label: 'Sound effects',
                            value: s.sound,
                            onChanged: (on) {
                              if (on) Sfx.instance.play(Sound.hit);
                            },
                          ),
                          _Toggle(
                            icon: Icons.music_note_rounded,
                            label: 'Menu music',
                            value: s.music,
                          ),
                          _Toggle(
                            icon: Icons.vibration_rounded,
                            label: 'Vibration on hits',
                            value: s.vibration,
                            onChanged: (on) {
                              if (on) Sfx.instance.vibrate(ms: 60);
                            },
                          ),
                        ]),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ArcadePanel(
                        title: 'CONTROLS',
                        accent: Arcade.lime,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text('BUTTON SIZE',
                                style: Arcade.label(11, color: Arcade.muted)),
                            const SizedBox(height: 6),
                            _SizePicker(value: s.controlSize),
                            const SizedBox(height: 4),
                            _Toggle(
                              icon: Icons.swap_horiz_rounded,
                              label: 'Left-handed (joystick right)',
                              value: s.leftHanded,
                            ),
                            const SizedBox(height: 6),
                            SizedBox(
                              height: 74,
                              child: _LayoutPreview(settings: s),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle({
    required this.icon,
    required this.label,
    required this.value,
    this.onChanged,
  });

  final IconData icon;
  final String label;
  final ValueNotifier<bool> value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: value,
      builder: (_, on, __) => Row(children: [
        Icon(icon, color: on ? Arcade.lime : Arcade.muted, size: 22),
        const SizedBox(width: 12),
        Expanded(
            child: Text(label,
                style: const TextStyle(color: Colors.white, fontSize: 14))),
        Switch(
          value: on,
          activeThumbColor: Arcade.ink,
          activeTrackColor: Arcade.lime,
          onChanged: (v) {
            value.value = v;
            onChanged?.call(v);
          },
        ),
      ]),
    );
  }
}

class _SizePicker extends StatelessWidget {
  const _SizePicker({required this.value});
  final ValueNotifier<ControlSize> value;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ControlSize>(
      valueListenable: value,
      builder: (_, current, __) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: const Color(0xFF10153A),
            borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          for (final c in ControlSize.values)
            Expanded(
              child: GestureDetector(
                onTap: () => value.value = c,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: c == current ? Arcade.lime : Colors.transparent,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(c.label,
                      textAlign: TextAlign.center,
                      style: Arcade.label(11,
                          color: c == current ? Arcade.ink : Arcade.muted,
                          spacing: 0.8)),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A tiny phone screen showing where the joystick and buttons will be.
class _LayoutPreview extends StatelessWidget {
  const _LayoutPreview({required this.settings});
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([settings.controlSize, settings.leftHanded]),
      builder: (_, __) {
        final k = settings.controlSize.value.scale;
        final left = settings.leftHanded.value;
        Widget dot(double d, Color c) => Container(
              width: d * k,
              height: d * k,
              decoration: BoxDecoration(color: c, shape: BoxShape.circle),
            );
        final stick = Container(
          width: 40 * k,
          height: 40 * k,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white70, width: 2),
          ),
          alignment: Alignment.center,
          child: dot(16, Arcade.lime),
        );
        final buttons = Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: left
                ? [
                    dot(32, Arcade.lime),
                    const SizedBox(width: 5),
                    dot(23, Arcade.teal)
                  ]
                : [
                    dot(23, Arcade.teal),
                    const SizedBox(width: 5),
                    dot(32, Arcade.lime)
                  ]);
        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFF2E7D6B),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Arcade.ink, width: 3),
          ),
          padding: const EdgeInsets.all(6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: left ? [buttons, stick] : [stick, buttons],
          ),
        );
      },
    );
  }
}
