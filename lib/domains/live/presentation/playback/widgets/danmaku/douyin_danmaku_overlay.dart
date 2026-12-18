import 'dart:async';
import 'dart:collection';

import 'package:pure_live/core/index.dart';
import 'package:pure_live/core/models/live_message.dart';
import 'package:pure_live/domains/live/presentation/playback/controllers/live_play_controller.dart';

/// A Douyin-style live comment overlay for the portrait fullscreen room.
///
/// Instead of the horizontal scrolling barrage, recent chat messages are
/// stacked in the bottom-left corner over the video, each with a translucent
/// rounded background. Entries fade in, stay for a few seconds and then
/// disappear, keeping at most [_maxVisible] lines on screen.
///
/// It reads the same room-level message list as the danmaku list, so blocks,
/// retractions and local messages keep working. It never intercepts touches.
class DouyinDanmakuOverlay extends StatefulWidget {
  const DouyinDanmakuOverlay({super.key, required this.controller});

  final LivePlayController controller;

  @override
  State<DouyinDanmakuOverlay> createState() => _DouyinDanmakuOverlayState();
}

class _DouyinDanmakuOverlayState extends State<DouyinDanmakuOverlay> {
  static const int _maxVisible = 6;
  static const Duration _displayDuration = Duration(seconds: 7);

  final List<_OverlayEntry> _entries = <_OverlayEntry>[];
  final Set<LiveMessage> _seen = HashSet<LiveMessage>.identity();
  StreamSubscription? _messagesSub;
  StreamSubscription? _removalsSub;
  Timer? _ticker;
  int _nextId = 0;

  LivePlayController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    // Seed the identity set from the room's existing history so opening the
    // portrait room does not replay old messages as fresh comments.
    _seen.addAll(_controller.danmakuMessages);
    _messagesSub = _controller.danmakuMessages.listen(_onMessagesChanged);
    _removalsSub = _controller.danmakuRemovals.listen(_onRemovals);
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _evictExpired());
  }

  @override
  void dispose() {
    _messagesSub?.cancel();
    _removalsSub?.cancel();
    _ticker?.cancel();
    super.dispose();
  }

  void _onMessagesChanged(dynamic _) {
    if (!mounted) return;
    final messages = List<LiveMessage>.of(_controller.danmakuMessages, growable: false);
    final nextSeen = HashSet<LiveMessage>.identity()..addAll(messages);
    final added = <LiveMessage>[];
    for (final message in messages) {
      if (!_seen.contains(message)) added.add(message);
    }
    _seen
      ..clear()
      ..addAll(nextSeen);
    if (added.isEmpty) return;

    var changed = false;
    final now = DateTime.now();
    for (final message in added) {
      if (message.type != LiveMessageType.chat) continue;
      if (message.message.trim().isEmpty) continue;
      _entries.add(_OverlayEntry(id: _nextId++, message: message, expiresAt: now.add(_displayDuration)));
      changed = true;
    }
    if (!changed) return;
    while (_entries.length > _maxVisible) {
      _entries.removeAt(0);
    }
    setState(() {});
  }

  void _onRemovals(bool Function(LiveMessage message) predicate) {
    if (!mounted) return;
    final before = _entries.length;
    _entries.removeWhere((entry) => predicate(entry.message));
    if (_entries.length != before) setState(() {});
  }

  void _evictExpired() {
    if (!mounted || _entries.isEmpty) return;
    final now = DateTime.now();
    final before = _entries.length;
    _entries.removeWhere((entry) => !entry.expiresAt.isAfter(now));
    if (_entries.length != before) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final settings = SettingsService.to;
      final videoController = _controller.state.value.player.videoController;
      final hidden = settings.danmaku.hideDanmaku.v || (videoController?.hideDanmaku.value ?? false);
      if (hidden || _entries.isEmpty) return const SizedBox.shrink();

      final maxWidth = MediaQuery.sizeOf(context).width * 0.78;
      return Align(
        alignment: Alignment.bottomLeft,
        child: SafeArea(
          minimum: const EdgeInsets.only(left: 10, right: 56, bottom: 86),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth.clamp(180.0, 420.0).toDouble()),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final entry in _entries)
                  KeyedSubtree(key: ValueKey<int>(entry.id), child: _OverlayBubble(entry: entry)),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _OverlayEntry {
  const _OverlayEntry({required this.id, required this.message, required this.expiresAt});

  final int id;
  final LiveMessage message;
  final DateTime expiresAt;
}

class _OverlayBubble extends StatelessWidget {
  const _OverlayBubble({required this.entry});

  final _OverlayEntry entry;

  @override
  Widget build(BuildContext context) {
    final message = entry.message;
    final text = message.message.trim();
    final userName = message.userName.trim();
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: 1),
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        builder: (context, value, child) => Opacity(
          opacity: value,
          child: Transform.translate(offset: Offset(0, (1 - value) * 8), child: child),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text.rich(
            TextSpan(
              children: [
                if (userName.isNotEmpty)
                  TextSpan(
                    text: '$userName：',
                    style: const TextStyle(color: Color(0xFFBFE3FF), fontWeight: FontWeight.w600),
                  ),
                TextSpan(text: text, style: const TextStyle(color: Colors.white)),
              ],
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              height: 1.25,
              fontWeight: FontWeight.w500,
              shadows: [Shadow(color: Color(0x99000000), blurRadius: 4, offset: Offset(0, 1))],
            ),
          ),
        ),
      ),
    );
  }
}
