import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:webview_flutter/webview_flutter.dart';
import 'package:intl/intl.dart';
import 'package:audioplayers/audioplayers.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _selectedIndex = 0;
  final Color bgColor = const Color(0xFF0A0E21);
  final Color cardColor = const Color(0xFF161B33);
  final Color accentCyan = const Color(0xFF00E5FF);

  // Data State
  String _smoke = "0", _shock = "0", _tiltX = "0", _tiltY = "0", _gps = "";
  bool _isWeared = false;
  bool _isTiltTriggered = false;
  bool _isRefreshing = false;
  Map<String, dynamic>? _todayData;
  Map<String, dynamic>? _yesterdayData;
  List<Map<String, dynamic>> _dailyLogs = [];

  final String firebaseUrl = "https://helmetbot-703ab-default-rtdb.asia-southeast1.firebasedatabase.app/";
  final String authSecret = "qdOhoHkAlrgA7EiXOQw2ljNRtj48Wr4fIaCtG5HW";
  Timer? _fetchTimer;
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _startFirebaseTimer();
  }

  void _startFirebaseTimer() {
    _fetchData();
    // Auto-refresh every 15 seconds
    _fetchTimer = Timer.periodic(const Duration(seconds: 15), (t) => _fetchData());
  }

  Future<void> _fetchData() async {
    if (mounted) setState(() => _isRefreshing = true);
    DateTime now = DateTime.now();
    DateTime yesterday = now.subtract(const Duration(days: 1));

    String path = DateFormat('yyyy/MM/dd').format(now);
    final logUrl = Uri.parse('$firebaseUrl/$path.json?auth=$authSecret');

    try {
      final response = await http.get(logUrl).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200 && response.body != "null") {
        final Map<String, dynamic> data = json.decode(response.body);
        List<Map<String, dynamic>> tempList = [];
        data.forEach((key, value) => tempList.add({"time": key, ...value}));
        tempList.sort((a, b) => b['time'].compareTo(a['time']));

        if (mounted) {
          setState(() {
            _dailyLogs = tempList;
            if (tempList.isNotEmpty) {
              _todayData = tempList.first;
              _smoke = _todayData!['smoke']?.toString() ?? "0";
              _shock = _todayData!['shock']?.toString() ?? "0";
              _tiltX = _todayData!['tiltX']?.toString() ?? "0";
              _tiltY = _todayData!['tiltY']?.toString() ?? "0";
              _gps = _todayData!['GPS']?.toString() ?? "";

              // Determine wear status: GPS fix AND latest record within 1 hour
              final String latestTimeKey = tempList.first['time'] ?? "";
              bool withinOneHour = false;
              try {
                final String todayDate = DateFormat('yyyy-MM-dd').format(now);
                // Firebase stores time as H:mm (e.g. "9:24") — pad to HH:mm for DateTime.parse
                final String paddedTime = latestTimeKey.contains(':') && latestTimeKey.indexOf(':') < 2
                    ? latestTimeKey.padLeft(5, '0')
                    : latestTimeKey;
                final DateTime latestDateTime = DateTime.parse('$todayDate $paddedTime');
                withinOneHour = now.difference(latestDateTime).inMinutes <= 60;
              } catch (_) {}

              final bool hasGpsFix = _gps.isNotEmpty && !_gps.toUpperCase().contains("NO GPS FIX");
              _isWeared = hasGpsFix && withinOneHour;

              // Tilt only meaningful when helmet is worn
              _isTiltTriggered = _isWeared &&
                  ((double.tryParse(_tiltX) ?? 0) > 900 ||
                   (double.tryParse(_tiltY) ?? 0) > 900);
            } else {
              // No data today → not weared
              _isWeared = false;
              _isTiltTriggered = false;
            }
          });
        }
      } else {
        // Firebase returned null → no data today → not weared
        if (mounted) {
          setState(() {
            _isWeared = false;
            _isTiltTriggered = false;
          });
        }
      }
    } catch (e) {
      debugPrint("Error: $e");
    }

    String yPath = DateFormat('yyyy/MM/dd').format(yesterday);
    final yUrl = Uri.parse('$firebaseUrl/$yPath.json?auth=$authSecret&orderBy="\$key"&limitToLast=1');
    try {
      final yRes = await http.get(yUrl);
      if (yRes.statusCode == 200 && yRes.body != "null") {
        final Map<String, dynamic> yData = json.decode(yRes.body);
        if (mounted) setState(() => _yesterdayData = yData.values.first);
      }
    } catch (_) {}

    if (mounted) setState(() => _isRefreshing = false);
    if ((int.tryParse(_smoke) ?? 0) > 3500 || _shock == "1") _playAlarm();
  }

  void _calibrateBuzzer() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Confirm Calibration", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text(
          "Make sure the helmet is worn properly and the rider is in a normal riding position before calibrating. Do you want to continue?",
          style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("CANCEL", style: TextStyle(color: Colors.white38)),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await http.patch(
                  Uri.parse('$firebaseUrl/Override.json?auth=$authSecret'),
                  body: json.encode({"alarm": 1}),
                );
                if (mounted) _showCalibrationSuccess();
              } catch (e) {
                debugPrint(e.toString());
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orangeAccent, foregroundColor: Colors.black),
            child: const Text("START CALIBRATION", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _showCalibrationSuccess() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Calibration Successful", style: TextStyle(color: Colors.greenAccent, fontWeight: FontWeight.bold)),
        content: const Text("Normal helmet position has been saved.", style: TextStyle(color: Colors.white70, fontSize: 13)),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.cyanAccent, foregroundColor: Colors.black),
            child: const Text("OK", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  void _playAlarm() async {
    if (_audioPlayer.state != PlayerState.playing) {
      await _audioPlayer.play(AssetSource('alarmsound.mp3'));
    }
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Logout", style: TextStyle(color: Colors.white)),
        content: const Text("Are you sure you want to exit the Guardian system?", style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("CANCEL", style: TextStyle(color: Colors.white38))),
          TextButton(
            onPressed: () => Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false),
            child: const Text("LOGOUT", style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _fetchTimer?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildHomeTab(),
          LiveMapTab(smoke: _smoke, shock: _shock, tiltX: _tiltX, gps: _gps),
          _buildLogsTab(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
        backgroundColor: cardColor,
        selectedItemColor: accentCyan,
        unselectedItemColor: Colors.white38,
        type: BottomNavigationBarType.fixed,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.dashboard_rounded), label: 'HOME'),
          BottomNavigationBarItem(icon: Icon(Icons.map_rounded), label: 'LIVE MAP'),
          BottomNavigationBarItem(icon: Icon(Icons.list_alt_rounded), label: 'LOGS'),
        ],
      ),
    );
  }

  // --- HOME TAB ---
  Widget _buildHomeTab() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            const SizedBox(height: 25),
            const Text("CURRENT STATUS", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            _buildLiveStatusCard(),
            const SizedBox(height: 30),
            const Text("QUICK OVERVIEW", style: TextStyle(color: Colors.white70, fontWeight: FontWeight.bold)),
            const SizedBox(height: 15),
            if (_todayData != null) _buildHistoryWidget("Today's Last Record", _todayData!),
            const SizedBox(height: 10),
            if (_yesterdayData != null) _buildHistoryWidget("Yesterday's Last Record", _yesterdayData!),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text("HELIO", style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.cyanAccent)),
          Text("Active Monitoring", style: TextStyle(color: Colors.white38)),
        ]),
        Row(
          children: [
            // Manual refresh button
            GestureDetector(
              onTap: _isRefreshing ? null : _fetchData,
              child: CircleAvatar(
                backgroundColor: cardColor,
                child: _isRefreshing
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.cyanAccent),
                      )
                    : Icon(Icons.refresh_rounded, color: accentCyan),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const NotificationsPage())),
              child: CircleAvatar(backgroundColor: cardColor, child: Icon(Icons.notifications_none, color: accentCyan)),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => _showLogoutDialog(context),
              child: CircleAvatar(
                backgroundColor: Colors.redAccent.withAlpha(30),
                child: const Icon(Icons.logout_rounded, color: Colors.redAccent),
              ),
            ),
          ],
        )
      ],
    );
  }

  // --- LOGS TAB ---
  Widget _buildLogsTab() {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("DAILY LOGS", style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
                ElevatedButton.icon(
                  onPressed: _calibrateBuzzer,
                  icon: const Icon(Icons.vibration, size: 16),
                  label: const Text("CALIBRATE"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.orangeAccent,
                    foregroundColor: Colors.black,
                    textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
          // Header Row
          Container(
            color: cardColor,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: Table(
              columnWidths: const {
                0: FlexColumnWidth(1.8),
                1: FlexColumnWidth(1),
                2: FlexColumnWidth(1),
                3: FlexColumnWidth(1),
                4: FlexColumnWidth(1),
                5: FlexColumnWidth(1.5),
              },
              children: const [
                TableRow(children: [
                  Text("TIME", style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                  Text("Alcohol", style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                  Text("TiltX", style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                  Text("TiltY", style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                  Text("Shock", style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                  Text("GPS", style: TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                ])
              ],
            ),
          ),
          // Data Body
          Expanded(
            child: ListView.builder(
              itemCount: _dailyLogs.length,
              itemBuilder: (context, index) {
                final log = _dailyLogs[index];
                String cleanGps = log['GPS']?.toString().contains("q=") == true
                    ? log['GPS'].toString().split("q=").last.split("&").first
                    : "No Fix";
                return Container(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: Colors.white.withAlpha(10)))),
                  child: Table(
                    columnWidths: const {
                      0: FlexColumnWidth(1.8),
                      1: FlexColumnWidth(1),
                      2: FlexColumnWidth(1),
                      3: FlexColumnWidth(1),
                      4: FlexColumnWidth(1),
                      5: FlexColumnWidth(1.5),
                    },
                    children: [
                      TableRow(children: [
                        Text(log['time'] ?? "", style: const TextStyle(color: Colors.white70, fontSize: 10)),
                        Text(log['smoke']?.toString() ?? "0", style: const TextStyle(color: Colors.white, fontSize: 10)),
                        Text(log['tiltX']?.toString() ?? "0", style: const TextStyle(color: Colors.white, fontSize: 10)),
                        Text(log['tiltY']?.toString() ?? "0", style: const TextStyle(color: Colors.white, fontSize: 10)),
                        Text(log['shock']?.toString() ?? "0", style: const TextStyle(color: Colors.white, fontSize: 10)),
                        Text(cleanGps, style: const TextStyle(color: Colors.white38, fontSize: 9)),
                      ])
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveStatusCard() {
    // When helmet is not weared, all sensors forced to inactive/gray
    final bool showSensors = _isWeared;

    final alcoholWarning = showSensors && (int.tryParse(_smoke) ?? 0) > 3500;
    final String alcoholLabel = showSensors
        ? (alcoholWarning ? "Warning" : "Normal")
        : "Inactive";
    final Color alcoholColor = showSensors
        ? (alcoholWarning ? Colors.redAccent : Colors.greenAccent)
        : Colors.white24;

    final String tiltLabel = showSensors
        ? (_isTiltTriggered ? "Triggered" : "Active")
        : "Inactive";
    final Color tiltColor = showSensors
        ? (_isTiltTriggered ? Colors.redAccent : accentCyan)
        : Colors.white24;

    final shockHit = showSensors && _shock == "1";
    final String shockLabel = showSensors
        ? (shockHit ? "Impact" : "Standby")
        : "Inactive";
    final Color shockColor = showSensors
        ? (shockHit ? Colors.orangeAccent : Colors.white24)
        : Colors.white24;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: accentCyan.withAlpha(76)),
      ),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          _statusIndicator(
            _isWeared ? "WORN" : "NOT WORN",
            _isWeared ? Colors.greenAccent : Colors.redAccent,
          ),
          // Helmet icon — more relevant than health_and_safety
          Icon(
            Icons.sports_motorsports,
            color: _isWeared ? Colors.greenAccent : Colors.white38,
            size: 30,
          ),
        ]),
        const Divider(height: 30, color: Colors.white10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _sensorMiniStat("Alcohol", alcoholLabel, Icons.air, alcoholColor),
          _sensorMiniStat("Tilt", tiltLabel, Icons.screen_rotation, tiltColor),
          _sensorMiniStat("Shock", shockLabel, Icons.sensors, shockColor),
        ]),
      ]),
    );
  }

  Widget _buildHistoryWidget(String label, Map<String, dynamic> data) {
    String rawGps = data['GPS']?.toString() ?? "No Fix";
    String cleanGps = rawGps.contains("q=") ? rawGps.split("q=").last.split("&").first : "No Fix";
    bool isCrit = (int.tryParse(data['smoke']?.toString() ?? "0") ?? 0) > 3500;
    bool isShock = data['shock']?.toString() == "1";
    bool isTilt = (double.tryParse(data['tiltX']?.toString() ?? "0") ?? 0) > 900 ||
        (double.tryParse(data['tiltY']?.toString() ?? "0") ?? 0) > 900;
    return _buildHistoryItem(label, cleanGps, isCrit ? "Critical" : "Normal", isTilt ? "Active" : "Stable", isShock ? "Active" : "Inactive");
  }

  Widget _buildHistoryItem(String time, String gps, String alcohol, String tilt, String shock) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(color: cardColor.withAlpha(113), borderRadius: BorderRadius.circular(15)),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(time, style: const TextStyle(color: Colors.white38, fontSize: 12)),
          Flexible(child: Text(gps, overflow: TextOverflow.ellipsis, style: TextStyle(color: accentCyan, fontSize: 11, fontWeight: FontWeight.bold))),
        ]),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          _smallLabel("ALC: $alcohol", alcohol == "Critical" ? Colors.redAccent : Colors.greenAccent),
          _smallLabel("TILT: $tilt", (tilt == "Active" || tilt == "Triggered") ? accentCyan : Colors.white24),
          _smallLabel("SHOCK: $shock", (shock == "Active" || shock == "Impact") ? Colors.orangeAccent : Colors.white24),
        ])
      ]),
    );
  }

  Widget _statusIndicator(String label, Color color) {
    return Row(children: [
      Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 8),
      Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold, fontSize: 18)),
    ]);
  }

  Widget _sensorMiniStat(String name, String val, IconData icon, Color color) {
    return Column(children: [
      Icon(icon, color: color, size: 20),
      const SizedBox(height: 5),
      Text(name, style: const TextStyle(color: Colors.white38, fontSize: 10)),
      Text(val, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold)),
    ]);
  }

  Widget _smallLabel(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withAlpha(25), borderRadius: BorderRadius.circular(5)),
      child: Text(text, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }
}

