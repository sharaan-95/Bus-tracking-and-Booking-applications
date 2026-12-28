import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// DEMO DATA: one main city per state/UT, approximate coordinates.
const cities = <String, (String, double, double)>{
  'Amaravati': ('Andhra Pradesh', 16.5, 80.5), 'Itanagar': ('Arunachal Pradesh', 27.1, 93.6),
  'Guwahati': ('Assam', 26.1, 91.7), 'Patna': ('Bihar', 25.6, 85.1),
  'Raipur': ('Chhattisgarh', 21.3, 81.6), 'Panaji': ('Goa', 15.5, 73.8),
  'Ahmedabad': ('Gujarat', 23.0, 72.6), 'Gurugram': ('Haryana', 28.5, 77.0),
  'Shimla': ('Himachal Pradesh', 31.1, 77.2), 'Ranchi': ('Jharkhand', 23.3, 85.3),
  'Bengaluru': ('Karnataka', 13.0, 77.6), 'Kochi': ('Kerala', 9.9, 76.3),
  'Bhopal': ('Madhya Pradesh', 23.3, 77.4), 'Mumbai': ('Maharashtra', 19.1, 72.9),
  'Imphal': ('Manipur', 24.8, 93.9), 'Shillong': ('Meghalaya', 25.6, 91.9),
  'Aizawl': ('Mizoram', 23.7, 92.7), 'Kohima': ('Nagaland', 25.7, 94.1),
  'Bhubaneswar': ('Odisha', 20.3, 85.8), 'Ludhiana': ('Punjab', 30.9, 75.9),
  'Jaipur': ('Rajasthan', 26.9, 75.8), 'Gangtok': ('Sikkim', 27.3, 88.6),
  'Chennai': ('Tamil Nadu', 13.1, 80.3), 'Coimbatore': ('Tamil Nadu', 11.0, 77.0),
  'Hyderabad': ('Telangana', 17.4, 78.5), 'Agartala': ('Tripura', 23.8, 91.3),
  'Lucknow': ('Uttar Pradesh', 26.8, 80.9), 'Dehradun': ('Uttarakhand', 30.3, 78.0),
  'Kolkata': ('West Bengal', 22.6, 88.4), 'Port Blair': ('Andaman and Nicobar', 11.6, 92.7),
  'Chandigarh': ('Chandigarh', 30.7, 76.8), 'Daman': ('Dadra, Nagar Haveli, Daman and Diu', 20.4, 72.8),
  'Delhi': ('Delhi', 28.6, 77.2), 'Srinagar': ('Jammu and Kashmir', 34.1, 74.8),
  'Leh': ('Ladakh', 34.2, 77.6), 'Kavaratti': ('Lakshadweep', 10.6, 72.6),
  'Puducherry': ('Puducherry', 11.9, 79.8),
};

/// Island cities have no road link to the mainland.
const islands = {'Port Blair', 'Kavaratti'};

class Bus {
  final String id, name, from, to;
  final int depart, hours, fare;
  const Bus(this.id, this.name, this.from, this.to, this.depart, this.hours, this.fare);
}

List<Bus> searchBuses(String from, String to) {
  if (from == to || islands.contains(from) || islands.contains(to)) return [];
  final a = cities[from]!, b = cities[to]!;
  final dLat = (a.$2 - b.$2) * 111, dLng = (a.$3 - b.$3) * 101;
  final km = sqrt(dLat * dLat + dLng * dLng) * 1.3; // rough road factor
  final hours = max(1, (km / 45).round());
  const types = [('Demo Express', 6, 1.2), ('Demo AC Sleeper', 21, 2.0), ('Demo Ordinary', 9, 0.9)];
  return [
    for (final (i, t) in types.indexed)
      Bus('$from-$to-$i'.replaceAll(' ', '_'), t.$1, from, to, t.$2, hours, (km * t.$3).round())
  ];
}

