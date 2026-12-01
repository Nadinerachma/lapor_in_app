
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/ui_state_provider.dart';
import '../repositories/lapor_in_repository.dart';
import '../widgets/state_view.dart';

class ComplaintHistoryPage extends StatefulWidget {
  const ComplaintHistoryPage({super.key});

  @override
  State<ComplaintHistoryPage> createState() =>
      _ComplaintHistoryPageState();
}

class _ComplaintHistoryPageState
    extends State<ComplaintHistoryPage> {
  final UiStateProvider<List<dynamic>> _provider =
      UiStateProvider<List<dynamic>>();

  bool _isOffline = false;
  DateTime? _lastCacheTime;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadComplaints(forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  Future<void> _loadComplaints({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      _provider.setLoading();
    }

    try {
      final result = await context
          .read<LaporInRepository>()
          .getMyComplaintsWithCache(
            forceRefresh: forceRefresh,
          );

      if (!mounted) return;

      setState(() {
        _isOffline = result.isFromCache;
        _lastCacheTime = result.cachedAt;
      });

      if (result.data.isEmpty) {
        _provider.setEmpty();
      } else {
        _provider.setData(result.data);
      }
    } catch (e) {
      if (!mounted) return;

      _provider.setError(
        e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  String _formatDate(dynamic value) {
    if (value == null) return '-';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return '-';

    final localDate = date.toLocal();

    final day = localDate.day.toString().padLeft(2, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    final year = localDate.year;

    return '$day/$month/$year';
  }

  String _formatCacheTime(DateTime? time) {
    if (time == null) return 'Belum tersedia';

    final day = time.day.toString().padLeft(2, '0');
    final month = time.month.toString().padLeft(2, '0');
    final year = time.year;
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');

    return '$day/$month/$year pukul $hour:$minute';
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'selesai':
        return Colors.green;
      case 'diproses':
        return Colors.orange;
      case 'menunggu':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  Widget _buildOfflineInfo() {
    return Column(
      children: [
        if (_isOffline)
          Container(
            width: double.infinity,
            color: Colors.orange.shade100,
            padding: const EdgeInsets.all(12),
            child: const Row(
              children: [
                Icon(Icons.wifi_off, color: Colors.deepOrange),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Mode offline - menampilkan data tersimpan',
                    style: TextStyle(color: Colors.deepOrange),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              const Icon(Icons.access_time, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Terakhir disimpan: '
                  '${_formatCacheTime(_lastCacheTime)}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildComplaintList(List<dynamic> complaints) {
    return RefreshIndicator(
      onRefresh: () => _loadComplaints(forceRefresh: true),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: complaints.length,
        itemBuilder: (context, index) {
          final complaint =
              complaints[index] as Map<String, dynamic>;

          final title =
              complaint['title']?.toString() ?? 'Tanpa judul';

          final ticket =
              complaint['ticket_code']?.toString() ?? '-';

          final category =
              complaint['category']?.toString() ?? '-';

          final status =
              complaint['status']?.toString() ?? 'Tidak diketahui';

          final priority =
              complaint['priority']?.toString() ?? '-';

          final date = _formatDate(complaint['created_at']);

          final facility = complaint['facility'];

          final facilityName = facility is Map
              ? facility['name']?.toString() ?? '-'
              : '-';

          final color = _statusColor(status);

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.assignment_outlined),
              ),
              title: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'Tiket: $ticket\n'
                  'Fasilitas: $facilityName\n'
                  'Kategori: $category\n'
                  'Tanggal: $date\n'
                  'Prioritas: $priority',
                ),
              ),
              isThreeLine: true,
              trailing: Chip(
                label: Text(
                  status,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                  ),
                ),
                backgroundColor: color.withAlpha(30),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      onRefresh: () => _loadComplaints(forceRefresh: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(
            height: 250,
            child: Center(
              child: Text('Belum ada data tersedia'),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<
        UiStateProvider<List<dynamic>>>.value(
      value: _provider,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Riwayat Pengaduan'),
          actions: [
            IconButton(
              tooltip: 'Muat ulang',
              onPressed: () =>
                  _loadComplaints(forceRefresh: true),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: Column(
          children: [
            _buildOfflineInfo(),
            Expanded(
              child: StateView<List<dynamic>>(
                onData: _buildComplaintList,
                onEmpty: _buildEmptyState,
                onRetry: () =>
                    _loadComplaints(forceRefresh: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
