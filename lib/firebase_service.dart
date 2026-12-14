import 'dart:math';


import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';

/// Semua akses akun, profil, progres, dan room multiplayer melewati kelas ini.
class FirebaseService {
  FirebaseService._();

  static final FirebaseAuth auth = FirebaseAuth.instance;

  static final FirebaseDatabase database = FirebaseDatabase.instanceFor(
    app: Firebase.app(),
    databaseURL:
        'https://netbattlearena-default-rtdb.asia-southeast1.firebasedatabase.app',
  );


  static User? get currentUser => auth.currentUser;

  static Future<User> signInAnonymouslyIfNeeded() async {
    // Tunggu Firebase memeriksa sesi login sebelumnya.
    final existingUser = await auth.authStateChanges().first;

    // Jika sudah ada akun, gunakan akun tersebut.
    if (existingUser != null) {
      return existingUser;
    }

    // Jika belum ada akun, buat akun tamu.
    final credential = await auth.signInAnonymously();

    final guestUser = credential.user;

    if (guestUser == null) {
      throw StateError('Gagal membuat akun tamu Firebase.');
    }

    return guestUser;
  }
  
  static Future<User> linkGuestAccount({
    required String email,
    required String password,
    required String displayName,
  }) async {
    final guestUser = currentUser;

    if (guestUser == null || !guestUser.isAnonymous) {
      throw StateError('Sesi akun tamu tidak ditemukan.');
    }

    // Pastikan data tamu sudah tersimpan sebelum akun dihubungkan.
    await ensureUserProfile(guestUser);

    final credential = EmailAuthProvider.credential(
      email: email.trim().toLowerCase(),
      password: password,
    );

    // Hubungkan email ke UID akun tamu yang sudah ada.
    final result = await guestUser.linkWithCredential(credential);

    final linkedUser = result.user;

    if (linkedUser == null) {
      throw StateError('Gagal mendapatkan sesi akun setelah dihubungkan.');
    }

    final cleanName = displayName.trim();

    // Perbarui identitas saja, jangan menimpa progres pengguna.
    await updateProfile(linkedUser.uid, {
      'displayName': cleanName,
      'email': linkedUser.email ?? email.trim().toLowerCase(),
    });

    if (cleanName.isNotEmpty) {
      try {
        await linkedUser.updateDisplayName(cleanName);
      } catch (_) {
        // Nama di Realtime Database tetap menjadi sumber profil aplikasi.
      }
    }

    return linkedUser;
  }


  static DatabaseReference userRef(String uid) =>
      database.ref('users/$uid');

  static DatabaseReference roomRef(String roomCode) =>
      database.ref('rooms/${roomCode.toUpperCase()}');

