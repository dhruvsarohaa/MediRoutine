import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'sync_service.dart';

/// Family sync on Cloud Firestore with anonymous sign-in (packages verified on pub.dev:
/// firebase_core 5.1, cloud_firestore 7.1, firebase_auth 7.0).
///
/// Layout: `families/{CODE}` holds the member uids; `families/{CODE}/{collection}/{id}` holds one
/// record each. `firestore.rules` lets only the uids listed in the family read or write them.
/// Firestore's listeners push a change to the other phone as soon as the server has it, and it keeps
/// a local copy, so changes made offline are sent when the phone reconnects.
class FirestoreSyncService extends SyncService {
  FirestoreSyncService(
    this._prefs, {
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _db = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  static const _kCode = 'mr_familyCode';

  final SharedPreferences _prefs;
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String? _code;
  SyncState _state = SyncState.off;
  String? _error;
  void Function(RemoteChange change)? _onRemote;
  final _subs = <StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>[];
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _configSub;
  String? _backendUrl;
  @override
  String? get backendUrl => _backendUrl;

  /// JSON last known to be in the cloud for each record (what this phone sent or applied).
  final _known = <String, Map<String, String>>{};
  final _initialDone = <String>{};

  /// Collections whose latest snapshot came from the phone's cache, not the server.
  final _fromCache = <String>{};

  @override
  SyncState get state => _state;
  @override
  String? get familyCode => _code;
  @override
  String? get lastError => _error;
  DateTime? _lastReceived;
  @override
  DateTime? get lastReceived => _lastReceived;

  void _set(SyncState s, [String? error]) {
    _state = s;
    _error = error;
    notifyListeners();
  }

  DocumentReference<Map<String, dynamic>> get _family =>
      _db.collection('families').doc(_code);

  Future<String> _uid() async {
    final user = _auth.currentUser ?? (await _auth.signInAnonymously()).user;
    return user!.uid;
  }

  @override
  Future<void> start({
    required void Function(RemoteChange change) onRemote,
  }) async {
    _onRemote = onRemote;
    final saved = _prefs.getString(_kCode);
    if (saved == null) return;
    _code = saved;
    _set(SyncState.connecting);
    try {
      await _uid();
      _listen();
    } on Object catch (e) {
      _set(SyncState.offline, _explain(e));
    }
  }

  @override
  Future<String> createFamily(
    Map<String, List<Map<String, dynamic>>> data,
  ) async {
    try {
      final uid = await _uid();
      String code;
      var tries = 0;
      while (true) {
        code = generateFamilyCode();
        try {
          await _db.collection('families').doc(code).set({
            'members': [uid],
            'createdAt': FieldValue.serverTimestamp(),
          });
          break;
        } on FirebaseException catch (e) {
          // A code that already exists is refused by the rules; try another one.
          if (e.code != 'permission-denied' || ++tries >= 5) rethrow;
        }
      }
      _code = code;
      await _prefs.setString(_kCode, code);
      for (final entry in data.entries) {
        _known[entry.key] = {};
        _push(entry.key, entry.value);
      }
      _listen();
      _set(SyncState.live);
      return code;
    } on Object catch (e) {
      _code = null;
      throw SyncException(_explain(e));
    }
  }

  @override
  Future<Map<String, List<Map<String, dynamic>>>> joinFamily(
    String code,
  ) async {
    final normalized = normalizeFamilyCode(code);
    if (normalized == null) {
      throw const SyncException(
        'That is not a valid code. It has 8 letters and numbers.',
      );
    }
    try {
      final uid = await _uid();
      final ref = _db.collection('families').doc(normalized);
      final doc = await ref.get(const GetOptions(source: Source.server));
      if (!doc.exists) {
        throw const SyncException('No family found with that code.');
      }
      await ref.update({
        'members': FieldValue.arrayUnion([uid]),
      });
      final out = <String, List<Map<String, dynamic>>>{};
      for (final name in syncedCollections.values) {
        final snap = await ref
            .collection(name)
            .get(const GetOptions(source: Source.server));
        out[name] = [for (final d in snap.docs) _clean(d.data())];
        _known[name] = {
          for (final d in snap.docs) d.id: jsonEncode(_clean(d.data())),
        };
      }
      _code = normalized;
      await _prefs.setString(_kCode, normalized);
      _listen();
      _set(SyncState.live);
      return out;
    } on SyncException {
      rethrow;
    } on Object catch (e) {
      throw SyncException(_explain(e));
    }
  }

  @override
  Future<void> leaveFamily() async {
    await _stop();
    _code = null;
    _known.clear();
    await _prefs.remove(_kCode);
    _set(SyncState.off);
  }

  Future<void> _stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    await _configSub?.cancel();
    _configSub = null;
    _initialDone.clear();
    _fromCache.clear();
  }

  void _listen() {
    unawaited(_stop());
    // The laptop's tunnel writes its current https address here (tools/backend_tunnel.py).
    _configSub = _family.collection('config').doc('backend').snapshots().listen(
      (doc) {
        final url = doc.data()?['url'];
        final next = url is String && url.startsWith('https://') ? url : null;
        if (next == _backendUrl) return;
        _backendUrl = next;
        notifyListeners();
      },
      onError: (Object _) {},
    );
    for (final name in syncedCollections.values) {
      _subs.add(
        _family
            .collection(name)
            // Metadata changes tell us when the server is (un)reachable: Firestore retries a lost
            // connection silently, so without them the app would keep saying "Live" while offline.
            .snapshots(includeMetadataChanges: true)
            .listen(
              (snap) => _onSnapshot(name, snap),
              onError: (Object e) => _set(SyncState.offline, _explain(e)),
            ),
      );
    }
  }

  void _onSnapshot(String name, QuerySnapshot<Map<String, dynamic>> snap) {
    if (snap.metadata.isFromCache) {
      _fromCache.add(name);
    } else {
      _fromCache.remove(name);
    }
    final next = _fromCache.isEmpty ? SyncState.live : SyncState.offline;
    if (_state != next) {
      _set(
        next,
        next == SyncState.offline
            ? 'Cannot reach the cloud from this phone. Check its internet (or Private DNS / VPN).'
            : null,
      );
    }
    final initial = _initialDone.add(name);
    final known = _known.putIfAbsent(name, () => {});
    final upserts = <Map<String, dynamic>>[];
    final removed = <String>[];
    for (final change in snap.docChanges) {
      final doc = change.doc;
      // Our own write, not yet confirmed by the server: the phone already has it.
      if (doc.metadata.hasPendingWrites) continue;
      if (change.type == DocumentChangeType.removed) {
        if (known.remove(doc.id) != null) removed.add(doc.id);
        continue;
      }
      final data = _clean(doc.data() ?? {});
      final json = jsonEncode(data);
      if (known[doc.id] == json) continue; // nothing new for this phone
      known[doc.id] = json;
      upserts.add(data);
    }
    if (upserts.isEmpty && removed.isEmpty) return;
    if (!initial) _lastReceived = DateTime.now();
    _onRemote?.call(
      RemoteChange(
        collection: name,
        upserts: upserts,
        removedIds: removed,
        initial: initial,
      ),
    );
  }

  /// Drops the server-only fields so the record is the same JSON the app saves.
  Map<String, dynamic> _clean(Map<String, dynamic> data) =>
      Map.of(data)..remove('_updatedAt');

  @override
  void push(String collection, List<Map<String, dynamic>> records) {
    if (_code == null) return;
    _push(collection, records);
  }

  void _push(String name, List<Map<String, dynamic>> records) {
    final known = _known.putIfAbsent(name, () => {});
    final col = _family.collection(name);
    final ids = <String>{};
    for (final r in records) {
      final id = r['id'] as String;
      ids.add(id);
      final json = jsonEncode(r);
      if (known[id] == json) continue;
      known[id] = json;
      unawaited(
        _guard(
          col.doc(id).set({...r, '_updatedAt': FieldValue.serverTimestamp()}),
        ),
      );
    }
    for (final id in known.keys.toList()) {
      if (ids.contains(id)) continue;
      known.remove(id);
      unawaited(_guard(col.doc(id).delete()));
    }
  }

  /// A failed write (no network is not a failure: Firestore keeps it and retries) is shown to the user.
  Future<void> _guard(Future<void> write) async {
    try {
      await write;
    } on Object catch (e) {
      _set(_state, _explain(e));
    }
  }

  @override
  void remove(String collection, Iterable<String> ids) {
    if (_code == null) return;
    final known = _known.putIfAbsent(collection, () => {});
    for (final id in ids) {
      known.remove(id);
      unawaited(_guard(_family.collection(collection).doc(id).delete()));
    }
  }

  @override
  void acknowledge(String collection, Map<String, String> jsonById) {
    _known.putIfAbsent(collection, () => {}).addAll(jsonById);
  }

  String _explain(Object e) {
    if (e is SyncException) return e.message;
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
          return 'Not allowed. Check the family code, or that sync rules are published.';
        case 'unavailable':
          return 'No connection to the cloud. Changes are kept and sent when you are back online.';
        case 'not-found':
          return 'The cloud database is not set up yet.';
      }
    }
    return 'Sync problem: $e';
  }

  @override
  void dispose() {
    unawaited(_stop());
    super.dispose();
  }
}
