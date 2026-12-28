import 'package:flutter/material.dart';
import '../data.dart';
import 'trip.dart';
import 'settings.dart';

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  String from = 'Coimbatore', to = 'Chennai';
  DateTime date = DateTime.now().add(const Duration(days: 1));
  String get day => date.toIso8601String().substring(0, 10);

  Widget _city(String label, String value, ValueChanged<String> set) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownMenu<String>(
          label: Text(label),
          initialSelection: value,
          expandedInsets: EdgeInsets.zero,
          enableFilter: true,
          requestFocusOnTap: true,
          menuHeight: 300,
          onSelected: (v) { if (v != null) setState(() => set(v)); },
          dropdownMenuEntries: [
            for (final e in cities.entries)
              DropdownMenuEntry(value: e.key, label: '${e.key}, ${e.value.$1}')
          ],
        ),
      );

  Widget _search() {
    final buses = searchBuses(from, to);
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('DEMO DATA: buses, times and fares are not real.'),
      const SizedBox(height: 12),
      _city('From', from, (v) => from = v),
      _city('To', to, (v) => to = v),
      OutlinedButton.icon(
        icon: const Icon(Icons.calendar_today),
        label: Text(day),
        onPressed: () async {
          final now = DateTime.now();
          final d = await showDatePicker(
              context: context, initialDate: date.isBefore(now) ? now : date,
              firstDate: now, lastDate: now.add(const Duration(days: 60)));
          if (d != null) setState(() => date = d);
        },
      ),
      if (buses.isEmpty) const ListTile(title: Text('No bus route between these cities.')),
      for (final b in buses)
        Card(
          child: ListTile(
            title: Text(b.name),
            subtitle: Text('Departs ${b.depart}:00 • about ${b.hours} h'),
            trailing: Text('₹${b.fare}'),
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => SeatScreen(bus: b, date: day))),
          ),
        ),
    ]);
  }

  void _say(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Widget _bookings() => ListenableBuilder(
        listenable: store,
        builder: (_, __) => store.bookings.isEmpty
            ? const Center(child: Text('No bookings yet'))
            : ListView(children: [
                for (final b in store.bookings)
                  Card(
                    child: ListTile(
                      title: Text('${b.from} → ${b.to}'),
                      subtitle: Text('${b.date} • ${b.name}\nSeats ${b.seats.join(', ')} • ₹${b.total}'),
                      isThreeLine: true,
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => TrackScreen(booking: b))),
                      trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Cancel booking',
                          onPressed: () async {
                            try {
                              await store.cancel(b);
                            } catch (e) {
                              _say('$e');
                            }
                          }),
                    ),
                  ),
              ]),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Bus India'), actions: [
          IconButton(
              icon: const Icon(Icons.settings),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()))),
        ]),
        body: tab == 0 ? _search() : _bookings(),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (i) {
            setState(() => tab = i);
            if (i == 1) store.refresh().catchError((Object e) => _say('$e'));
          },
          destinations: const [
            NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
            NavigationDestination(icon: Icon(Icons.confirmation_number), label: 'My trips'),
          ],
        ),
      );
}