class LiveMapTab extends StatefulWidget {
  final String smoke, shock, tiltX, gps;
  const LiveMapTab({super.key, required this.smoke, required this.shock, required this.tiltX, required this.gps});
  @override State<LiveMapTab> createState() => _LiveMapTabState();
}
class _LiveMapTabState extends State<LiveMapTab> {
  late final WebViewController _mapController;
  bool _isMapLoaded = false;
  @override void initState() { super.initState(); _initWebView(); }
  void _initWebView() {
    _mapController = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (url) { _isMapLoaded = true; _updateMapLocation(); }))
      ..loadFlutterAsset('assets/leaflet_arcgis_map.html');
  }
  @override void didUpdateWidget(LiveMapTab oldWidget) { super.didUpdateWidget(oldWidget); if (_isMapLoaded) _updateMapLocation(); }
  void _updateMapLocation() {
    List<double> coords = _getCoordinatesFromLink(widget.gps);
    if (coords[0] != 0) _mapController.runJavaScript('updateGpsLocation(${coords[0]}, ${coords[1]}, 15)');
  }
  List<double> _getCoordinatesFromLink(String link) {
    try {
      int startPos = link.toLowerCase().indexOf("q=") + 2;
      String coordStr = link.substring(startPos);
      int commaPos = coordStr.indexOf(",");
      String latStr = coordStr.substring(0, commaPos);
      String lonStr = coordStr.substring(commaPos + 1);
      int ampPos = lonStr.indexOf("&");
      if (ampPos > -1) lonStr = lonStr.substring(0, ampPos);
      return [double.parse(latStr.trim()), double.parse(lonStr.trim())];
    } catch (_) { return [0.0, 0.0]; }
  }
  @override Widget build(BuildContext context) {
    return Stack(children: [
      WebViewWidget(controller: _mapController),
      Positioned(top: 20, left: 15, right: 15, child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
        decoration: BoxDecoration(color: const Color(0xFF161B33).withAlpha(220), borderRadius: BorderRadius.circular(15), border: Border.all(color: Colors.cyanAccent.withAlpha(70))),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _miniSensor("ALC", widget.smoke, (int.tryParse(widget.smoke) ?? 0) > 3500 ? Colors.redAccent : Colors.greenAccent),
          _miniSensor("TILT", "${widget.tiltX}°", Colors.cyanAccent),
          _miniSensor("SHOCK", widget.shock == "1" ? "HIT" : "OK", widget.shock == "1" ? Colors.redAccent : Colors.white60),
        ]),
      )),
    ]);
  }
  Widget _miniSensor(String label, String value, Color color) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: const TextStyle(color: Colors.white38, fontSize: 10, fontWeight: FontWeight.bold)),
      const SizedBox(height: 4),
      Text(value, style: TextStyle(color: color, fontSize: 16, fontWeight: FontWeight.w900)),
    ]);
  }
}

