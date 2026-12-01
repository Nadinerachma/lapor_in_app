
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/ui_state_provider.dart';
import '../repositories/lapor_in_repository.dart';
import '../widgets/state_view.dart';

class FacilityListPage extends StatefulWidget {
  const FacilityListPage({super.key});

  @override
  State<FacilityListPage> createState() =>
      _FacilityListPageState();
}

class _FacilityListPageState extends State<FacilityListPage> {
  final UiStateProvider<List<dynamic>> _provider =
      UiStateProvider<List<dynamic>>();

  bool _isOffline = false;
  DateTime? _lastCacheTime;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadFacilities(forceRefresh: true);
    });
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  Future<void> _loadFacilities({
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh) {
      _provider.setLoading();
    }

    try {
      final result = await context
          .read<LaporInRepository>()
          .getFacilitiesWithCache(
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

  String _formatCacheTime(DateTime? time) {
    if (time == null) return 'Belum tersedia';

    final date = time.day.toString().padLeft(2, '0');
    final month = time.month.toString().padLeft(2, '0');
    final year = time.year;
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');

    return '$date/$month/$year pukul $hour:$minute';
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

  Widget _buildFacilityList(List<dynamic> facilities) {
    return RefreshIndicator(
      onRefresh: () => _loadFacilities(forceRefresh: true),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: facilities.length,
        itemBuilder: (context, index) {
          final facility =
              facilities[index] as Map<String, dynamic>;

          final name =
              facility['name']?.toString() ?? '-';
          final code =
              facility['code']?.toString() ?? '-';
          final isVital = facility['is_vital'] == true;

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: CircleAvatar(
                child: Icon(
                  Icons.business_outlined,
                  color: isVital ? Colors.deepOrange : Colors.blue,
                ),
              ),
              title: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text('Kode fasilitas: $code'),
              trailing: Chip(
                label: Text(isVital ? 'Vital' : 'Umum'),
                backgroundColor: isVital
                    ? Colors.orange.shade100
                    : Colors.green.shade100,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return RefreshIndicator(
      onRefresh: () => _loadFacilities(forceRefresh: true),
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
          title: const Text('Daftar Fasilitas'),
          actions: [
            IconButton(
              onPressed: () =>
                  _loadFacilities(forceRefresh: true),
              icon: const Icon(Icons.refresh),
              tooltip: 'Muat ulang',
            ),
          ],
        ),
        body: Column(
          children: [
            _buildOfflineInfo(),
            Expanded(
              child: StateView<List<dynamic>>(
                onData: _buildFacilityList,
                onEmpty: _buildEmptyState,
                onRetry: () =>
                    _loadFacilities(forceRefresh: true),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
