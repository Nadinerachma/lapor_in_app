
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../services/api_client.dart';

class PendingComplaintItem {
  final String clientRef;
  final String facilityId;
  final String category;
  final String title;
  final String description;
  final String? photoPath;
  final String createdAt;

  PendingComplaintItem({
    required this.clientRef,
    required this.facilityId,
    required this.category,
    required this.title,
    required this.description,
    this.photoPath,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'client_ref': clientRef,
      'facility_id': facilityId,
      'category': category,
      'title': title,
      'description': description,
      'photo_path': photoPath,
      'created_at': createdAt,
    };
  }

  factory PendingComplaintItem.fromJson(
    Map<String, dynamic> json,
  ) {
    return PendingComplaintItem(
      clientRef: json['client_ref']?.toString() ?? '',
      facilityId: json['facility_id']?.toString() ?? '',
      category: json['category']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      photoPath: json['photo_path']?.toString(),
      createdAt: json['created_at']?.toString() ?? '',
    );
  }
}

class SyncResult {
  final int syncedCount;
  final int remainingCount;
  final List<String> errors;

  SyncResult({
    required this.syncedCount,
    required this.remainingCount,
    required this.errors,
  });
}

// Hasil pembacaan data, termasuk informasi sumber dan waktu cache.
class ReadCacheResult {
  final List<dynamic> data;
  final bool isFromCache;
  final DateTime? cachedAt;

  const ReadCacheResult({
    required this.data,
    required this.isFromCache,
    this.cachedAt,
  });
}

class LaporInRepository {
  static const String _tokenKey = 'lapor_in_auth_token';

  static const String _facilitiesCacheKey =
      'lapor_in_cache_facilities';
  static const String _myComplaintsCacheKey =
      'lapor_in_cache_my_complaints';

  static const String _facilitiesCacheTimeKey =
      'lapor_in_cache_facilities_time';
  static const String _myComplaintsCacheTimeKey =
      'lapor_in_cache_my_complaints_time';

  static const String _pendingQueueKey =
      'lapor_in_pending_complaints';

  final ApiClient _apiClient;
  final FlutterSecureStorage _secureStorage;
  final Uuid _uuid;

  Future<void> Function()? _onUnauthorized;
  bool _handlingUnauthorized = false;

  LaporInRepository({
    ApiClient? apiClient,
    FlutterSecureStorage? secureStorage,
    Uuid? uuid,
  })  : _apiClient = apiClient ?? ApiClient(),
        _secureStorage =
            secureStorage ?? const FlutterSecureStorage(),
        _uuid = uuid ?? const Uuid();

  // Callback untuk memberitahu AuthGate ketika sesi tidak valid.
  void setUnauthorizedHandler(
    Future<void> Function()? handler,
  ) {
    _onUnauthorized = handler;
  }

  Future<void> _handleUnauthorized() async {
    if (_handlingUnauthorized) return;

    _handlingUnauthorized = true;

    try {
      await clearToken();
      await _onUnauthorized?.call();
    } finally {
      _handlingUnauthorized = false;
    }
  }

  Future<void> saveToken(String token) async {
    await _secureStorage.write(
      key: _tokenKey,
      value: token,
    );
  }

  Future<String?> getToken() async {
    return await _secureStorage.read(key: _tokenKey);
  }

  Future<void> clearToken() async {
    await _secureStorage.delete(key: _tokenKey);
  }

  Future<Map<String, dynamic>> login({
    required String nimNip,
    required String password,
    String deviceName = 'flutter_client',
  }) async {
    final dynamic data = await _apiClient.post(
      '/login',
      body: {
        'nim_nip': nimNip,
        'password': password,
        'device_name': deviceName,
      },
    );

    if (data is Map<String, dynamic>) {
      final dynamic rawToken = data['token'] ??
          (data['data'] is Map<String, dynamic>
              ? data['data']['token']
              : null);

      if (rawToken is String && rawToken.isNotEmpty) {
        await saveToken(rawToken);
      }

      return data;
    }

    return {'raw': data};
  }

  Future<void> logout() async {
    final String? token = await getToken();

    if (token != null && token.isNotEmpty) {
      try {
        await _apiClient.post('/logout', token: token);
      } catch (_) {
        // Token lokal tetap dihapus meskipun server tidak terjangkau.
      }
    }

    await clearToken();
  }

  List<dynamic> _extractList(dynamic response) {
    if (response is List) return response;

    if (response is Map<String, dynamic>) {
      if (response['data'] is List) {
        return response['data'] as List;
      }

      if (response['data'] is Map<String, dynamic> &&
          response['data']['data'] is List) {
        return response['data']['data'] as List;
      }
    }

    return [];
  }

