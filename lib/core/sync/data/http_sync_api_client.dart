import 'package:dio/dio.dart';

import '../domain/sync_contracts.dart';

class HttpSyncApiClient implements SyncApiClient {
  HttpSyncApiClient({
    required Dio dio,
    required CloudAuthProvider auth,
  })  : _dio = dio,
        _auth = auth;

  final Dio _dio;
  final CloudAuthProvider _auth;

  @override
  Future<SyncPushResponse> push(SyncPushRequest request) async {
    final session = await _auth.currentSession();
    if (session == null || session.isExpired) {
      throw StateError('Cloud authentication is required.');
    }
    final response = await _dio.post<Object?>(
      '/sync/push',
      data: request.toJson(),
      options: Options(
        headers: {'Authorization': 'Bearer ${session.accessToken}'},
      ),
    );
    return SyncPushResponse.fromJson(_responseMap(response.data));
  }

  @override
  Future<SyncPullResponse> pull(SyncPullRequest request) async {
    final session = await _auth.currentSession();
    if (session == null || session.isExpired) {
      throw StateError('Cloud authentication is required.');
    }
    final response = await _dio.post<Object?>(
      '/sync/pull',
      data: request.toJson(),
      options: Options(
        headers: {'Authorization': 'Bearer ${session.accessToken}'},
      ),
    );
    return SyncPullResponse.fromJson(_responseMap(response.data));
  }

  Map<String, Object?> _responseMap(Object? data) {
    if (data is! Map) {
      throw const FormatException('Cloud sync returned an invalid response.');
    }
    return data.cast<String, Object?>();
  }
}
