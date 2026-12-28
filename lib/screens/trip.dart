import 'dart:async';
import 'package:flutter/material.dart';
import '../data.dart';

class SeatScreen extends StatefulWidget {
  final Bus bus;
  final String date;
  const SeatScreen({super.key, required this.bus, required this.date});
  @override
  State<SeatScreen> createState() => _SeatScreenState();
}

class _SeatScreenState extends State<SeatScreen> {
  final picked = <int>{};
  bool saving = false;
  Set<int>? taken;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final t = await store.taken(widget.bus.id, widget.date);
      if (mounted) setState(() { taken = t; picked.removeAll(t); error = null; });
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    }
  }

  Future<void> _confirm() async {
    setState(() => saving = true);
    final b = widget.bus;
    try {
      await store.book(Booking(b.id, b.name, b.from, b.to, widget.date,
          picked.toList()..sort(), b.fare * picked.length));
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      setState(() => saving = false);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose seats')),
      body: taken == null
          ? Center(child: error == null ? const CircularProgressIndicator() : Text(error!))
          : GridView.count(crossAxisCount: 4, padding: const EdgeInsets.all(16), children: [
        for (var s = 1; s <= 32; s++)
          Center(
            child: FilterChip(
              label: Text('$s'),
              selected: picked.contains(s),
              onSelected: taken!.contains(s) || saving
                  ? null
                  : (on) => setState(() => on ? picked.add(s) : picked.remove(s)),
            ),
          ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton(
            onPressed: picked.isEmpty || saving || taken == null ? null : _confirm,
            child: Text('Book (demo, no payment) ₹${widget.bus.fare * picked.length}'),
          ),
        ),
      ),
    );
  }
}

class TrackScreen extends StatefulWidget {
  final Booking booking;
  const TrackScreen({super.key, required this.booking});
  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  double progress = 0;
  bool live = false, busy = false;
  late final Timer timer;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 2), (_) => _tick());
  }

  Future<void> _tick() async {
    if (busy) return;
    busy = true;
    final p = await store.liveProgress(widget.booking.busId);
    busy = false;
    if (!mounted) return;
    setState(() {
      live = p != null;
      progress = p ?? (progress >= 1 ? 0 : (progress + 0.02).clamp(0.0, 1.0));
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Track bus')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(live ? 'LIVE from your server' : 'SIMULATED demo position'),
            const SizedBox(height: 24),
            LinearProgressIndicator(value: progress, minHeight: 12),
            const SizedBox(height: 8),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text(widget.booking.from), Text(widget.booking.to)]),
            const SizedBox(height: 24),
            Text('${(progress * 100).round()}% of the route covered'),
          ]),
        ),
      );
}