// ─── Notifications Page ───────────────────────────────────────────────────────

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  static const Color bgColor   = Color(0xFF0A0E21);
  static const Color cardColor = Color(0xFF161B33);
  static const Color accentCyan = Color(0xFF00E5FF);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: cardColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.cyanAccent),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text('NOTIFICATIONS', style: TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w900, letterSpacing: 3, color: Colors.white, fontSize: 14)),
        centerTitle: true,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 14),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(20)),
            child: const Text('5 NEW', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionLabel('TODAY'),
          _notifItem(
            context,
            icon: Icons.sports_motorsports,
            iconColor: Colors.greenAccent,
            title: 'HELMET WORN',
            desc: 'Helmet was detected as worn. GPS lock acquired and monitoring is now active.',
            time: '15:42',
            isUnread: true,
          ),
          _notifItem(
            context,
            icon: Icons.air,
            iconColor: Colors.redAccent,
            title: 'ALCOHOL ALERT',
            desc: 'Alcohol level spiked to 3,820 — exceeds safe threshold of 3,500. Immediate attention required.',
            time: '15:10',
            isUnread: true,
            borderColor: Colors.redAccent,
          ),
          _notifItem(
            context,
            icon: Icons.screen_rotation,
            iconColor: accentCyan,
            title: 'TILT TRIGGERED',
            desc: 'Abnormal tilt detected — TiltX reading reached 940°, indicating a possible fall or impact angle.',
            time: '15:10',
            isUnread: true,
            borderColor: accentCyan,
          ),
          _notifItem(
            context,
            icon: Icons.sensors,
            iconColor: Colors.orangeAccent,
            title: 'SHOCK IMPACT DETECTED',
            desc: 'A shock impact was registered on the helmet. Rider safety status is unconfirmed.',
            time: '15:10',
            isUnread: true,
            borderColor: Colors.orangeAccent,
          ),
          _notifItem(
            context,
            icon: Icons.sports_motorsports_outlined,
            iconColor: Colors.white38,
            title: 'HELMET REMOVED',
            desc: 'Helmet is no longer detected as worn. Sensor monitoring has been paused.',
            time: '13:10',
            isUnread: true,
            borderColor: Colors.white24,
          ),
          const SizedBox(height: 8),
          _sectionLabel('YESTERDAY'),
          _notifItem(
            context,
            icon: Icons.sports_motorsports,
            iconColor: Colors.greenAccent,
            title: 'HELMET WORN',
            desc: 'Helmet was detected as worn. Monitoring session started successfully.',
            time: '08:15',
          ),
          _notifItem(
            context,
            icon: Icons.air,
            iconColor: Colors.white38,
            title: 'ALCOHOL LEVEL NORMAL',
            desc: 'Alcohol readings were within safe range throughout the entire session.',
            time: '08:15 — 17:30',
            borderColor: Colors.white24,
          ),
        ],
      ),
    );
  }

  Widget _sectionLabel(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(label, style: const TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 2)),
    );
  }

  Widget _notifItem(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String desc,
    required String time,
    Color borderColor = Colors.greenAccent,
    bool isUnread = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border(left: BorderSide(color: borderColor, width: 3)),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        leading: Container(
          width: 40, height: 40,
          decoration: BoxDecoration(color: iconColor.withAlpha(25), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        title: Row(
          children: [
            Expanded(child: Text(title, style: TextStyle(color: iconColor, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 0.5))),
            if (isUnread)
              Container(width: 7, height: 7, decoration: BoxDecoration(color: accentCyan, shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: accentCyan.withAlpha(150), blurRadius: 6)])),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(desc, style: const TextStyle(color: Colors.white60, fontSize: 12, height: 1.5)),
            const SizedBox(height: 6),
            Text(time, style: const TextStyle(color: Colors.white38, fontSize: 10, fontFamily: 'monospace')),
          ],
        ),
      ),
    );
  }
}