  // Membaca cache beserta timestamp penyimpanannya.
  Future<ReadCacheResult?> _readCachedList({
    required String cacheKey,
    required String timestampKey,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final cachedRaw = prefs.getString(cacheKey);

    if (cachedRaw == null || cachedRaw.isEmpty) {
      return null;
    }

    try {
      final dynamic decoded = jsonDecode(cachedRaw);

      if (decoded is! List) return null;

      final cachedTimeRaw = prefs.getString(timestampKey);

      return ReadCacheResult(
        data: decoded,
        isFromCache: true,
        cachedAt: cachedTimeRaw == null
            ? null
            : DateTime.tryParse(cachedTimeRaw),
      );
    } catch (_) {
      return null;
    }
  }

  // Mengambil data API. Jika gagal, gunakan cache jika tersedia.
  Future<ReadCacheResult> _fetchReadList({
    required String path,
    required String cacheKey,
    required String timestampKey,
    required bool forceRefresh,
  }) async {
    final prefs = await SharedPreferences.getInstance();

    // Jika tidak diminta refresh, cache dapat langsung digunakan.
    if (!forceRefresh) {
      final cached = await _readCachedList(
        cacheKey: cacheKey,
        timestampKey: timestampKey,
      );

      if (cached != null) return cached;
    }

    try {
      final String? token = await getToken();

      final dynamic response = await _apiClient.get(
        path,
        token: token,
      );

      final List<dynamic> list = _extractList(response);
      final DateTime now = DateTime.now();

      await prefs.setString(cacheKey, jsonEncode(list));
      await prefs.setString(
        timestampKey,
        now.toIso8601String(),
      );

      return ReadCacheResult(
        data: list,
        isFromCache: false,
        cachedAt: now,
      );
    } on ApiException catch (e) {
      // Error 401 tidak boleh ditutupi oleh cache.
      if (e.statusCode == 401) {
        await _handleUnauthorized();
        rethrow;
      }

      final cached = await _readCachedList(
        cacheKey: cacheKey,
        timestampKey: timestampKey,
      );

      if (cached != null) return cached;

      rethrow;
    } catch (_) {
      final cached = await _readCachedList(
        cacheKey: cacheKey,
        timestampKey: timestampKey,
      );

      if (cached != null) return cached;

      rethrow;
    }
  }

  // ==============================
  // READ: FACILITIES
  // ==============================

  Future<ReadCacheResult> getFacilitiesWithCache({
    bool forceRefresh = false,
  }) {
    return _fetchReadList(
      path: '/facilities',
      cacheKey: _facilitiesCacheKey,
      timestampKey: _facilitiesCacheTimeKey,
      forceRefresh: forceRefresh,
    );
  }

  Future<List<dynamic>> getFacilities({
    bool forceRefresh = false,
  }) async {
    final result = await getFacilitiesWithCache(
      forceRefresh: forceRefresh,
    );

    return result.data;
  }

  // ==============================
  // READ: MY COMPLAINTS
  // ==============================

  Future<ReadCacheResult> getMyComplaintsWithCache({
    bool forceRefresh = false,
  }) {
    return _fetchReadList(
      path: '/complaints/me',
      cacheKey: _myComplaintsCacheKey,
      timestampKey: _myComplaintsCacheTimeKey,
      forceRefresh: forceRefresh,
    );
  }

  Future<List<dynamic>> getMyComplaints({
    bool forceRefresh = false,
  }) async {
    final result = await getMyComplaintsWithCache(
      forceRefresh: forceRefresh,
    );

    return result.data;
  }

  // ==============================
  // OFFLINE COMPLAINT QUEUE
  // ==============================

  Future<List<PendingComplaintItem>> getPendingComplaints() async {
    final prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_pendingQueueKey);

    if (raw == null || raw.isEmpty) return [];

    final dynamic decoded = jsonDecode(raw);

    if (decoded is! List) return [];

    final List<PendingComplaintItem> result = [];

    for (final dynamic item in decoded) {
      if (item is Map<String, dynamic>) {
        result.add(PendingComplaintItem.fromJson(item));
      }
    }

    return result;
  }

  Future<void> _savePendingComplaints(
    List<PendingComplaintItem> items,
  ) async {
    final prefs = await SharedPreferences.getInstance();

    final String encoded = jsonEncode(
      items.map((e) => e.toJson()).toList(),
    );

    await prefs.setString(_pendingQueueKey, encoded);
  }

  Future<PendingComplaintItem> enqueueComplaint({
    required String facilityId,
    required String category,
    required String title,
    required String description,
    String? photoPath,
  }) async {
    final List<PendingComplaintItem> queue =
        await getPendingComplaints();

    final PendingComplaintItem item = PendingComplaintItem(
      clientRef: _uuid.v4(),
      facilityId: facilityId,
      category: category,
      title: title,
      description: description,
      photoPath: photoPath,
      createdAt: DateTime.now().toIso8601String(),
    );

    queue.add(item);
    await _savePendingComplaints(queue);

    return item;
  }

  Future<SyncResult> syncPending() async {
    final List<PendingComplaintItem> queue =
        await getPendingComplaints();

    if (queue.isEmpty) {
      return SyncResult(
        syncedCount: 0,
        remainingCount: 0,
        errors: [],
      );
    }

    final String? token = await getToken();

    final List<PendingComplaintItem> remaining = [];
    final List<String> errors = [];

    int syncedCount = 0;

    for (final PendingComplaintItem item in queue) {
      try {
        await _apiClient.postMultipart(
          '/complaints',
          token: token,
          fields: {
            'client_ref': item.clientRef,
            'facility_id': item.facilityId,
            'category': item.category,
            'title': item.title,
            'description': item.description,
          },
          fileField: 'photo',
          filePath: item.photoPath,
        );

        syncedCount++;
      } on ApiException catch (e) {
        if (e.statusCode == 409) {
          syncedCount++;
        } else if (e.statusCode == 422) {
          errors.add('${item.title}: ${e.message}');
        } else {
          remaining.add(item);
          errors.add('${item.title}: ${e.message}');
        }
      } catch (e) {
        remaining.add(item);
        errors.add('${item.title}: $e');
      }
    }

    await _savePendingComplaints(remaining);

    return SyncResult(
      syncedCount: syncedCount,
      remainingCount: remaining.length,
      errors: errors,
    );
  }
}
