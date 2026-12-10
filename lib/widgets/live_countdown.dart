import 'dart:async';
import 'package:flutter/widgets.dart';

/// A countdown text that redraws itself every second, so the screen around it doesn't have to
/// (the home screen used to rebuild all its cards each second just for this, which lagged on iPhone).
class LiveCountdown extends StatefulWidget {
  final DateTime to;
  final String Function(Duration left) format;
  final TextStyle? style;
  final TextDirection? textDirection;
  const LiveCountdown({super.key, required this.to, required this.format, this.style, this.textDirection});

  @override
  State<LiveCountdown> createState() => _LiveCountdownState();
}

class _LiveCountdownState extends State<LiveCountdown> {
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      // Off screen (another tab, a page on top): no work.
      if (mounted && TickerMode.valuesOf(context).enabled) setState(() {});
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Text(widget.format(widget.to.difference(DateTime.now())), style: widget.style, textDirection: widget.textDirection);
}