class Booking {
  final String busId, name, from, to, date;
  final List<int> seats;
  final int total;
  final String? id;
  Booking(this.busId, this.name, this.from, this.to, this.date, this.seats, this.total, {this.id});
  Map<String, dynamic> toJson() => {
        'busId': busId, 'name': name, 'from': from, 'to': to,
        'date': date, 'seats': seats, 'total': total
      };
  factory Booking.fromJson(Map<String, dynamic> j) => Booking(j['busId'], j['name'],
      j['from'], j['to'], j['date'], List<int>.from(j['seats']), j['total'], id: j['id']);
}

class Store extends ChangeNotifier {
  late SharedPreferences _p;
  List<Booking> bookings = [];
  String server = const String.fromEnvironment('API_BASE_URL');
  bool dark = false;

  String token = '', user = '';
  bool get online => server.isNotEmpty;

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    server = _p.getString('server') ?? server;
    dark = _p.getBool('dark') ?? false;
    token = _p.getString('token') ?? '';
    user = _p.getString('user') ?? '';
    _loadLocal();
    notifyListeners();
  }

  void _loadLocal() {
    bookings = online ? [] : [
      for (final s in _p.getStringList('bookings') ?? <String>[]) Booking.fromJson(jsonDecode(s))
    ];
  }

  Future<dynamic> _api(String method, String path, [Object? body]) async {
    final req = http.Request(method, Uri.parse('$server$path'));
    req.headers['content-type'] = 'application/json';
    if (token.isNotEmpty) req.headers['authorization'] = 'Bearer $token';
    if (body != null) req.body = jsonEncode(body);
    final http.Response r;
    try {
      r = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 5)));
    } catch (_) {
      throw 'Cannot reach the server';
    }
    final data = jsonDecode(r.body);
    if (r.statusCode >= 400) throw '${data['error']}';
    return data;
  }

  Future<void> login(String name, String password, {bool register = false}) async {
    if (!online) throw 'Save a server URL first';
    final d = await _api('POST', register ? '/api/register' : '/api/login',
        {'user': name, 'password': password});
    token = d['token'];
    user = name;
    await _p.setString('token', token);
    await _p.setString('user', user);
    await refresh();
    notifyListeners();
  }

  Future<void> logout() async {
    token = user = '';
    await _p.remove('token');
    await _p.remove('user');
    _loadLocal();
    notifyListeners();
  }

  Future<void> refresh() async {
    if (!online || token.isEmpty) return;
    final list = await _api('GET', '/api/bookings') as List;
    bookings = [for (final j in list) Booking.fromJson(j)];
    notifyListeners();
  }

  Future<Set<int>> taken(String busId, String date) async {
    if (online) {
      return Set<int>.from(await _api('GET', '/api/seats?busId=${Uri.encodeQueryComponent(busId)}&date=$date'));
    }
    return {
      for (final b in bookings)
        if (b.busId == busId && b.date == date) ...b.seats
    };
  }

  Future<void> _saveLocal() async {
    await _p.setStringList('bookings', [for (final b in bookings) jsonEncode(b.toJson())]);
    notifyListeners();
  }

  Future<void> book(Booking b) async {
    if (!online) {
      bookings.add(b);
      return _saveLocal();
    }
    if (token.isEmpty) throw 'Log in from Settings first';
    await _api('POST', '/api/bookings', b.toJson());
    await refresh();
  }

  Future<void> cancel(Booking b) async {
    if (!online) {
      bookings.remove(b);
      return _saveLocal();
    }
    await _api('DELETE', '/api/bookings/${b.id}');
    await refresh();
  }

  Future<void> settings({String? url, bool? isDark}) async {
    dark = isDark ?? dark;
    await _p.setBool('dark', dark);
    if (url != null && url != server) {
      await logout(); // never send a token to a different server
      server = url;
      await _p.setString('server', server);
      _loadLocal();
    }
    notifyListeners();
  }

  /// GET {server}/api/buses/{id}/location -> {"progress": 0.0 to 1.0}
  Future<double?> liveProgress(String busId) async {
    if (server.isEmpty) return null;
    try {
      final r = await http
          .get(Uri.parse('$server/api/buses/$busId/location'))
          .timeout(const Duration(seconds: 3));
      if (r.statusCode != 200) return null;
      return (jsonDecode(r.body)['progress'] as num).toDouble().clamp(0.0, 1.0);
    } catch (_) {
      return null;
    }
  }
}

final store = Store();
