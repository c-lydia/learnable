import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'native_transport.dart'
    if (dart.library.js_interop) 'browser_transport.dart'
    as platform;

class AccountSnapshot {
  const AccountSnapshot({
    required this.id,
    required this.name,
    required this.csrfToken,
    required this.introCompleted,
  });
  final String id;
  final String name;
  final String csrfToken;
  final bool introCompleted;
}

class ApiFailure implements Exception {
  const ApiFailure(this.message, {this.sessionExpired = false});
  final String message;
  final bool sessionExpired;
}

abstract class LearningApi {
  bool get isPreview => false;
  String get savedProgressLabel => 'Saved to your account';
  String get progressDescription =>
      'Practice progress is saved to your account after confirmation.';
  bool get supportsSignIn;
  Future<AccountSnapshot?> restore();
  Future<void> signIn();
  Future<void> saveIntro(String csrfToken);
  Future<void> signOut(String csrfToken);
  void close();
}

class HttpLearningApi extends LearningApi {
  HttpLearningApi({http.Client? client, Uri? baseUri})
    : _client = client ?? platform.createHttpClient(),
      _baseUri =
          baseUri ??
          Uri.parse(
            const String.fromEnvironment(
              'LEARNABLE_API_URL',
              defaultValue: 'http://localhost:8000',
            ),
          );
  final http.Client _client;
  final Uri _baseUri;

  @override
  bool get supportsSignIn => platform.supportsBrowserSignIn;

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? csrfToken,
  }) async {
    try {
      return await (() async {
        final request = http.Request(method, _baseUri.resolve('/api/v1$path'));
        if (body != null) {
          request.headers['Content-Type'] = 'application/json';
          request.body = jsonEncode(body);
        }
        if (csrfToken != null) request.headers['X-CSRF-Token'] = csrfToken;
        final response = await http.Response.fromStream(
          await _client.send(request),
        );
        if (response.statusCode == 401) {
          throw const ApiFailure(
            'Your session expired. Sign in again to save progress.',
            sessionExpired: true,
          );
        }
        if (response.statusCode == 403) {
          throw const ApiFailure(
            'Your request could not be verified. Sign in again.',
          );
        }
        if (response.statusCode < 200 || response.statusCode >= 300) {
          throw const ApiFailure(
            'The request could not be completed. Please try again.',
          );
        }
        if (response.statusCode == 204) return <String, dynamic>{};
        return jsonDecode(response.body) as Map<String, dynamic>;
      })().timeout(const Duration(seconds: 10));
    } on TimeoutException {
      throw const ApiFailure('The connection timed out. Please try again.');
    } on http.ClientException {
      throw const ApiFailure(
        'Cannot reach Learnable right now. Check your connection and try again.',
      );
    } on FormatException {
      throw const ApiFailure(
        'Learnable returned an unreadable response. Please try again.',
      );
    } on TypeError {
      throw const ApiFailure(
        'Learnable returned an unreadable response. Please try again.',
      );
    }
  }

  @override
  Future<AccountSnapshot?> restore() async {
    try {
      final data = await _request('GET', '/me');
      final user = data['user'] as Map<String, dynamic>;
      final progress = data['progress'] as Map<String, dynamic>;
      return AccountSnapshot(
        id: user['id'] as String,
        name: user['display_name'] as String,
        csrfToken: data['csrf_token'] as String,
        introCompleted: progress['intro_completed'] as bool,
      );
    } on ApiFailure catch (error) {
      if (error.sessionExpired) return null;
      rethrow;
    } on TypeError {
      throw const ApiFailure(
        'Learnable returned an unreadable account. Please try again.',
      );
    }
  }

  @override
  Future<void> signIn() async =>
      platform.openSignIn(_baseUri.resolve('/api/v1/auth/login'));

  @override
  Future<void> saveIntro(String csrfToken) async {
    final enrollment = await _request(
      'POST',
      '/enrollments',
      csrfToken: csrfToken,
      body: {'course_version_id': 'motor-control-v1'},
    );
    final id = enrollment['id'];
    if (id is! String || id.isEmpty) {
      throw const ApiFailure('Could not open your course. Please try again.');
    }
    final result = await _request(
      'PUT',
      '/enrollments/${Uri.encodeComponent(id)}/lessons/motor-intro-v1/progress',
      csrfToken: csrfToken,
      body: {'checkpoint_answer': 'motor-driver'},
    );
    if (result['intro_completed'] != true) {
      throw const ApiFailure('Progress was not confirmed. Please try again.');
    }
  }

  @override
  Future<void> signOut(String csrfToken) async {
    await _request('POST', '/auth/logout', csrfToken: csrfToken);
  }

  @override
  void close() => _client.close();
}
