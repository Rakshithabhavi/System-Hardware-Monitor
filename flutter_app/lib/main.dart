import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String laptopIp = '10.83.156.82';
const int serverPort = 8080;

void main() {
  runApp(const HardwareMonitorApp());
}

class HardwareMonitorApp extends StatelessWidget {
  const HardwareMonitorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'System Hardware Monitor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const MonitorDashboard(),
    );
  }
}

class SystemStats {
  final double cpuPercent;
  final int ramUsedMb;
  final int ramTotalMb;
  final double ramPercent;

  const SystemStats({
    required this.cpuPercent,
    required this.ramUsedMb,
    required this.ramTotalMb,
    required this.ramPercent,
  });

  factory SystemStats.fromJson(Map<String, dynamic> json) {
    return SystemStats(
      cpuPercent: (json['cpu_percent'] as num).toDouble(),
      ramUsedMb: (json['ram_used_mb'] as num).toInt(),
      ramTotalMb: (json['ram_total_mb'] as num).toInt(),
      ramPercent: (json['ram_percent'] as num).toDouble(),
    );
  }
}

class MonitorDashboard extends StatefulWidget {
  const MonitorDashboard({super.key});

  @override
  State<MonitorDashboard> createState() => _MonitorDashboardState();
}

class _MonitorDashboardState extends State<MonitorDashboard> {
  SystemStats? stats;
  String? errorMessage;
  bool isLoading = true;
  DateTime? lastUpdated;
  Timer? refreshTimer;

  String get apiUrl => 'http://$laptopIp:$serverPort/api/stats';

  @override
  void initState() {
    super.initState();
    fetchStats();

    refreshTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => fetchStats(),
    );
  }

  @override
  void dispose() {
    refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> fetchStats() async {
    try {
      final response = await http
          .get(Uri.parse(apiUrl))
          .timeout(const Duration(seconds: 5));

      if (response.statusCode != 200) {
        throw Exception('Server returned status ${response.statusCode}');
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final updatedStats = SystemStats.fromJson(json);

      if (!mounted) return;

      setState(() {
        stats = updatedStats;
        errorMessage = null;
        isLoading = false;
        lastUpdated = DateTime.now();
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        errorMessage = error.toString();
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = isLoading
        ? const Center(child: CircularProgressIndicator())
        : errorMessage != null
            ? _buildErrorScreen()
            : _buildDashboard();

    return Scaffold(
      appBar: AppBar(
        title: const Text('System Hardware Monitor'),
        centerTitle: true,
        actions: [
          IconButton(
            onPressed: fetchStats,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh now',
          ),
        ],
      ),
      body: content,
    );
  }

  Widget _buildDashboard() {
    final currentStats = stats!;

    return RefreshIndicator(
      onRefresh: fetchStats,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Laptop status',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          Text(
            'Connected to $laptopIp:$serverPort',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),
          MetricCard(
            icon: Icons.memory,
            title: 'CPU Usage',
            percentage: currentStats.cpuPercent,
            detail: '${currentStats.cpuPercent.toStringAsFixed(1)}%',
            color: _statusColor(currentStats.cpuPercent),
          ),
          const SizedBox(height: 14),
          MetricCard(
            icon: Icons.storage,
            title: 'RAM Usage',
            percentage: currentStats.ramPercent,
            detail:
                '${currentStats.ramUsedMb} MB / ${currentStats.ramTotalMb} MB',
            color: _statusColor(currentStats.ramPercent),
          ),
          const SizedBox(height: 24),
          Text(
            'Status: Connected',
            style: TextStyle(
              color: Colors.green.shade300,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            lastUpdated == null
                ? 'Waiting for first update'
                : 'Last updated: ${_formatTime(lastUpdated!)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Updates automatically every 3 seconds.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorScreen() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 64,
              color: Colors.orange,
            ),
            const SizedBox(height: 16),
            Text(
              'Cannot connect to laptop',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 10),
            const Text(
              'Check that Java is running and both devices are connected to your mobile hotspot.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              apiUrl,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text(
              errorMessage ?? '',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: fetchStats,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  Color _statusColor(double percentage) {
    if (percentage >= 85) return Colors.red;
    if (percentage >= 65) return Colors.orange;
    return Colors.green;
  }

  String _formatTime(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    final second = time.second.toString().padLeft(2, '0');

    return '$hour:$minute:$second';
  }
}

class MetricCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final double percentage;
  final String detail;
  final Color color;

  const MetricCard({
    super.key,
    required this.icon,
    required this.title,
    required this.percentage,
    required this.detail,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final safeValue = percentage.clamp(0.0, 100.0) / 100.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const Spacer(),
                Text(
                  '${percentage.toStringAsFixed(1)}%',
                  style: TextStyle(
                    color: color,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: safeValue,
              minHeight: 10,
              borderRadius: BorderRadius.circular(8),
              color: color,
              backgroundColor: Colors.white12,
            ),
            const SizedBox(height: 12),
            Text(detail),
          ],
        ),
      ),
    );
  }
}