import 'dart:convert';

import 'learning_api.dart';
import 'native_transport.dart'
    if (dart.library.js_interop) 'browser_transport.dart'
    as platform;

/// A local UI preview, with no passwords, identity provider, or network requests.
class PreviewLearningApi extends LearningApi {
  PreviewLearningApi({
    String? Function()? read,
    void Function(String)? write,
    bool? persistent,
  }) : _read = read ?? platform.readPreview,
       _write = write ?? platform.writePreview,
       _persistentOverride = persistent;
  final String? Function() _read;
  final void Function(String) _write;
  final bool? _persistentOverride;
  String travelerName = 'Traveler';
  bool _completed = false;
  bool _active = false;
  Map<String, dynamic> studioData = {};
  void saveStudio(Map<String, dynamic> value) {
    studioData = value;
    _save();
  }

  void updateName(String value) {
    travelerName = value.trim().isEmpty ? 'Traveler' : value.trim();
    _save();
  }

  @override
  bool get isPreview => true;
  @override
  bool get supportsSignIn => true;
  bool get _persistent => _persistentOverride ?? platform.previewPersists;
  @override
  String get savedProgressLabel =>
      _persistent ? 'Saved on this browser' : 'Saved for this preview';
  @override
  String get progressDescription => _persistent
      ? 'Preview progress stays on this browser. It is not linked to an online account.'
      : 'Preview progress lasts while the app is open. It is not linked to an online account.';
  void _save() => _write(
    jsonEncode({
      'version': 1,
      'name': travelerName,
      'completed': _completed,
      'active': _active,
      'studio': studioData,
    }),
  );
  @override
  Future<AccountSnapshot?> restore() async {
    try {
      final raw = _read();
      if (raw != null) {
        final data = jsonDecode(raw);
        if (data is Map<String, dynamic> &&
            data['version'] == 1 &&
            data['name'] is String) {
          final name = data['name'] as String;
          travelerName = name.length > 60 ? name.substring(0, 60) : name;
          _completed = data['completed'] == true;
          _active = data['active'] == true;
          if (data['studio'] is Map) {
            studioData = Map<String, dynamic>.from(data['studio'] as Map);
          }
        }
      }
    } on FormatException {
      _active = false;
      _completed = false;
    }
    return _active
        ? AccountSnapshot(
            id: 'local-preview',
            name: travelerName,
            csrfToken: '',
            introCompleted: _completed,
          )
        : null;
  }

  @override
  Future<void> signIn() async {
    travelerName = travelerName.trim();
    if (travelerName.isEmpty) travelerName = 'Traveler';
    _active = true;
    _save();
  }

  @override
  Future<void> saveIntro(String csrfToken) async {
    _completed = true;
    _save();
  }

  @override
  Future<void> signOut(String csrfToken) async {
    _active = false;
    _save();
  }

  @override
  void close() {}
}
