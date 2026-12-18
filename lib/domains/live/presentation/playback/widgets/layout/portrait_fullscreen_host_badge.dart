import 'package:flutter/material.dart';
import 'package:pure_live/core/index.dart';
import 'package:pure_live/core/widgets/common_avatar.dart';
import 'package:pure_live/domains/live/presentation/playback/controllers/live_play_controller.dart';

/// Douyin-style host identity shown at the top-left of the dedicated portrait
/// fullscreen room. It stays above the video/controls surface and never
/// intercepts player gestures.
class PortraitFullscreenHostBadge extends StatelessWidget {
  const PortraitFullscreenHostBadge({super.key, required this.controller});

  final LivePlayController controller;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SafeArea(
        bottom: false,
        right: false,
        minimum: const EdgeInsets.only(left: 10, top: 8),
        child: Align(
          alignment: Alignment.topLeft,
          child: Obx(() {
            final detail = controller.state.value.room.detail;
            final fallback = controller.room;

            String firstNonEmpty(Iterable<String?> values) {
              for (final value in values) {
                final trimmed = value?.trim() ?? '';
                if (trimmed.isNotEmpty) return trimmed;
              }
              return '';
            }

            final name = firstNonEmpty([detail?.nick, fallback.nick, detail?.title, fallback.title]);
            final avatar = firstNonEmpty([detail?.avatar, fallback.avatar]);
            if (name.isEmpty && avatar.isEmpty) return const SizedBox.shrink();

            return DecoratedBox(
              key: const ValueKey('portrait-fullscreen-host-badge'),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.38),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(3, 3, 12, 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.5),
                      ),
                      child: CommonAvatar(avatarUrl: avatar, radius: 17, fallbackName: name),
                    ),
                    if (name.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 160),
                        child: Text(
                          name,
                          key: const ValueKey('portrait-fullscreen-host-name'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                            shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