  static Map<String, dynamic> _asMap(Object? value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  static int _intValue(Object? value, [int fallback = 0]) {
    return value is num ? value.toInt() : fallback;
  }


  static String _defaultDisplayName(User user) {
    if (user.displayName?.trim().isNotEmpty == true) {
      return user.displayName!.trim();
    }

    if (user.isAnonymous) {
      return 'Pemain Tamu';
    }

    final emailName = user.email?.split('@').first.trim();

    if (emailName?.isNotEmpty == true) {
      return emailName!;
    }

    return 'Siswa Coder';
  }


  static Future<Map<String, dynamic>> ensureUserProfile(
    User user, {
    String? displayName,
  }) async {
    final ref = userRef(user.uid);
    final snapshot = await ref.get();

    if (!snapshot.exists) {
      final profile = <String, dynamic>{
        'uid': user.uid,
        'email': user.email ?? '',
        'displayName': (displayName?.trim().isNotEmpty ?? false)
            ? displayName!.trim()
            : _defaultDisplayName(user),

        'avatarName': 'Cewek 1',
        'avatarPath': 'assets/avatars/1.png',
        'themeColor': '#6C63FF',
        'totalXP': 0,
        'level': 1,
        'unlockedStageIndex': 0,
        'completedStages': <String, dynamic>{},
        'quizHistory': <String, dynamic>{},
        'xpEvents': <String, dynamic>{},
        'createdAt': ServerValue.timestamp,
        'updatedAt': ServerValue.timestamp,
      };
      await ref.set(profile);
      return profile;
    }

    final profile = _asMap(snapshot.value);
    final updates = <String, Object?>{
      'uid': user.uid,
      'email': user.email ?? '',
      'updatedAt': ServerValue.timestamp,
    };
    if ((profile['displayName'] as String?)?.trim().isNotEmpty != true) {
      updates['displayName'] = (displayName?.trim().isNotEmpty ?? false)
          ? displayName!.trim()
          : _defaultDisplayName(user);
    }
    if (profile['avatarPath'] == null) {
      updates['avatarPath'] = 'assets/avatars/1.png';
      updates['avatarName'] = 'Cewek 1';
    }
    if (profile['themeColor'] == null) updates['themeColor'] = '#6C63FF';
    if (profile['totalXP'] == null) updates['totalXP'] = 0;
    if (profile['level'] == null) updates['level'] = 1;
    if (profile['unlockedStageIndex'] == null) {
      updates['unlockedStageIndex'] = 0;
    }
    if (profile['completedStages'] == null) {
      updates['completedStages'] = <String, dynamic>{};
    }
    if (profile['quizHistory'] == null) {
      updates['quizHistory'] = <String, dynamic>{};
    }
    if (profile['xpEvents'] == null) {
      updates['xpEvents'] = <String, dynamic>{};
    }
    await ref.update(updates);

    final refreshed = await ref.get();
    return _asMap(refreshed.value);
  }

  static Future<Map<String, dynamic>> getUserProfile(String uid) async {
    final snapshot = await userRef(uid).get();
    return _asMap(snapshot.value);
  }

  static Stream<Map<String, dynamic>> profileStream(String uid) {
    return userRef(uid).onValue.map((event) => _asMap(event.snapshot.value));
  }

  static Future<void> updateProfile(
    String uid,
    Map<String, Object?> updates,
  ) async {
    final payload = <String, Object?>{
      ...updates,
      'updatedAt': ServerValue.timestamp,
    };
    await userRef(uid).update(payload);
  }

  /// Menambah XP hanya sekali untuk satu event (misalnya satu sesi kuis).
  static Future<bool> addXpOnce(
    String uid,
    int amount,
    String eventId,
  ) async {
    if (amount <= 0) return false;

    final result = await userRef(uid).runTransaction((Object? raw) {
      final profile = _asMap(raw);
      final events = _asMap(profile['xpEvents']);
      if (events[eventId] == true) return Transaction.abort();

      final newXp = _intValue(profile['totalXP']) + amount;
      events[eventId] = true;
      profile['xpEvents'] = events;
      profile['totalXP'] = newXp;
      profile['level'] = (newXp ~/ 300) + 1;
      profile['updatedAt'] = ServerValue.timestamp;
      return Transaction.success(profile);
    }, applyLocally: false);

    return result.committed;
  }

  /// Menyimpan hasil kuis dan XP secara atomik pada profil pengguna.
  static Future<bool> recordQuizResult({
    required String uid,
    required String eventId,
    required int correctCount,
    required int totalQuestions,
    required int xp,
  }) async {
    final result = await userRef(uid).runTransaction((Object? raw) {
      final profile = _asMap(raw);
      final events = _asMap(profile['xpEvents']);
      if (events[eventId] == true) return Transaction.abort();

      final newXp = _intValue(profile['totalXP']) + xp;
      events[eventId] = true;
      profile['xpEvents'] = events;
      profile['totalXP'] = newXp;
      profile['level'] = (newXp ~/ 300) + 1;

      final history = _asMap(profile['quizHistory']);
      history[eventId] = <String, dynamic>{
        'correctCount': correctCount,
        'totalQuestions': totalQuestions,
        'score': totalQuestions == 0
            ? 0
            : (correctCount / totalQuestions * 100).round(),
        'xp': xp,
        'completedAt': DateTime.now().millisecondsSinceEpoch,
      };
      profile['quizHistory'] = history;
      profile['updatedAt'] = ServerValue.timestamp;
      return Transaction.success(profile);
    }, applyLocally: false);

    return result.committed;
  }

  /// XP dan status babak disimpan dalam satu transaksi agar tidak bisa
  /// diklaim berulang kali dari perangkat yang sama maupun perangkat lain.
  static Future<bool> completeStage({
    required String uid,
    required int stageIndex,
    required int xp,
  }) async {
    final result = await userRef(uid).runTransaction((Object? raw) {
      final profile = _asMap(raw);
      final completed = _asMap(profile['completedStages']);
      final key = stageIndex.toString();

      if (completed[key] == true) return Transaction.abort();

      completed[key] = true;
      profile['completedStages'] = completed;

      final newXp = _intValue(profile['totalXP']) + xp;
      profile['totalXP'] = newXp;
      profile['level'] = (newXp ~/ 300) + 1;

      final currentUnlocked = _intValue(profile['unlockedStageIndex']);
      final nextUnlocked = min(stageIndex + 1, 7);
      profile['unlockedStageIndex'] = max(currentUnlocked, nextUnlocked);
      profile['updatedAt'] = ServerValue.timestamp;
      return Transaction.success(profile);
    }, applyLocally: false);

    return result.committed;
  }

  static Future<int> serverTimeOffsetMs() async {
    try {
      final snapshot = await database.ref('.info/serverTimeOffset').get();
      return _intValue(snapshot.value);
    } catch (_) {
      return 0;
    }
  }

  static int serverNowMs(int offsetMs) =>
      DateTime.now().millisecondsSinceEpoch + offsetMs;

  static String _generateRoomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return List.generate(
      8,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  static Future<void> _setPresence(
    DatabaseReference room,
    String uid,
  ) async {
    final onlineRef = room.child('players/$uid/online');
    await onlineRef.onDisconnect().set(false);
    await onlineRef.set(true);
  }

 
static Future<String> createRoom({
  required String playerName,
  required String avatarPath,
}) async {
  final user = currentUser;
  if (user == null) {
    throw StateError('Silakan login terlebih dahulu.');
  }

  final code = _generateRoomCode();
  final ref = roomRef(code);
  final offset = await serverTimeOffsetMs();
  final now = serverNowMs(offset);

  await ref.set(<String, dynamic>{
    'roomCode': code,
    'hostUid': user.uid,
    'hostName': playerName,
    'hostAvatarPath': avatarPath,
    'guestUid': '',
    'guestName': '',
    'guestAvatarPath': '',
    'status': 'waiting',
    'createdAt': ServerValue.timestamp,
    'startAt': 0,
    'questionDeadline': 0,
    'currentQuestionIndex': 0,
    'ropePosition': 0.5,
    'lastResolvedQuestionIndex': -1,
    'winnerUid': '',
    'answers': <String, dynamic>{},
    'players': <String, dynamic>{
      user.uid: <String, dynamic>{
        'name': playerName,
        'avatarPath': avatarPath,
        'online': true,
      },
    },
    'serverCreatedAtEstimate': now,
  });

  await _setPresence(ref, user.uid);
  return code;
}

  static Future<void> joinRoom({
    required String roomCode,
    required String playerName,
    required String avatarPath,
  }) async {
    final user = currentUser;
    if (user == null) throw StateError('Silakan login terlebih dahulu.');

    final code = roomCode.trim().toUpperCase();
    if (code.isEmpty) throw StateError('Masukkan kode room.');

    final ref = roomRef(code);
    final offset = await serverTimeOffsetMs();
    final now = serverNowMs(offset);

    final result = await ref.runTransaction((Object? raw) {
      if (raw == null) return Transaction.abort();

      final room = _asMap(raw);
      final hostUid = room['hostUid']?.toString() ?? '';
      final guestUid = room['guestUid']?.toString() ?? '';

      if (hostUid.isEmpty ||
          hostUid == user.uid ||
          guestUid.isNotEmpty ||
          room['status'] != 'waiting') {
        return Transaction.abort();
      }

      final players = _asMap(room['players']);
      players[user.uid] = <String, dynamic>{
        'name': playerName,
        'avatarPath': avatarPath,
        'online': true,
      };

      room['players'] = players;
      room['guestUid'] = user.uid;
      room['guestName'] = playerName;
      room['guestAvatarPath'] = avatarPath;
      room['status'] = 'countdown';
      room['startAt'] = now + 3000;
      room['questionDeadline'] = now + 13000;
      room['currentQuestionIndex'] = 0;
      room['ropePosition'] = 0.5;
      room['answers'] = <String, dynamic>{};
      room['lastResolvedQuestionIndex'] = -1;
      return Transaction.success(room);
    }, applyLocally: false);

    if (!result.committed) {
      final snapshot = await ref.get();
      if (!snapshot.exists) {
        throw StateError('Kode room tidak ditemukan.');
      }
      final room = _asMap(snapshot.value);
      if (room['hostUid'] == user.uid) {
        throw StateError('Kamu tidak bisa bergabung ke room yang kamu buat sendiri.');
      }
      if (room['status'] != 'waiting') {
        throw StateError('Room sudah dimulai atau sudah penuh.');
      }
      throw StateError('Room tidak tersedia. Periksa kembali kodenya.');
    }

    await _setPresence(ref, user.uid);
  }

  static Stream<Map<String, dynamic>?> roomStream(String roomCode) {
    return roomRef(roomCode).onValue.map((event) {
      if (!event.snapshot.exists) return null;
      return _asMap(event.snapshot.value);
    });
  }

  static Future<void> tryStartGame(
    String roomCode, {
    required int serverNow,
    required int questionDurationMs,
  }) async {
    await roomRef(roomCode).runTransaction((Object? raw) {
      if (raw == null) return Transaction.abort();
      final room = _asMap(raw);
      if (room['status'] != 'countdown') return Transaction.abort();

      final startAt = _intValue(room['startAt']);
      if (serverNow < startAt) return Transaction.abort();

      room['status'] = 'playing';
      room['currentQuestionIndex'] = 0;
      room['ropePosition'] = 0.5;
      room['questionDeadline'] = serverNow + questionDurationMs;
      room['answers'] = <String, dynamic>{};
      room['lastResolvedQuestionIndex'] = -1;
      return Transaction.success(room);
    }, applyLocally: false);
  }

  static Future<bool> submitAnswer({
    required String roomCode,
    required String uid,
    required int questionIndex,
    required int selectedIndex,
    required int serverNow,
  }) async {
    final result = await roomRef(roomCode).runTransaction((Object? raw) {
      if (raw == null) return Transaction.abort();
      final room = _asMap(raw);
      if (room['status'] != 'playing' ||
          _intValue(room['currentQuestionIndex']) != questionIndex ||
          serverNow > _intValue(room['questionDeadline'])) {
        return Transaction.abort();
      }

      final hostUid = room['hostUid']?.toString() ?? '';
      final guestUid = room['guestUid']?.toString() ?? '';
      if (uid != hostUid && uid != guestUid) return Transaction.abort();

      final answers = _asMap(room['answers']);
      final roundAnswers = _asMap(answers[questionIndex.toString()]);
      if (roundAnswers.containsKey(uid)) return Transaction.abort();

      roundAnswers[uid] = <String, dynamic>{
        'selectedIndex': selectedIndex,
        'answeredAt': serverNow,
      };
      answers[questionIndex.toString()] = roundAnswers;
      room['answers'] = answers;
      return Transaction.success(room);
    }, applyLocally: false);

    return result.committed;
  }

  /// Kedua pemain menggunakan transaksi yang sama untuk menyelesaikan ronde.
  /// Hanya satu transaksi yang dapat memajukan indeks soal pada satu waktu.
  static Future<void> resolveRound({
    required String roomCode,
    required List<int> correctAnswers,
    required int serverNow,
    required int questionDurationMs,
  }) async {
    await roomRef(roomCode).runTransaction((Object? raw) {
      if (raw == null) return Transaction.abort();
      final room = _asMap(raw);
      if (room['status'] != 'playing') return Transaction.abort();

      final questionIndex = _intValue(room['currentQuestionIndex']);
      if (questionIndex < 0 || questionIndex >= correctAnswers.length) {
        return Transaction.abort();
      }
      if (_intValue(room['lastResolvedQuestionIndex'], -1) >= questionIndex) {
        return Transaction.abort();
      }

      final answers = _asMap(room['answers']);
      final roundAnswers = _asMap(answers[questionIndex.toString()]);
      final hostUid = room['hostUid']?.toString() ?? '';
      final guestUid = room['guestUid']?.toString() ?? '';

      final hostEntry = roundAnswers[hostUid];
      final guestEntry = roundAnswers[guestUid];
      int? hostAnswer = hostEntry is Map
          ? _intValue(hostEntry['selectedIndex'], -999)
          : null;
      int? guestAnswer = guestEntry is Map
          ? _intValue(guestEntry['selectedIndex'], -999)
          : null;

      final deadline = _intValue(room['questionDeadline']);
      if ((hostAnswer == null || guestAnswer == null) &&
          serverNow < deadline) {
        return Transaction.abort();
      }

      hostAnswer ??= -1;
      guestAnswer ??= -1;

      final hostCorrect = hostAnswer == correctAnswers[questionIndex];
      final guestCorrect = guestAnswer == correctAnswers[questionIndex];

      var rope = (room['ropePosition'] as num?)?.toDouble() ?? 0.5;
      if (hostCorrect && !guestCorrect) {
        rope = (rope - 0.1).clamp(0.0, 1.0).toDouble();
      } else if (guestCorrect && !hostCorrect) {
        rope = (rope + 0.1).clamp(0.0, 1.0).toDouble();
      }

      final nextIndex = questionIndex + 1;
      final isFinished =
          rope <= 0.0 || rope >= 1.0 || nextIndex >= correctAnswers.length;

      // Isi jawaban timeout agar riwayat ronde tetap lengkap.
      roundAnswers.putIfAbsent(hostUid, () => <String, dynamic>{
            'selectedIndex': -1,
            'answeredAt': deadline,
          });
      roundAnswers.putIfAbsent(guestUid, () => <String, dynamic>{
            'selectedIndex': -1,
            'answeredAt': deadline,
          });
      answers[questionIndex.toString()] = roundAnswers;
      room['answers'] = answers;
      room['ropePosition'] = rope;
      room['lastResolvedQuestionIndex'] = questionIndex;

      if (isFinished) {
        room['status'] = 'finished';
        room['winnerUid'] = rope < 0.5
            ? hostUid
            : rope > 0.5
                ? guestUid
                : '';
        room['finishedAt'] = serverNow;
      } else {
        room['currentQuestionIndex'] = nextIndex;
        room['questionDeadline'] = serverNow + questionDurationMs;
      }

      return Transaction.success(room);
    }, applyLocally: false);
  }

  static Future<int> awardMatchXp({
    required String uid,
    required String roomCode,
    required bool isWinner,
    required bool isDraw,
  }) async {
    final reward = isDraw ? 100 : (isWinner ? 200 : 50);
    final awarded = await addXpOnce(uid, reward, 'match_${roomCode.toUpperCase()}');
    return awarded ? reward : 0;
  }


  static Future<void> cancelWaitingRoom(String roomCode, String uid) async {
    await roomRef(roomCode).runTransaction((Object? raw) {
      if (raw == null) return Transaction.abort();
      final room = _asMap(raw);
      if (room['hostUid'] != uid || room['status'] != 'waiting') {
        return Transaction.abort();
      }
      room['status'] = 'cancelled';
      room['cancelledAt'] = ServerValue.timestamp;
      return Transaction.success(room);
    }, applyLocally: false);
  }

  static Future<void> setPlayerOffline(
    String roomCode,
    String uid,
  ) async {
    try {
      await roomRef(roomCode).child('players/$uid/online').set(false);
    } catch (_) {
      // Status online bukan bagian yang menentukan hasil pertandingan.
    }
  }
}
