import 'package:flutter/material.dart';

/// Smoothly scrolls overflowing single-line text horizontally back and forth.
class MarqueeText extends StatefulWidget {
  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final Duration pauseDuration;
  final double pixelsPerSecond;

  const MarqueeText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.start,
    this.pauseDuration = const Duration(seconds: 2),
    this.pixelsPerSecond = 32,
  });

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText> {
  final _scrollController = ScrollController();
  bool _running = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeScroll());
  }

  @override
  void didUpdateWidget(covariant MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text) {
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
      WidgetsBinding.instance.addPostFrameCallback((_) => _maybeScroll());
    }
  }

  Future<void> _maybeScroll() async {
    if (_running || !mounted || !_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    if (maxScroll <= 4) return;

    _running = true;
    try {
      while (mounted && _scrollController.hasClients) {
        await Future<void>.delayed(widget.pauseDuration);
        if (!mounted || !_scrollController.hasClients) break;
        final extent = _scrollController.position.maxScrollExtent;
        if (extent <= 4) break;
        final durationMs = ((extent / widget.pixelsPerSecond) * 1000).round().clamp(1200, 12000);
        await _scrollController.animateTo(
          extent,
          duration: Duration(milliseconds: durationMs),
          curve: Curves.linear,
        );
        await Future<void>.delayed(widget.pauseDuration);
        if (!mounted || !_scrollController.hasClients) break;
        await _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 800),
          curve: Curves.easeOutCubic,
        );
      }
    } catch (_) {
      // Disposed mid-animation.
    } finally {
      _running = false;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: _scrollController,
      scrollDirection: Axis.horizontal,
      physics: const NeverScrollableScrollPhysics(),
      child: Text(
        widget.text,
        style: widget.style,
        maxLines: 1,
        textAlign: widget.textAlign,
      ),
    );
  }
}
