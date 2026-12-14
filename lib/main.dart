import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart' hide FirebaseService;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:audioplayers/audioplayers.dart';

import 'firebase_options.dart';
import 'firebase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var firebaseReady = false;
  String? firebaseError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    firebaseReady = true;
  } catch (error) {
    firebaseError = error.toString();
  }
  runApp(NetBattleApp(
    firebaseReady: firebaseReady,
    firebaseError: firebaseError,
  ));
}

// ---------------------------------------------------------------------------
// MODEL KELAS DATA UNTUK MENGHINDARI ERROR LIST & MAP DINAMIS
// ---------------------------------------------------------------------------
class SectionModel {
  final String header;
  final String body;
  final bool isCode;

  SectionModel({
    required this.header,
    required this.body,
    this.isCode = false,
  });
}

class CheckpointModel {
  final String question;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  CheckpointModel({
    required this.question,
    required this.options,
    required this.correctIndex,
    required this.explanation,
  });
}

class StageModel {
  final String title;
  final String desc;
  final List<SectionModel> sections;
  final CheckpointModel checkpoint;
  final int xp;

  StageModel({
    required this.title,
    required this.desc,
    required this.sections,
    required this.checkpoint,
    required this.xp,
  });
}

class QuestionModel {
  final String question;
  final List<String> options;
  final int answer;
  final String explanation;

  QuestionModel({
    required this.question,
    required this.options,
    required this.answer,
    required this.explanation,
  });
}

// ---------------------------------------------------------------------------
// APP ROOT & THEME STATE
// ---------------------------------------------------------------------------
class NetBattleApp extends StatefulWidget {
  final bool firebaseReady;
  final String? firebaseError;

  const NetBattleApp({
    super.key,
    required this.firebaseReady,
    this.firebaseError,
  });

  static NetBattleAppState of(BuildContext context) =>
      context.findAncestorStateOfType<NetBattleAppState>()!;

  @override
  State<NetBattleApp> createState() => NetBattleAppState();
}

class NetBattleAppState extends State<NetBattleApp> {
  Color _primaryThemeColor = const Color(0xFF6C63FF);

  void updateThemeColor(Color newColor) {
    if (_primaryThemeColor == newColor) return;
    setState(() => _primaryThemeColor = newColor);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NetBattle Code Arena',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        primaryColor: _primaryThemeColor,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _primaryThemeColor,
          primary: _primaryThemeColor,
        ),
        scaffoldBackgroundColor: const Color(0xFFF4F6F9),
        useMaterial3: true,
      ),
      home: widget.firebaseReady
          ? const SplashScreen()
          : FirebaseSetupScreen(error: widget.firebaseError),
    );
  }
}

class FirebaseSetupScreen extends StatelessWidget {
  final String? error;
  const FirebaseSetupScreen({super.key, this.error});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F2),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_rounded, size: 56, color: Colors.orange),
                    const SizedBox(height: 16),
                    const Text(
                      'Firebase belum terhubung',
                      style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Firebase belum berhasil diinisialisasi. Periksa apakah google-services.json dan firebase_options.dart berasal dari project NetBattleArena, lalu jalankan flutter pub get dan flutter run kembali.',
                      textAlign: TextAlign.center,
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      SelectableText(
                        error!,
                        style: const TextStyle(fontSize: 11, color: Colors.black54),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}


class _AuthSession {
  final User user;
  final Map<String, dynamic> profile;

  const _AuthSession({
    required this.user,
    required this.profile,
  });
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<_AuthSession> _sessionFuture;

  @override
  void initState() {
    super.initState();
    _sessionFuture = _prepareSession();
  }

  Future<_AuthSession> _prepareSession() async {
    // Gunakan akun lama atau buat akun tamu otomatis.
    final user =
        await FirebaseService.signInAnonymouslyIfNeeded();

    // Ambil atau buat profil pengguna.
    final profile =
        await FirebaseService.ensureUserProfile(user);

    return _AuthSession(
      user: user,
      profile: profile,
    );
  }

  void _retry() {
    setState(() {
      _sessionFuture = _prepareSession();
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AuthSession>(
      future: _sessionFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _LoadingScreen(
            message: 'Menyiapkan akun dan progres...',
          );
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return _ErrorScreen(
            message:
                'Gagal menyiapkan akun: ${snapshot.error}',
            onRetry: _retry,
          );
        }

        final session = snapshot.data!;
        final user = session.user;
        final profile = session.profile;

        final themeColor = _colorFromHex(
          profile['themeColor']?.toString(),
        );

        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            NetBattleApp.of(context)
                .updateThemeColor(themeColor);
          }
        });

        return HomeScreen(
          studentName:
              profile['displayName']?.toString() ??
              (user.isAnonymous ? 'Pemain Tamu' : 'Siswa Coder'),
          studentEmail: user.email ?? '',
          mascotImagePath:
              profile['avatarPath']?.toString(),
          themeColor: themeColor,
        );
      },
    );
  }
}


class _LoadingScreen extends StatelessWidget {
  final String message;
  const _LoadingScreen({required this.message});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 14),
              Text(message),
            ],
          ),
        ),
      );
}

class _ErrorScreen extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const _ErrorScreen({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                ElevatedButton(onPressed: onRetry, child: const Text('Coba lagi')),
              ],
            ),
          ),
        ),
      );
}

Color _colorFromHex(String? hex) {
  if (hex == null || hex.isEmpty) return const Color(0xFF6C63FF);
  final cleaned = hex.replaceAll('#', '').trim();
  final parsed = int.tryParse(cleaned, radix: 16);
  if (parsed == null) return const Color(0xFF6C63FF);
  return Color(cleaned.length <= 6 ? (0xFF000000 | parsed) : parsed);
}

// ---------------------------------------------------------------------------
// 1. SPLASH SCREEN
// ---------------------------------------------------------------------------
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const AuthGate()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).primaryColor,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.2),
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.code_rounded, size: 90, color: Colors.white),
            ),
            const SizedBox(height: 24),
            const Text(
              'NETBATTLE CODE ARENA',
              style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: 2, color: Colors.white),
            ),
            const SizedBox(height: 8),
            const Text('Belajar Pemrograman Dasar & Logika Koding!', style: TextStyle(fontSize: 14, color: Colors.white70)),
            const SizedBox(height: 48),
            const CircularProgressIndicator(color: Colors.amberAccent),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. AUTH LOGIN & REGISTRASI EMAIL
// ---------------------------------------------------------------------------

class AuthLoginScreen extends StatefulWidget {
  final bool initialSignUp;

  const AuthLoginScreen({
    super.key,
    this.initialSignUp = false,
  });

  @override
  State<AuthLoginScreen> createState() => _AuthLoginScreenState();
}


class _AuthLoginScreenState extends State<AuthLoginScreen> {
  bool _isSignUp = false;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  bool _isLoading = false;
  @override
  void initState() {
    super.initState();
    _isSignUp = widget.initialSignUp;
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  String _authErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'email-already-in-use': return 'Email sudah terdaftar. Silakan login.';
      case 'invalid-email': return 'Format email tidak valid.';
      case 'weak-password': return 'Password minimal 6 karakter.';
      case 'user-not-found':
      case 'invalid-credential': return 'Email atau password tidak sesuai.';
      case 'wrong-password': return 'Password salah.';
      case 'network-request-failed': return 'Koneksi internet bermasalah. Coba lagi.';
      case 'too-many-requests': return 'Terlalu banyak percobaan. Coba beberapa saat lagi.';
      default: return error.message ?? 'Autentikasi gagal. Silakan coba lagi.';
    }
  }

  Future<void> _sendPasswordReset() async {
    final email = _emailController.text.trim().toLowerCase();
    if (!RegExp(r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$").hasMatch(email)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan email yang valid terlebih dahulu.')),
      );
      return;
    }
    try {
      await FirebaseService.auth.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tautan reset password telah dikirim ke email kamu.')),
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_authErrorMessage(error)), backgroundColor: Colors.redAccent),
      );
    }
  }


Future<void> _handleAuth() async {
  final email = _emailController.text.trim().toLowerCase();
  final password = _passwordController.text;
  final name = _nameController.text.trim();

  if (email.isEmpty || password.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Email dan password wajib diisi!'),
      ),
    );
    return;
  }

  if (!RegExp(
    r"^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$",
  ).hasMatch(email)) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Format email tidak valid.'),
      ),
    );
    return;
  }

  if (_isSignUp && name.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Masukkan nama lengkapmu!'),
      ),
    );
    return;
  }

  if (password.length < 6) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Password minimal 6 karakter.'),
      ),
    );
    return;
  }

  setState(() => _isLoading = true);

  try {
    if (_isSignUp) {
      // REGISTRASI: HUBUNGKAN AKUN TAMU DENGAN EMAIL
      final currentUser = FirebaseService.currentUser;

      if (currentUser == null || !currentUser.isAnonymous) {
        throw StateError(
          'Sesi akun tamu tidak ditemukan. Silakan kembali ke dashboard.',
        );
      }

      await FirebaseService.linkGuestAccount(
        email: email,
        password: password,
        displayName: name,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Akun berhasil dibuat! Progres kamu tetap tersimpan.',
          ),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const AuthGate(),
        ),
        (route) => false,
      );

    } else {
      // LOGIN: MASUK KE AKUN EMAIL YANG SUDAH ADA
      final currentUser = FirebaseService.currentUser;

      if (currentUser?.isAnonymous == true) {
        final shouldContinue = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Login ke akun lain?'),
            content: const Text(
              'Progres akun tamu tidak otomatis digabung '
              'dengan akun email yang sudah ada. '
              'Jika ingin mempertahankan progres tamu, '
              'gunakan menu Daftar Akun.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext, false);
                },
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext, true);
                },
                child: const Text('Lanjut Login'),
              ),
            ],
          ),
        );

        if (!mounted || shouldContinue != true) return;
      }

      final credential = await FirebaseService.auth
          .signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = credential.user;

      if (user == null) {
        throw StateError('Sesi login tidak ditemukan.');
      }

      await FirebaseService.ensureUserProfile(user);

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const AuthGate(),
        ),
        (route) => false,
      );
    }

  } on FirebaseAuthException catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_authErrorMessage(error)),
        backgroundColor: Colors.redAccent,
      ),
    );

  } catch (error) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Terjadi kesalahan: $error'),
        backgroundColor: Colors.redAccent,
      ),
    );

  } finally {
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }
}

  @override
  Widget build(BuildContext context) {
    final themeColor = Theme.of(context).primaryColor;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.alternate_email_rounded, size: 70, color: themeColor),
                const SizedBox(height: 12),
                Text(
                  _isSignUp ? 'Daftar Akun Siswa (Email)' : 'Login Portal Siswa',
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF2D3142)),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Gunakan email aktif yang valid untuk masuk',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 28),
                if (_isSignUp) ...[
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(labelText: 'Nama Lengkap', prefixIcon: const Icon(Icons.person_outline), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                  ),
                  const SizedBox(height: 16),
                ],
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(labelText: 'Alamat Email', hintText: 'contoh: student@netbattle.com', prefixIcon: const Icon(Icons.email_outlined), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _passwordController,
                  obscureText: true,
                  decoration: InputDecoration(labelText: 'Password', prefixIcon: const Icon(Icons.lock_outline), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14))),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: themeColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                    onPressed: _isLoading ? null : _handleAuth,
                    child: _isLoading
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(_isSignUp ? 'DAFTAR & BUAT MASKOT' : 'MASUK KE ARENA', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white)),
                  ),
                ),
                const SizedBox(height: 16),
                if (!_isSignUp)
                  TextButton(
                    onPressed: _isLoading ? null : _sendPasswordReset,
                    child: const Text('Lupa password? Kirim tautan reset'),
                  ),
                TextButton(
                  onPressed: _isLoading ? null : () => setState(() => _isSignUp = !_isSignUp),
                  child: Text(_isSignUp ? 'Sudah punya akun? Login di sini' : 'Belum punya akun? Daftar dengan Email', style: TextStyle(color: themeColor, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. MASKOT AVATAR CUSTOMIZER (COZY, FORMAL & COMPACT GRID)
// ---------------------------------------------------------------------------
class AvatarCustomizerScreen extends StatefulWidget {
  final String username;
  final String email;
  final bool isInitialSetup;
  final Color themeColor;
  final String? initialAvatarPath;

  const AvatarCustomizerScreen({
    super.key,
    required this.username,
    required this.email,
    this.isInitialSetup = false,
    this.themeColor = const Color(0xFF6C63FF),
    this.initialAvatarPath,
  });

  @override
  State<AvatarCustomizerScreen> createState() => _AvatarCustomizerScreenState();
}

class _AvatarCustomizerScreenState extends State<AvatarCustomizerScreen> {
  // 0: Semua (10), 1: Perempuan (5), 2: Laki-Laki (5)
  int _selectedGenderFilter = 0;
  int _selectedAvatarIndex = 0;
  late int _colorIndex;
  bool _isSaving = false;

  // 10 maskot: 5 Perempuan & 5 Laki-Laki
  final List _avatarOptions = [
    {'name': 'Cewek 1', 'gender': 'female', 'path': 'assets/avatars/1.png'},
    {'name': 'Cowok 2', 'gender': 'male', 'path': 'assets/avatars/2.png'},
    {'name': 'Cewek 3', 'gender': 'female', 'path': 'assets/avatars/3.png'},
    {'name': 'Cowok 4', 'gender': 'male', 'path': 'assets/avatars/4.png'},
    {'name': 'Cewek 5', 'gender': 'female', 'path': 'assets/avatars/5.png'},
    {'name': 'Cowok 1', 'gender': 'male', 'path': 'assets/avatars/6.png'},
    {'name': 'Cewek 2', 'gender': 'female', 'path': 'assets/avatars/7.png'},
    {'name': 'Cowok 3', 'gender': 'male', 'path': 'assets/avatars/8.png'},
    {'name': 'Cewek 4', 'gender': 'female', 'path': 'assets/avatars/9.png'},
    {'name': 'Cowok 5', 'gender': 'male', 'path': 'assets/avatars/10.png'},
  ];

  final List _themeColors = [
    {'name': 'Cyber Indigo', 'color': const Color(0xFF6C63FF)},
    {'name': 'Blaze Orange', 'color': const Color(0xFFE67E22)},
    {'name': 'Matrix Green', 'color': const Color(0xFF1E8E6E)},
    {'name': 'Royal Purple', 'color': const Color(0xFF7B4FD6)},
    {'name': 'Ruby Red', 'color': const Color(0xFFD64545)},
  ];

  @override
  void initState() {
    super.initState();
    int foundIdx = 0;
    for (int i = 0; i < _themeColors.length; i++) {
      if ((_themeColors[i]['color'] as Color) == widget.themeColor) {
        foundIdx = i;
        break;
      }
    }
    _colorIndex = foundIdx;
    final avatarIndex = _avatarOptions.indexWhere(
      (item) => item['path'] == widget.initialAvatarPath,
    );
    if (avatarIndex >= 0) _selectedAvatarIndex = avatarIndex;
  }

  Future<void> _saveSelection() async {
    final user = FirebaseService.currentUser;
    if (user == null) return;
    final activeColor = _themeColors[_colorIndex]['color'] as Color;
    final selected = _avatarOptions[_selectedAvatarIndex];
    setState(() => _isSaving = true);
    try {
      await FirebaseService.updateProfile(user.uid, {
        'avatarName': selected['name'] as String,
        'avatarPath': selected['path'] as String,
        'themeColor': '#${activeColor.value.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}',
      });
      if (!mounted) return;
      NetBattleApp.of(context).updateThemeColor(activeColor);
      if (widget.isInitialSetup) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => HomeScreen(
              studentName: widget.username,
              studentEmail: widget.email,
              mascotImagePath: selected['path'] as String,
              themeColor: activeColor,
            ),
          ),
          (route) => false,
        );
      } else {
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan avatar: $error')),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  List _getFilteredAvatars() {
    if (_selectedGenderFilter == 1) {
      return _avatarOptions.where((item) => item['gender'] == 'female').toList();
    }
    if (_selectedGenderFilter == 2) {
      return _avatarOptions.where((item) => item['gender'] == 'male').toList();
    }
    return _avatarOptions;
  }

  @override
  Widget build(BuildContext context) {
    Color activeColor = _themeColors[_colorIndex]['color'] as Color;
    String selectedPath = _avatarOptions[_selectedAvatarIndex]['path'] as String;
    String selectedName = _avatarOptions[_selectedAvatarIndex]['name'] as String;
    List filteredList = _getFilteredAvatars();
    double screenWidth = MediaQuery.of(context).size.width;
    int gridColumns = screenWidth >= 700 ? 5 : 4;

    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F2),
      appBar: AppBar(
        title: Text(
          widget.isInitialSetup ? 'Pilih Maskot Profil' : 'Pengaturan Avatar',
          style: const TextStyle(
            color: Color(0xFF1F2430),
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
        centerTitle: false,
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: const IconThemeData(color: Color(0xFF1F2430)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(color: const Color(0xFFE9E6DF), height: 1),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                children: [
                  // KARTU PREVIEW ATAS (COZY & RINGKAS, ANTI OVERFLOW)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFE7E4DC)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.03),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 96,
                              height: 96,
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: const Color(0xFFFAF9F7),
                                border: Border.all(
                                  color: activeColor,
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: activeColor.withValues(alpha: 0.16),
                                    blurRadius: 16,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ClipOval(
                                child: Image.asset(
                                  selectedPath,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Icon(
                                      Icons.person,
                                      size: 44,
                                      color: activeColor,
                                    );
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(width: 16),
                            Flexible(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    widget.username,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF1F2430),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    widget.email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Color(0xFF6B7080),
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: activeColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      'Maskot Terpilih: $selectedName',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: activeColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Divider(height: 1, color: Color(0xFFEFEDE7)),
                        const SizedBox(height: 10),
                        // PILIHAN WARNA TEMA
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            const Text(
                              'Aksen Tema:',
                              style: TextStyle(
                                color: Color(0xFF5A6070),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            ...List.generate(_themeColors.length, (i) {
                              Color c = _themeColors[i]['color'] as Color;
                              bool isColorActive = _colorIndex == i;
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _colorIndex = i);
                                },
                                child: Container(
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color: c,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isColorActive
                                          ? const Color(0xFF1F2430)
                                          : Colors.white,
                                      width: isColorActive ? 2 : 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.08,
                                        ),
                                        blurRadius: 3,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // FILTER KARAKTER (SEMUA / PEREMPUAN / LAKI-LAKI)
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE7E4DC)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildFilterTab(
                            0,
                            Icons.grid_view_rounded,
                            'Semua (10)',
                            activeColor,
                          ),
                        ),
                        Expanded(
                          child: _buildFilterTab(
                            1,
                            Icons.face_3_outlined,
                            'Perempuan (5)',
                            activeColor,
                          ),
                        ),
                        Expanded(
                          child: _buildFilterTab(
                            2,
                            Icons.face_outlined,
                            'Laki-Laki (5)',
                            activeColor,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // AREA SCROLL HANYA UNTUK PILIHAN GAMBAR (UKURAN KARTU PAS & JELAS)
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE7E4DC)),
                      ),
                      child: GridView.builder(
                        itemCount: filteredList.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: gridColumns,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 8,
                          childAspectRatio: 1.05,
                        ),
                        itemBuilder: (context, index) {
                          final item = filteredList[index];
                          final String path = item['path'] as String;
                          final String label = item['name'] as String;
                          bool isSelected = selectedPath == path;

                          return GestureDetector(
                            onTap: () {
                              int realIndex = _avatarOptions.indexWhere(
                                (element) => element['path'] == path,
                              );
                              if (realIndex != -1) {
                                setState(() {
                                  _selectedAvatarIndex = realIndex;
                                });
                              }
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? activeColor.withValues(alpha: 0.08)
                                    : const Color(0xFFFAF9F7),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? activeColor
                                      : const Color(0xFFE6E3DC),
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              padding: const EdgeInsets.all(6),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Image.asset(
                                          path,
                                          fit: BoxFit.contain,
                                          errorBuilder:
                                              (context, error, stackTrace) {
                                                return Icon(
                                                  Icons.broken_image,
                                                  size: 24,
                                                  color: Colors.grey.shade400,
                                                );
                                              },
                                        ),
                                        if (isSelected)
                                          Positioned(
                                            top: 2,
                                            right: 2,
                                            child: Container(
                                              padding: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                color: activeColor,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.check,
                                                size: 10,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isSelected
                                          ? activeColor
                                          : const Color(0xFF3A3F4B),
                                      fontSize: 10,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // TOMBOL SIMPAN
                  SizedBox(
                    width: double.infinity,
                    height: 46,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: activeColor,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        elevation: 0,
                      ),
                      onPressed: _isSaving ? null : _saveSelection,
                      child: _isSaving
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text(
                              'Simpan & Jadikan Foto Profil',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFilterTab(
    int filterIndex,
    IconData icon,
    String label,
    Color activeColor,
  ) {
    bool isSelected = _selectedGenderFilter == filterIndex;
    return GestureDetector(
      onTap: () => setState(() => _selectedGenderFilter = filterIndex),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? activeColor : const Color(0xFF6B7080),
              size: 15,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSelected ? activeColor : const Color(0xFF6B7080),
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 11.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// ---------------------------------------------------------------------------
// 4. HOME SCREEN
// ---------------------------------------------------------------------------
class HomeScreen extends StatefulWidget {
  final String studentName;
  final String studentEmail;
  final String? mascotImagePath;
  final Color themeColor;

  const HomeScreen({
    super.key,
    required this.studentName,
    required this.studentEmail,
    this.mascotImagePath,
    this.themeColor = const Color(0xFF6C63FF),
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _userXP = 0;
  int _unlockedStageIndex = 0;
  late String _currentName;
  String? _mascotImagePath;
  late Color _activeThemeColor;
  Set<int> _completedStages = <int>{};
  int _quizCount = 0;
  StreamSubscription<Map<String, dynamic>>? _profileSubscription;

  int get level => (_userXP / 300).floor() + 1;

  @override
  void initState() {
    super.initState();
    _currentName = widget.studentName;
    _mascotImagePath = widget.mascotImagePath;
    _activeThemeColor = widget.themeColor;

    final user = FirebaseService.currentUser;
    if (user != null) {
      _profileSubscription = FirebaseService.profileStream(user.uid).listen((profile) {
        if (!mounted || profile.isEmpty) return;
        final completed = profile['completedStages'];
        final quizHistory = profile['quizHistory'];
        final quizMap = quizHistory is Map
            ? Map<String, dynamic>.from(quizHistory)
            : <String, dynamic>{};
        final completedMap = completed is Map
            ? Map<String, dynamic>.from(completed)
            : <String, dynamic>{};
        final color = _colorFromHex(profile['themeColor']?.toString());
        setState(() {
          _currentName = profile['displayName']?.toString() ?? _currentName;
          _mascotImagePath = profile['avatarPath']?.toString() ?? _mascotImagePath;
          _userXP = (profile['totalXP'] as num?)?.toInt() ?? 0;
          _unlockedStageIndex = (profile['unlockedStageIndex'] as num?)?.toInt() ?? 0;
          _completedStages = completedMap.entries
              .where((entry) => entry.value == true)
              .map((entry) => int.tryParse(entry.key))
              .whereType<int>()
              .toSet();
          _activeThemeColor = color;
          _quizCount = quizMap.length;
        });
        NetBattleApp.of(context).updateThemeColor(color);
      }, onError: (Object error) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal memuat data profil Firebase: $error')),
        );
      });
    }
  }

  @override
  void dispose() {
    _profileSubscription?.cancel();
    super.dispose();
  }

  Future<void> _addXP(int points) async {
    final user = FirebaseService.currentUser;
    if (user == null || points <= 0) return;
    final eventId = 'bonus_${DateTime.now().microsecondsSinceEpoch}';
    try {
      await FirebaseService.addXpOnce(user.uid, points, eventId);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('XP belum berhasil disimpan: $error')),
      );
    }
  }

  Future<void> _saveQuizResult(Map<dynamic, dynamic> result) async {
    final user = FirebaseService.currentUser;
    if (user == null) return;
    final xp = (result['xp'] as num?)?.toInt() ?? 0;
    final correct = (result['correct'] as num?)?.toInt() ?? 0;
    final total = (result['total'] as num?)?.toInt() ?? 0;
    final eventId = 'quiz_${DateTime.now().microsecondsSinceEpoch}';
    try {
      await FirebaseService.recordQuizResult(
        uid: user.uid,
        eventId: eventId,
        correctCount: correct,
        totalQuestions: total,
        xp: xp,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hasil kuis belum berhasil disimpan: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F5F2),
      appBar: AppBar(
        title: Row(
          children: const [
            Icon(Icons.code, color: Colors.amber, size: 28),
            SizedBox(width: 8),
            Text(
              'NetBattle Code Arena',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3142),
              ),
            ),
          ],
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            icon: Icon(
              Icons.account_circle,
              color: _activeThemeColor,
              size: 32,
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ProfileScreen(
                    currentEmail: widget.studentEmail,
                    currentName: _currentName,
                    userXP: _userXP,
                    level: level,
                    themeColor: _activeThemeColor,
                    currentAvatarPath: _mascotImagePath,
                    unlockedStageIndex: _unlockedStageIndex,
                    completedStageCount: _completedStages.length,
                    quizCount: _quizCount,
                    onProfileUpdated: (newName) {
                      setState(() {
                        _currentName = newName;
                      });
                    },
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    _activeThemeColor,
                    _activeThemeColor.withValues(alpha: 0.75),
                  ],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  // FOTO PROFIL MASKOT BERBENTUK LINGKARAN
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.25),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: ClipOval(
                      child: Container(
                        width: 62,
                        height: 62,
                        color: Colors.white,
                        child: _mascotImagePath != null &&
                                _mascotImagePath!.isNotEmpty
                            ? Image.asset(
                                _mascotImagePath!,
                                fit: BoxFit.contain,
                                errorBuilder: (c, e, s) => Icon(
                                  Icons.smart_toy_rounded,
                                  color: _activeThemeColor,
                                  size: 34,
                                ),
                              )
                            : Icon(
                                Icons.smart_toy_rounded,
                                color: _activeThemeColor,
                                size: 34,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _currentName,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Level $level • $_userXP XP',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: (_userXP % 300) / 300,
                          color: Colors.amberAccent,
                          backgroundColor: Colors.white24,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.checkroom, color: Colors.white),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AvatarCustomizerScreen(
                          username: _currentName,
                          email: widget.studentEmail,
                          themeColor: _activeThemeColor,
                          initialAvatarPath: _mascotImagePath,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Menu Misi Belajar Pemrograman',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF2D3142),
              ),
            ),
            const SizedBox(height: 14),

            _buildGameCard(
              context,
              title: 'Quest: Modul Materi (8 Babak)',
              subtitle:
                  'Pelajari konsep mendalam & jawab checkpoint untuk membuka babak',
              icon: Icons.menu_book_rounded,
              color: Colors.green,
              xp: '+150 XP/Babak',
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => QuestScreen(
                      unlockedStageIndex: _unlockedStageIndex,
                      completedStages: _completedStages,
                      onStageCompleted: (stageIndex, xpGained) async {
                        final user = FirebaseService.currentUser;
                        if (user == null) return false;
                        return FirebaseService.completeStage(
                          uid: user.uid,
                          stageIndex: stageIndex,
                          xp: xpGained,
                        );
                      },
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            _buildGameCard(
              context,
              title: 'Battle Tarik Tambang (1v1)',
              subtitle: 'Lengkapi sintaks koding rumpang untuk menarik tali!',
              icon: Icons.sports_kabaddi_rounded,
              color: Colors.orange,
              xp: '+200 XP',
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        CustomRoomScreen(currentUserName: _currentName),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            _buildGameCard(
              context,
              title: 'Battle Kuis Kilat (10 Soal Solo)',
              subtitle: 'Tantangan kuis cepat 10 soal logika & koding',
              icon: Icons.flash_on_rounded,
              color: _activeThemeColor,
              xp: '+100 XP',
              onTap: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const QuizBattleScreen(),
                  ),
                );
                if (result is Map) await _saveQuizResult(result);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameCard(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required String xp,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: color, size: 30),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF2D3142),
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade100,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              xp,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.amber.shade900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
// ---------------------------------------------------------------------------
// 5. QUEST SCREEN (MENGGUNAKAN OBJEK MODEL YANG AMAN DARI ERROR)
// ---------------------------------------------------------------------------
class QuestScreen extends StatefulWidget {
  final int unlockedStageIndex;
  final Set<int> completedStages;
  final Future<bool> Function(int stageIndex, int xpGained) onStageCompleted;

  const QuestScreen({
    super.key,
    required this.unlockedStageIndex,
    required this.completedStages,
    required this.onStageCompleted,
  });

  @override
  State<QuestScreen> createState() => _QuestScreenState();
}

class _QuestScreenState extends State<QuestScreen> {
  late int currentUnlocked = widget.unlockedStageIndex;
  late Set<int> completedStages = Set<int>.from(widget.completedStages);

  final List<StageModel> stages = <StageModel>[
    StageModel(
      title: 'Babak 1: Konsep Algoritma, Memori & Variabel',
      desc: 'Modul Lengkap: Memahami wadah memori, aturan penamaan variabel, dan Output.',
      sections: <SectionModel>[
        SectionModel(
          header: '1. Apa itu Algoritma dan Variabel?',
          body: 'Dalam dunia komputer, Algoritma adalah langkah-langkah logis berurutan untuk menyelesaikan masalah.\n\nKetika program berjalan, data (seperti nama, skor, atau harga) perlu disimpan di dalam RAM komputer. Wadah penyimpanan sementara di dalam memori inilah yang disebut Variabel.',
          isCode: false,
        ),
        SectionModel(
          header: '2. Aturan Penamaan Variabel (Naming Convention)',
          body: '- Menggunakan camelCase (contoh: namaLengkap, skorPemain).\n- Tidak boleh diawali angka (contoh salah: 1nama).\n- Tidak boleh menggunakan spasi (contoh salah: nama saya).\n- Bersifat Case-Sensitive (nama dan Nama dianggap dua variabel yang berbeda).',
          isCode: false,
        ),
        SectionModel(
          header: '3. Contoh Kode Koding Nyata (Dart/Java/C++)',
          body: 'String namaSiswa = "Satria Coder";\nint nilaiUjian = 95;\n\n// Menampilkan output ke konsol\nprint("Nama: " + namaSiswa);\nprint("Nilai: " + nilaiUjian.toString());',
          isCode: true,
        ),
      ],
      checkpoint: CheckpointModel(
        question: 'Pertanyaan Checkpoint:\nAturan penamaan variabel manakah yang BENAR berdasarkan materi di atas?',
        options: <String>['1namaSiswa', 'nama lengkap', 'skorPemain', 'nama-siswa'],
        correctIndex: 2,
        explanation: 'Aturan penamaan variabel yang benar harus menggunakan format camelCase (seperti skorPemain), tidak boleh menggunakan spasi, dan tidak boleh diawali dengan angka.',
      ),
      xp: 150,
    ),
    StageModel(
      title: 'Babak 2: Tipe Data Dasar & Operator Aritmatika',
      desc: 'Modul Lengkap: int, double, String, bool, serta perhitungan matematika.',
      sections: <SectionModel>[
        SectionModel(
          header: '1. Pengenalan Tipe Data Statis',
          body: 'Tipe data menentukan jenis nilai apa yang boleh disimpan dalam sebuah variabel:\n- int (Integer): Bilangan bulat positif/negatif.\n- double: Angka desimal bertitik (contoh: 3.14).\n- String: Deretan karakter teks di dalam tanda petik.\n- bool: Nilai logika true atau false.',
          isCode: false,
        ),
        SectionModel(
          header: '2. Studi Kasus Perhitungan Toko',
          body: 'int hargaBarang = 15000;\nint jumlahBeli = 3;\nint totalHarga = hargaBarang * jumlahBeli;\nprint("Total: " + totalHarga.toString());',
          isCode: true,
        ),
      ],
      checkpoint: CheckpointModel(
        question: 'Pertanyaan Checkpoint:\nTipe data apakah yang paling tepat untuk menyimpan angka desimal 3.14?',
        options: <String>['int', 'double', 'String', 'bool'],
        correctIndex: 1,
        explanation: 'Tipe data double digunakan khusus untuk menampung nilai angka pecahan atau desimal yang memiliki titik koma/desimal.',
      ),
      xp: 150,
    ),
    StageModel(
      title: 'Babak 3: Percabangan Logika (If - Else)',
      desc: 'Modul Lengkap: Pengambilan keputusan otomatis berdasarkan ekspresi Boolean.',
      sections: <SectionModel>[
        SectionModel(
          header: '1. Mengapa Perlu Percabangan?',
          body: 'Program cerdas mengambil keputusan berbeda menggunakan kondisi IF. Operator perbandingan meliputi ==, !=, >, <, >=, dan <=.',
          isCode: false,
        ),
        SectionModel(
          header: '2. Kode Sistem Kelulusan Ujian',
          body: 'int nilaiSiswa = 78;\nif (nilaiSiswa >= 75) {\n  print("LULUS");\n} else {\n  print("REMIDI");\n}',
          isCode: true,
        ),
      ],
      checkpoint: CheckpointModel(
        question: 'Pertanyaan Checkpoint:\nSimbol apa yang digunakan untuk membandingkan dua nilai "SAMA DENGAN"?',
        options: <String>['=', '==', '!=', '=>'],
        correctIndex: 1,
        explanation: 'Simbol tanda sama dengan ganda (==) adalah operator perbandingan kesetaraan, sedangkan tanda (=) tunggal digunakan untuk proses assignment (pengisian nilai).',
      ),
      xp: 200,
    ),
    StageModel(
      title: 'Babak 4: Percabangan Majemuk (Else If & Logical Operators)',
      desc: 'Modul Lengkap: Logika DAN (&&), ATAU (||), serta pengkondisian bersarang.',
      sections: <SectionModel>[
        SectionModel(
          header: '1. Operator Logika Kombinasi',
          body: '- AND (&&): Kedua syarat HARUS bernilai TRUE.\n- OR (||): Cukup SALAH SATU syarat bernilai TRUE.',
          isCode: false,
        ),
      ],
      checkpoint: CheckpointModel(
        question: 'Pertanyaan Checkpoint:\nOperator logika manakah yang mengharuskan KEDUA syarat bernilai TRUE?',
        options: <String>['||', '&&', '!', '=='],
        correctIndex: 1,
        explanation: 'Operator AND (&&) menghasilkan nilai true hanya jika seluruh kondisi yang dihubungkan bernilai true secara bersamaan.',
      ),
      xp: 200,
    ),
    StageModel(
      title: 'Babak 5: Perulangan Terhitung (For Loop)',
      desc: 'Modul Lengkap: Otomatisasi tugas berulang dengan counter increment.',
      sections: <SectionModel>[
        SectionModel(
          header: '1. Struktur For Loop',
          body: 'for (inisialisasi; kondisi_batas; iterasi) { ... }\nContoh: int i = 1; i <= 5; i++',
          isCode: false,
        ),
      ],
      checkpoint: CheckpointModel(
        question: 'Pertanyaan Checkpoint:\nBagian manakah pada For Loop yang berfungsi menambahkan nilai hitungan setiap putaran?',
        options: <String>['Inisialisasi', 'Kondisi batas', 'Iterasi (i++)', 'Blok cetak'],
        correctIndex: 2,
        explanation: 'Bagian iterasi (seperti i++) dieksekusi di akhir setiap putaran loop untuk menambah atau mengubah nilai penghitung.',
      ),
      xp: 250,
    ),
    StageModel(
      title: 'Babak 6: Perulangan Kondisional (While Loop)',
      desc: 'Modul Lengkap: Loop berbasis kondisi dinamis dan Infinite Loop Hazard.',
      sections: <SectionModel>[
        SectionModel(
          header: '1. Bahaya Infinite Loop',
          body: 'Jika kondisi dalam While selalu bernilai true tanpa ada pembaruan variabel, aplikasi akan mengalami crash/hang.',
          isCode: false,
        ),
      ],
      checkpoint: CheckpointModel(
        question: 'Pertanyaan Checkpoint:\nApa akibat jika pengkondisian While bernilai true terus-menerus tanpa henti?',
        options: <String>['Program berjalan sangat cepat', 'Infinite Loop (Crash)', 'Data tersimpan otomatis', 'Tidak terjadi apa-apa'],
        correctIndex: 1,
        explanation: 'Kondisi true tanpa henti memicu Infinite Loop yang menghabiskan sumber daya memori dan membuat aplikasi mengalami crash.',
      ),
      xp: 250,
    ),
    StageModel(
      title: 'Babak 7: Fungsi / Subprogram (Method)',
      desc: 'Modul Lengkap: Pemrograman modular, parameter, dan nilai kembalian.',
      sections: <SectionModel>[
        SectionModel(
          header: '1. Void vs Return Function',
          body: '- Void: Fungsi tanpa nilai kembalian.\n- Return: Fungsi yang mengolah data lalu mengembalikan nilai hasil.',
          isCode: false,
        ),
      ],
      checkpoint: CheckpointModel(
        question: 'Pertanyaan Checkpoint:\nKata kunci apa yang digunakan untuk mengembalikan nilai dari sebuah fungsi?',
        options: <String>['print', 'void', 'return', 'main'],
        correctIndex: 2,
        explanation: 'Kata kunci return berfungsi untuk mengalirkan hasil keluaran data kembali ke bagian pemanggil fungsi tersebut.',
      ),
      xp: 300,
    ),
    StageModel(
      title: 'Babak 8: Struktur Data Array / List',
      desc: 'Modul Lengkap: Koleksi data sejenis dan elemen Zero-Indexed.',
      sections: <SectionModel>[
        SectionModel(
          header: '1. Konsep Zero-Indexed',
          body: 'Komputer selalu menghitung urutan elemen dalam List dimulai dari angka 0, bukan 1.',
          isCode: false,
        ),
      ],
      checkpoint: CheckpointModel(
        question: 'Pertanyaan Checkpoint:\nBerapakah indeks elemen pertama dari sebuah List di dalam pemrograman?',
        options: <String>['Indeks [1]', 'Indeks [0]', 'Indeks [-1]', 'Indeks [first]'],
        correctIndex: 1,
        explanation: 'Sistem komputer menggunakan konsep zero-indexed, di mana elemen pertama dalam memori array/list selalu dimulai dari indeks angka 0.',
      ),
      xp: 300,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Peta Petualangan Materi', style: TextStyle(color: Color(0xFF2D3142), fontWeight: FontWeight.bold)), backgroundColor: Colors.white, elevation: 0),
      body: ListView.builder(
        padding: const EdgeInsets.all(20.0),
        itemCount: stages.length,
        itemBuilder: (context, index) {
          final StageModel stage = stages[index];
          bool isUnlocked = index <= currentUnlocked;
          bool isCompleted = completedStages.contains(index);

          Color badgeColor = isCompleted ? Colors.green : (isUnlocked ? Colors.orange : Colors.grey);
          IconData statusIcon = isCompleted ? Icons.check_circle_rounded : (isUnlocked ? Icons.play_circle_fill_rounded : Icons.lock_outline_rounded);

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: isUnlocked ? Colors.orange : Colors.grey.shade200, width: isUnlocked ? 2 : 1)),
            child: ListTile(
              contentPadding: const EdgeInsets.all(16),
              leading: CircleAvatar(radius: 26, backgroundColor: badgeColor.withValues(alpha: 0.15), child: Icon(statusIcon, color: badgeColor, size: 28)),
              title: Text(stage.title, style: TextStyle(fontWeight: FontWeight.bold, color: isUnlocked ? const Color(0xFF2D3142) : Colors.grey)),
              subtitle: Text(stage.desc, style: TextStyle(fontSize: 12, color: isUnlocked ? Colors.grey.shade600 : Colors.grey.shade400)),
              trailing: isUnlocked ? const Icon(Icons.arrow_forward_ios_rounded, size: 18) : const Icon(Icons.lock),
              onTap: () {
                if (!isUnlocked) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Selesaikan babak sebelumnya terlebih dahulu!')));
                } else {
                  _showSingleBoxMaterialDialog(context, index, stage.title, stage.sections, stage.checkpoint, stage.xp);
                }
              },
            ),
          );
        },
      ),
    );
  }

  void _showSingleBoxMaterialDialog(
    BuildContext context,
    int index,
    String title,
    List<SectionModel> sections,
    CheckpointModel checkpoint,
    int xp,
  ) {
    int? selectedAnswer;
    bool isAnswerChecked = false;
    bool isAnswerCorrect = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              Icon(Icons.menu_book_rounded, color: Theme.of(context).primaryColor),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
            ],
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(sections.length, (i) {
                        final SectionModel sec = sections[i];

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sec.header,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF2D3142)),
                            ),
                            const SizedBox(height: 6),
                            if (sec.isCode)
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(14),
                                margin: const EdgeInsets.symmetric(vertical: 6),
                                decoration: BoxDecoration(color: const Color(0xFF1E1E2E), borderRadius: BorderRadius.circular(12)),
                                child: Text(
                                  sec.body,
                                  style: const TextStyle(fontSize: 13, height: 1.4, fontFamily: 'monospace', color: Color(0xFFA6ADC8)),
                                ),
                              )
                            else
                              Text(
                                sec.body,
                                style: const TextStyle(fontSize: 13, height: 1.5, color: Colors.black87),
                              ),
                            if (i < sections.length - 1) ...[
                              const SizedBox(height: 14),
                              Divider(color: Colors.grey.shade300, height: 1),
                              const SizedBox(height: 14),
                            ],
                          ],
                        );
                      }),
                    ),
                  ),
                  const SizedBox(height: 20),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.blue.shade200, width: 1.5),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.quiz_rounded, color: Colors.blue, size: 20),
                            const SizedBox(width: 8),
                            const Text('VERIFIKASI BACAAN MATERI', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.blue)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          checkpoint.question,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Color(0xFF2D3142)),
                        ),
                        const SizedBox(height: 10),
                        ...List.generate(checkpoint.options.length, (optIdx) {
                          return RadioListTile<int>(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(checkpoint.options[optIdx], style: const TextStyle(fontSize: 13)),
                            value: optIdx,
                            // ignore: deprecated_member_use
                            groupValue: selectedAnswer,
                            // ignore: deprecated_member_use
                            onChanged: (val) {
                              setDialogState(() {
                                selectedAnswer = val;
                              });
                            },
                          );
                        }),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              backgroundColor: Colors.white,
                              side: BorderSide(color: Colors.blue.shade400),
                            ),
                            onPressed: selectedAnswer == null
                                ? null
                                : () {
                                    setDialogState(() {
                                      isAnswerChecked = true;
                                      isAnswerCorrect = (selectedAnswer == checkpoint.correctIndex);
                                    });
                                  },
                            child: const Text('CEK JAWABAN CHECKPOINT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                          ),
                        ),
                        if (isAnswerChecked) ...[
                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              isAnswerCorrect ? 'BENAR! Tombol buka babak telah aktif.' : 'SALAH! Silakan baca kembali materi di atas.',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: isAnswerCorrect ? Colors.green : Colors.red),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: TextButton.icon(
                              icon: const Icon(Icons.menu_book, size: 16),
                              label: const Text('Lihat Penjelasan Materi'),
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) => DiscussionScreen(
                                      history: [
                                        QuizDiscussionItem(
                                          question: checkpoint.question,
                                          options: checkpoint.options,
                                          selectedIndex: selectedAnswer ?? 0,
                                          correctIndex: checkpoint.correctIndex,
                                          explanation: checkpoint.explanation,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal', style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isAnswerCorrect ? Theme.of(context).primaryColor : Colors.grey.shade400,
              ),
              onPressed: !isAnswerCorrect
                  ? null
                  : () async {
                      Navigator.pop(context);
                      final awarded = await widget.onStageCompleted(index, xp);
                      if (!mounted) return;
                      setState(() {
                        completedStages.add(index);
                        if (index == currentUnlocked && currentUnlocked < stages.length - 1) {
                          currentUnlocked = index + 1;
                        }
                      });
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(awarded
                              ? 'Babak selesai! +$xp XP berhasil disimpan.'
                              : 'Babak ini sudah pernah diselesaikan. XP tidak ditambahkan lagi.'),
                        ),
                      );
                    },
              child: const Text('PAHAM & BUKA BABAK BERIKUTNYA', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 6. QUIZ BATTLE SCREEN
// ---------------------------------------------------------------------------
class QuizBattleScreen extends StatefulWidget {
  const QuizBattleScreen({super.key});

  @override
  State<QuizBattleScreen> createState() => _QuizBattleScreenState();
}

class _QuizBattleScreenState extends State<QuizBattleScreen> {
  int _correctCount = 0;
  int _currentIndex = 0;
  int? _selectedOption;

  final List<QuizDiscussionItem> _quizHistory = <QuizDiscussionItem>[];

  final List<QuestionModel> _questions = <QuestionModel>[
    QuestionModel(
      question: 'Lengkapi sintaks deklarasi variabel teks berikut:\n\n____ nama = "NetBattle";',
      options: <String>['String', 'int', 'bool', 'double'],
      answer: 0,
      explanation: 'Tipe data String digunakan khusus untuk menyimpan nilai berupa teks atau kumpulan karakter di dalam tanda petik.',
    ),
    QuestionModel(
      question: 'Lengkapi perintah pengkondisian IF di bawah ini:\n\n____ (skor >= 80) {\n  print("Lulus");\n}',
      options: <String>['if', 'when', 'check', 'loop'],
      answer: 0,
      explanation: 'Kata kunci if digunakan untuk melakukan percabangan keputusan bersyarat di dalam struktur bahasa pemrograman Dart/Java.',
    ),
    QuestionModel(
      question: 'Kata kunci apa yang digunakan sebagai alternatif jika kondisi IF bernilai FALSE?',
      options: <String>['then', 'else', 'other', 'default'],
      answer: 1,
      explanation: 'Blok else dijalankan apabila kondisi pada pernyataan if utama bernilai false (tidak terpenuhi).',
    ),
    QuestionModel(
      question: 'Sintaks deklarasi variabel bilangan bulat berangka 25:\n\n____ umur = 25;',
      options: <String>['String', 'bool', 'int', 'double'],
      answer: 2,
      explanation: 'Tipe data int (integer) digunakan untuk mendeklarasikan variabel yang menyimpan angka bilangan bulat.',
    ),
    QuestionModel(
      question: 'Manakah operator yang digunakan untuk membandingkan dua nilai "SAMA DENGAN"?',
      options: <String>['=', '==', '!=', '=>'],
      answer: 1,
      explanation: 'Operator kesetaraan (==) membandingkan apakah dua buah nilai bernilai sama persis.',
    ),
    QuestionModel(
      question: 'Kata kunci yang digunakan untuk menghentikan perulangan (loop) secara paksa:',
      options: <String>['stop', 'exit', 'break', 'return'],
      answer: 2,
      explanation: 'Perintah break digunakan untuk menghentikan alur perulangan secara paksa.',
    ),
    QuestionModel(
      question: 'Tipe data yang hanya bernilai benar (true) atau salah (false) adalah:',
      options: <String>['int', 'bool', 'String', 'char'],
      answer: 1,
      explanation: 'Tipe data bool menampung nilai kebenaran logika boolean true atau false.',
    ),
    QuestionModel(
      question: 'Kata kunci yang digunakan untuk mendefinisikan sebuah fungsi tanpa mengembalikan nilai (return):',
      options: <String>['null', 'empty', 'void', 'static'],
      answer: 2,
      explanation: 'Void menyatakan bahwa fungsi mengeksekusi perintah tanpa memberikan nilai kembalian.',
    ),
    QuestionModel(
      question: 'Bagaimanakah cara mengambil jumlah elemen pada variabel List bernama angka?',
      options: <String>['angka.size', 'angka.length', 'angka.count', 'angka.total'],
      answer: 1,
      explanation: 'Properti .length digunakan pada tipe data List untuk mengetahui jumlah total elemen yang tersimpan.',
    ),
    QuestionModel(
      question: 'Simbol apa yang digunakan untuk menambahkan komentar satu baris pada kode Dart/Java?',
      options: <String>['//', '<!--', '#', '/*'],
      answer: 0,
      explanation: 'Garis miring ganda (//) berfungsi sebagai penanda komentar baris tunggal.',
    ),
  ];

  void _answer(int optionIndex) {
    final QuestionModel q = _questions[_currentIndex];
    
    setState(() {
      _selectedOption = optionIndex;
      bool isCorrect = optionIndex == q.answer;
      if (isCorrect) {
        _correctCount++;
      }

      _quizHistory.add(
        QuizDiscussionItem(
          question: q.question,
          options: q.options,
          selectedIndex: optionIndex,
          correctIndex: q.answer,
          explanation: q.explanation,
        ),
      );
    });

    Future.delayed(const Duration(seconds: 1), () {
      if (_currentIndex < _questions.length - 1) {
        setState(() {
          _currentIndex++;
          _selectedOption = null;
        });
      } else {
        _showFinalScoreDialog();
      }
    });
  }

  void _showFinalScoreDialog() {
    int finalScore = (_correctCount / _questions.length * 100).toInt();
    int xpGained = finalScore * 2;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('KUIS SOLO SELESAI', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.emoji_events_rounded, size: 70, color: Colors.amber),
            const SizedBox(height: 12),
            Text('$finalScore', style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor)),
            const Text('SKOR AKHIR KAMU', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black54)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: Colors.green.shade50, borderRadius: BorderRadius.circular(12)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.check_circle_rounded, color: Colors.green, size: 20),
                  const SizedBox(width: 8),
                  Text('Benar $_correctCount dari ${_questions.length} Soal (+$xpGained XP)', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: Colors.blue.shade800, side: BorderSide(color: Colors.blue.shade300), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              icon: const Icon(Icons.menu_book_rounded),
              label: const Text('LIHAT PEMBAHASAN JAWABAN'),
              onPressed: () {
                Navigator.push(context, MaterialPageRoute(builder: (context) => DiscussionScreen(history: _quizHistory)));
              },
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor),
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context, <String, int>{
                'xp': xpGained,
                'correct': _correctCount,
                'total': _questions.length,
              });
            },
            child: const Text('KLAIM XP & KEMBALI', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final QuestionModel q = _questions[_currentIndex];

    return Scaffold(
      appBar: AppBar(
        title: Text('Kuis Solo ${_currentIndex + 1}/${_questions.length}', style: const TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LinearProgressIndicator(
              value: (_currentIndex + 1) / _questions.length,
              color: Theme.of(context).primaryColor,
              backgroundColor: Colors.grey.shade200,
              minHeight: 8,
              borderRadius: BorderRadius.circular(10),
            ),
            const SizedBox(height: 24),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E1E2E),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(width: 10, height: 10, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Container(width: 10, height: 10, decoration: const BoxDecoration(color: Colors.amberAccent, shape: BoxShape.circle)),
                      const SizedBox(width: 6),
                      Container(width: 10, height: 10, decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    q.question,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Color(0xFFA6ADC8), fontFamily: 'monospace', height: 1.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: ListView.builder(
                itemCount: q.options.length,
                itemBuilder: (context, index) {
                  bool isSelected = _selectedOption == index;
                  bool isCorrect = index == q.answer;

                  Color btnBgColor = Colors.white;
                  Color borderColor = Colors.grey.shade200;

                  if (isSelected) {
                    btnBgColor = isCorrect ? Colors.green.shade50 : Colors.red.shade50;
                    borderColor = isCorrect ? Colors.green : Colors.red;
                  }

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color: btnBgColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor, width: 1.5),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                      title: Text(
                        q.options[index],
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isSelected ? (isCorrect ? Colors.green.shade800 : Colors.red.shade800) : const Color(0xFF2D3142)),
                      ),
                      trailing: isSelected ? Icon(isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded, color: isCorrect ? Colors.green : Colors.red) : null,
                      onTap: _selectedOption == null ? () => _answer(index) : null,
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 7. MULTIPLAYER ROOM CREATION & LOBBY SCREEN (FIREBASE REALTIME)
// ---------------------------------------------------------------------------
class CustomRoomScreen extends StatefulWidget {
  final String currentUserName;
  const CustomRoomScreen({super.key, required this.currentUserName});

  @override
  State<CustomRoomScreen> createState() => _CustomRoomScreenState();
}

class _CustomRoomScreenState extends State<CustomRoomScreen> {
  final TextEditingController _codeController = TextEditingController();
  bool _isBusy = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _myProfile() async {
    final user = FirebaseService.currentUser;
    if (user == null) throw StateError('Sesi login tidak ditemukan.');
    final profile = await FirebaseService.getUserProfile(user.uid);
    return profile;
  }

  Future<void> _createRoom() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final user = FirebaseService.currentUser;
      if (user == null) throw StateError('Silakan login terlebih dahulu.');
      final profile = await _myProfile();
      final code = await FirebaseService.createRoom(
        playerName: profile['displayName']?.toString() ?? widget.currentUserName,
        avatarPath: profile['avatarPath']?.toString() ?? 'assets/avatars/1.png',
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => RoomLobbyScreen(
            roomCode: code,
            playerName: profile['displayName']?.toString() ?? widget.currentUserName,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat room: $error')),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _joinRoom() async {
    if (_isBusy) return;
    final code = _codeController.text.trim().toUpperCase();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Masukkan kode room terlebih dahulu!')),
      );
      return;
    }

    setState(() => _isBusy = true);
    try {
      final profile = await _myProfile();
      await FirebaseService.joinRoom(
        roomCode: code,
        playerName: profile['displayName']?.toString() ?? widget.currentUserName,
        avatarPath: profile['avatarPath']?.toString() ?? 'assets/avatars/1.png',
      );
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => TugOfWarMultiplayerScreen(roomCode: code),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tidak dapat bergabung: $error')),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Battle Tarik Tambang 1v1',
          style: TextStyle(color: Color(0xFF2D3142), fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Theme.of(context).primaryColor,
                    Theme.of(context).primaryColor.withValues(alpha: 0.7),
                  ],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: const [
                  Icon(Icons.sports_kabaddi_rounded, size: 50, color: Colors.white),
                  SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Adu Tanding Real-Time',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Buat room dan undang temanmu atau masukkan kode room teman.',
                          style: TextStyle(fontSize: 12, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '1. Buat Ruang Pertandingan (Host)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Theme.of(context).primaryColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _isBusy ? null : _createRoom,
                      child: _isBusy
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : const Text(
                              'BUAT ROOM & DAPATKAN KODE',
                              style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '2. Gabung Room Teman (Guest)',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    maxLength: 8,
                    decoration: InputDecoration(
                      hintText: 'Masukkan Kode Room',
                      prefixIcon: const Icon(Icons.key_rounded),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: _isBusy ? null : _joinRoom,
                      child: const Text(
                        'GABUNG DAN BATTLE SEKARANG!',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class RoomLobbyScreen extends StatefulWidget {
  final String roomCode;
  final String playerName;

  const RoomLobbyScreen({
    super.key,
    required this.roomCode,
    required this.playerName,
  });

  @override
  State<RoomLobbyScreen> createState() => _RoomLobbyScreenState();
}

class _RoomLobbyScreenState extends State<RoomLobbyScreen> {
  bool _navigatedToGame = false;

  void _openGame() {
    if (_navigatedToGame || !mounted) return;
    _navigatedToGame = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (context) => TugOfWarMultiplayerScreen(roomCode: widget.roomCode),
        ),
      );
    });
  }

  Future<void> _cancelRoom() async {
    final uid = FirebaseService.currentUser?.uid;
    if (uid != null) {
      await FirebaseService.cancelWaitingRoom(widget.roomCode, uid);
    }
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: FirebaseService.roomStream(widget.roomCode),
      builder: (context, snapshot) {
        final room = snapshot.data;
        final status = room?['status']?.toString() ?? 'waiting';
        if (status == 'countdown' || status == 'playing') {
          _openGame();
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('Menunggu Pemain'),
            backgroundColor: Colors.white,
            foregroundColor: const Color(0xFF2D3142),
          ),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.sports_kabaddi_rounded, size: 56, color: Colors.deepPurple),
                        const SizedBox(height: 14),
                        const Text(
                          'Bagikan kode room ini',
                          style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        SelectableText(
                          widget.roomCode,
                          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold, letterSpacing: 5, color: Colors.deepPurple),
                        ),
                        const SizedBox(height: 12),
                        Text('Host: ${widget.playerName}'),
                        const SizedBox(height: 20),
                        if (snapshot.connectionState == ConnectionState.waiting)
                          const CircularProgressIndicator()
                        else if (status == 'waiting') ...[
                          const CircularProgressIndicator(),
                          const SizedBox(height: 12),
                          const Text('Menunggu pemain kedua bergabung...'),
                        ] else if (status == 'cancelled') ...[
                          const Text('Room telah dibatalkan.'),
                        ] else ...[
                          const Text('Pemain ditemukan. Menyiapkan pertandingan...'),
                        ],
                        const SizedBox(height: 20),
                        OutlinedButton(
                          onPressed: status == 'waiting' ? _cancelRoom : () => Navigator.pop(context),
                          child: Text(status == 'waiting' ? 'Batalkan Room' : 'Kembali'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// 8. TUG OF WAR MULTIPLAYER ENGINE (SHARED ROOM STATE)
// ---------------------------------------------------------------------------
class TugOfWarMultiplayerScreen extends StatefulWidget {
  final String roomCode;

  const TugOfWarMultiplayerScreen({
    super.key,
    required this.roomCode,
  });

  @override
  State<TugOfWarMultiplayerScreen> createState() => _TugOfWarMultiplayerScreenState();
}

class _TugOfWarMultiplayerScreenState extends State<TugOfWarMultiplayerScreen> {
  static const int _questionDurationMs = 10000;

  final List<QuestionModel> _questions = <QuestionModel>[
    QuestionModel(
      question: 'Lengkapi sintaks deklarasi variabel teks di Dart/Java:\n\n____ namaSiswa = "Satria";',
      options: <String>['String', 'int', 'bool', 'double'],
      answer: 0,
      explanation: '',
    ),
    QuestionModel(
      question: 'Lengkapi struktur pengkondisian IF berikut:\n\n____ (skor >= 70) {\n  print("Lulus");\n}',
      options: <String>['if', 'while', 'for', 'switch'],
      answer: 0,
      explanation: '',
    ),
    QuestionModel(
      question: 'Operator logika mana yang digunakan untuk menyatakan "TIDAK SAMA DENGAN"?\n\nif (a ____ b)',
      options: <String>['==', '!=', '>=', '<='],
      answer: 1,
      explanation: '',
    ),
    QuestionModel(
      question: 'Kata kunci yang digunakan untuk menjalankan perulangan berdasarkan jumlah hitungan tertentu:\n\n____ (int i = 0; i < 5; i++)',
      options: <String>['while', 'if', 'for', 'do'],
      answer: 2,
      explanation: '',
    ),
    QuestionModel(
      question: 'Lengkapi sintaks variabel bernilai boolean (benar/salah) berikut:\n\n____ isLulus = true;',
      options: <String>['int', 'bool', 'String', 'var'],
      answer: 1,
      explanation: '',
    ),
    QuestionModel(
      question: 'Sintaks alternatif dalam IF yang dieksekusi ketika kondisi bernilai FALSE:\n\nif (x > 0) {\n  ...\n} ____ {\n  ...\n}',
      options: <String>['then', 'or', 'else', 'case'],
      answer: 2,
      explanation: '',
    ),
    QuestionModel(
      question: 'Bagaimana cara menambahkan nilai 1 secara langsung pada variabel x dalam perulangan?',
      options: <String>['x++', 'x--', 'x==1', 'x+1'],
      answer: 0,
      explanation: '',
    ),
    QuestionModel(
      question: 'Tipe data manakah yang cocok untuk menyimpan nilai desimal seperti 3.14?',
      options: <String>['int', 'String', 'double', 'bool'],
      answer: 2,
      explanation: '',
    ),
    QuestionModel(
      question: 'Kata kunci yang digunakan dalam fungsi untuk mengembalikan nilai hasil perhitungan:\n\nint tambah(int a, int b) {\n  ____ a + b;\n}',
      options: <String>['print', 'return', 'break', 'void'],
      answer: 1,
      explanation: '',
    ),
    QuestionModel(
      question: 'Bagaimana cara mengambil elemen pertama dalam sebuah Array/List bernama angka?',
      options: <String>['angka[1]', 'angka[0]', 'angka.first()', 'angka[first]'],
      answer: 1,
      explanation: '',
    ),
  ];

  StreamSubscription<Map<String, dynamic>?>? _roomSubscription;
  Timer? _ticker;
  Map<String, dynamic>? _room;
  int _serverOffsetMs = 0;
  bool _processingRoom = false;
  bool _awardStarted = false;
  int _matchXp = 0;
  int? _lastResolvedAttempt;
  // AUDIO COUNTDOWN TARIK TAMBANG
final AudioPlayer _countdownVoicePlayer = AudioPlayer();
final AudioPlayer _countdownMusicPlayer = AudioPlayer();
final AudioPlayer _battleStartPlayer = AudioPlayer();

int? _lastCountdownSound;

bool _countdownMusicStarted = false;
bool _battleStartSoundPlayed = false;

  String get _uid => FirebaseService.currentUser?.uid ?? '';

  @override
  void initState() {
    super.initState();
    _roomSubscription = FirebaseService.roomStream(widget.roomCode).listen((room) {
      if (!mounted) return;

      setState(() => _room = room);

     _syncCountdownAudio(room);
     _processRoom(room);
    });
    _initializeClock();

    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;

    _syncCountdownAudio(_room);

      setState(() {});
     _processRoom(_room);
    });
  }

  Future<void> _initializeClock() async {
    final offset = await FirebaseService.serverTimeOffsetMs();
    if (!mounted) return;
    _serverOffsetMs = offset;
    _processRoom(_room);
  }

  int get _serverNow =>
      FirebaseService.serverNowMs(_serverOffsetMs);

  Map<String, dynamic> _map(Object? value) {
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  bool _hasAnswer(Map<String, dynamic> room, int questionIndex, String uid) {
    final answers = _map(room['answers']);
    final round = _map(answers[questionIndex.toString()]);
    return round.containsKey(uid);
  }

  Future<void> _processRoom(Map<String, dynamic>? room) async {
    if (room == null || _processingRoom || !mounted) return;
    _processingRoom = true;
    try {
      final status = room['status']?.toString() ?? '';
      if (status == 'countdown' && _serverNow >= ((room['startAt'] as num?)?.toInt() ?? 0)) {
        await FirebaseService.tryStartGame(
          widget.roomCode,
          serverNow: _serverNow,
          questionDurationMs: _questionDurationMs,
        );
      } else if (status == 'playing') {
        final questionIndex = (room['currentQuestionIndex'] as num?)?.toInt() ?? 0;
        final hostUid = room['hostUid']?.toString() ?? '';
        final guestUid = room['guestUid']?.toString() ?? '';
        final bothAnswered = _hasAnswer(room, questionIndex, hostUid) &&
            _hasAnswer(room, questionIndex, guestUid);
        final deadline = (room['questionDeadline'] as num?)?.toInt() ?? 0;
        final expired = _serverNow >= deadline;

        if ((bothAnswered || expired) && _lastResolvedAttempt != questionIndex) {
          _lastResolvedAttempt = questionIndex;
          try {
            await FirebaseService.resolveRound(
              roomCode: widget.roomCode,
              correctAnswers: _questions.map((question) => question.answer).toList(),
              serverNow: _serverNow,
              questionDurationMs: _questionDurationMs,
            );
          } catch (_) {
            // Izinkan ticker mencoba lagi jika sinkronisasi gagal sementara.
            _lastResolvedAttempt = null;
            rethrow;
          }
        }
      } else if (status == 'finished' && !_awardStarted) {
        final winnerUid = room['winnerUid']?.toString() ?? '';
        final isDraw = winnerUid.isEmpty;
        final isWinner = !isDraw && winnerUid == _uid;
        final reward = await FirebaseService.awardMatchXp(
          uid: _uid,
          roomCode: widget.roomCode,
          isWinner: isWinner,
          isDraw: isDraw,
        );
        _awardStarted = true;
        if (mounted) setState(() => _matchXp = reward);
      }
    } catch (error) {
      debugPrint('Multiplayer sync error: $error');
    } finally {
      _processingRoom = false;
    }
  }

  int _remainingSeconds(Map<String, dynamic> room, String field) {
    final deadline = (room[field] as num?)?.toInt() ?? 0;
    if (deadline <= 0) return 0;
    return ((deadline - _serverNow) / 1000).ceil().clamp(0, 99).toInt();
  }

// SINKRONISASI AUDIO COUNTDOWN
void _syncCountdownAudio(Map<String, dynamic>? room) {
  if (room == null) return;

  final status = room['status']?.toString() ?? '';

  if (status == 'countdown') {
    if (!_countdownMusicStarted) {
      _countdownMusicStarted = true;
      _startCountdownMusic();
    }

    final second = _remainingSeconds(room, 'startAt');

    if (second >= 1 &&
        second <= 3 &&
        second != _lastCountdownSound) {
      _lastCountdownSound = second;
      _playCountdownVoice(second);
    }
  } else if (status == 'playing') {
    if (!_battleStartSoundPlayed) {
      _battleStartSoundPlayed = true;
      _playBattleStartSound();
    }
  } else {
    _stopCountdownMusic();
  }
}

// BACKSOUND COUNTDOWN
Future<void> _startCountdownMusic() async {
  try {
    await _countdownMusicPlayer.setReleaseMode(ReleaseMode.loop);
    await _countdownMusicPlayer.setVolume(0.20);

    await _countdownMusicPlayer.play(
      AssetSource('sounds/countdown_bg.wav'),
    );
  } catch (error) {
    debugPrint('Countdown music error: $error');
  }
}

// SUARA TIGA, DUA, SATU
Future<void> _playCountdownVoice(int second) async {
  try {
    await _countdownVoicePlayer.stop();

    await _countdownVoicePlayer.play(
      AssetSource('sounds/countdown_$second.wav'),
    );
  } catch (error) {
    debugPrint('Countdown voice error: $error');
  }
}

// SUARA MULAI
Future<void> _playBattleStartSound() async {
  await _stopCountdownMusic();

  try {
    await _battleStartPlayer.play(
      AssetSource('sounds/battle_start.wav'),
    );
  } catch (error) {
    debugPrint('Battle start sound error: $error');
  }
}

// HENTIKAN BACKSOUND
Future<void> _stopCountdownMusic() async {
  if (!_countdownMusicStarted) return;

  _countdownMusicStarted = false;

  try {
    await _countdownMusicPlayer.stop();
  } catch (error) {
    debugPrint('Stop music error: $error');
  }
}

  Future<void> _answer(int optionIndex) async {
    final room = _room;
    if (room == null) return;
    final questionIndex = (room['currentQuestionIndex'] as num?)?.toInt() ?? 0;
    if (_hasAnswer(room, questionIndex, _uid)) return;

    final submitted = await FirebaseService.submitAnswer(
      roomCode: widget.roomCode,
      uid: _uid,
      questionIndex: questionIndex,
      selectedIndex: optionIndex,
      serverNow: _serverNow,
    );
    if (!submitted && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Jawaban tidak terkirim. Ronde mungkin sudah berganti.')),
      );
    }
    _processRoom(_room);
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _roomSubscription?.cancel();
    if (_uid.isNotEmpty) {
      FirebaseService.setPlayerOffline(widget.roomCode, _uid);
    }
    unawaited(_countdownVoicePlayer.dispose());
    unawaited(_countdownMusicPlayer.dispose());
    unawaited(_battleStartPlayer.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    if (room == null) {
      return Scaffold(
        appBar: AppBar(title: Text('Room ${widget.roomCode}')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final status = room['status']?.toString() ?? '';
    final hostUid = room['hostUid']?.toString() ?? '';
    final guestUid = room['guestUid']?.toString() ?? '';
    final isHost = _uid == hostUid;
    final ownName = isHost
        ? room['hostName']?.toString() ?? 'Pemain 1'
        : room['guestName']?.toString() ?? 'Pemain 2';
    final opponentName = isHost
        ? room['guestName']?.toString() ?? 'Pemain 2'
        : room['hostName']?.toString() ?? 'Pemain 1';

    if (status == 'countdown') {
      final countdown = _remainingSeconds(room, 'startAt');
      return Scaffold(
        backgroundColor: Theme.of(context).primaryColor,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'PERSIAPAN BATTLE!',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 2),
              ),
              const SizedBox(height: 20),
              CircleAvatar(
                radius: 50,
                backgroundColor: Colors.amberAccent,
                child: Text(
                  '$countdown',
                  style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                ),
              ),
              const SizedBox(height: 20),
              Text('Room: ${widget.roomCode}', style: const TextStyle(color: Colors.white70)),
              Text('$ownName  vs  $opponentName', style: const TextStyle(color: Colors.white)),
            ],
          ),
        ),
      );
    }

    if (status == 'finished') {
      final winnerUid = room['winnerUid']?.toString() ?? '';
      final isDraw = winnerUid.isEmpty;
      final isWinner = !isDraw && winnerUid == _uid;
      final title = isDraw
          ? 'PERTANDINGAN SERI'
          : isWinner
              ? 'VICTORY! KAMU MENANG!'
              : 'DEFEAT! LAWAN MENANG!';
      final description = isDraw
          ? 'Kedua pemain memperoleh hasil yang sama. Bonus XP: +100.'
          : isWinner
              ? 'Luar biasa! Kamu berhasil mengalahkan $opponentName. Bonus XP: +200.'
              : '$opponentName memenangkan pertandingan kali ini. Bonus XP: +50.';
      return Scaffold(
        appBar: AppBar(
          title: Text('Hasil Room ${widget.roomCode}'),
          automaticallyImplyLeading: false,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isDraw ? Icons.handshake_rounded : Icons.emoji_events_rounded,
                  size: 76,
                  color: isWinner || isDraw ? Colors.amber : Colors.redAccent,
                ),
                const SizedBox(height: 14),
                Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                Text(description, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Text(
                  _matchXp > 0 ? 'XP tersimpan: +$_matchXp' : 'Menyimpan XP pertandingan...',
                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('KEMBALI KE HUB'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (status != 'playing') {
      return Scaffold(
        appBar: AppBar(title: Text('Room ${widget.roomCode}')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.info_outline, size: 48),
                const SizedBox(height: 12),
                Text(
                  status == 'cancelled'
                      ? 'Room telah dibatalkan oleh host.'
                      : 'Room tidak tersedia atau pertandingan belum siap.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('KEMBALI'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final questionIndex = (room['currentQuestionIndex'] as num?)?.toInt() ?? 0;
    if (questionIndex < 0 || questionIndex >= _questions.length) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final question = _questions[questionIndex];
    final answers = _map(room['answers']);
    final roundAnswers = _map(answers[questionIndex.toString()]);
    final ownAnswerEntry = _map(roundAnswers[_uid]);
    final hasAnswered = roundAnswers.containsKey(_uid);
    final selectedOption = hasAnswered
        ? (ownAnswerEntry['selectedIndex'] as num?)?.toInt()
        : null;
    final ropePosition = (room['ropePosition'] as num?)?.toDouble() ?? 0.5;
    final strength = isHost
        ? ((1 - ropePosition) * 100).round()
        : (ropePosition * 100).round();
    final timerSeconds = _remainingSeconds(room, 'questionDeadline');
    final hostAnswered = roundAnswers.containsKey(hostUid);
    final guestAnswered = roundAnswers.containsKey(guestUid);

    return Scaffold(
      appBar: AppBar(
        title: Text('Arena Room: ${widget.roomCode}', style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF2D3142))),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                const Icon(Icons.timer, color: Colors.red, size: 18),
                const SizedBox(width: 4),
                Text('$timerSeconds s', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.amber.shade50,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Row(
                        children: [
                          const CircleAvatar(backgroundColor: Colors.blue, radius: 14, child: Icon(Icons.face, size: 16, color: Colors.white)),
                          const SizedBox(width: 6),
                          Flexible(child: Text(room['hostName']?.toString() ?? 'Pemain 1', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue))),
                          if (hostAnswered) const Icon(Icons.check_circle, color: Colors.green, size: 16),
                        ],
                      ),
                    ),
                    const Text('VS', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    Flexible(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (guestAnswered) const Icon(Icons.check_circle, color: Colors.green, size: 16),
                          Flexible(child: Text(room['guestName']?.toString() ?? 'Pemain 2', overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red))),
                          const SizedBox(width: 6),
                          const CircleAvatar(backgroundColor: Colors.red, radius: 14, child: Icon(Icons.person, size: 16, color: Colors.white)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(height: 10, width: double.infinity, decoration: BoxDecoration(color: Colors.brown.shade300, borderRadius: BorderRadius.circular(5))),
                    Container(height: 24, width: 3, color: Colors.redAccent),
                    AnimatedAlign(
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                      alignment: Alignment((ropePosition * 2) - 1, 0),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                        child: const Icon(Icons.sports_score, size: 18, color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Kekuatan Tarikan Kamu: $strength%',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black54),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Soal ${questionIndex + 1} dari ${_questions.length}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E1E2E),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.1), blurRadius: 10, offset: const Offset(0, 4))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(width: 10, height: 10, decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Container(width: 10, height: 10, decoration: const BoxDecoration(color: Colors.amberAccent, shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Container(width: 10, height: 10, decoration: const BoxDecoration(color: Colors.greenAccent, shape: BoxShape.circle)),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          question.question,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Color(0xFFA6ADC8), fontFamily: 'monospace', height: 1.5),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (hasAnswered)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(12)),
                      child: Text(
                        selectedOption == -1
                            ? 'Waktu habis. Menunggu hasil ronde...'
                            : 'Jawaban terkirim. Menunggu ${opponentName} menjawab...',
                        style: TextStyle(color: Colors.blue.shade900, fontWeight: FontWeight.w600),
                      ),
                    ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: question.options.length,
                      itemBuilder: (context, index) {
                        final isSelected = selectedOption == index;
                        final isCorrect = index == question.answer;
                        Color buttonColor = Colors.white;
                        Color borderColor = Colors.grey.shade200;
                        if (hasAnswered && isSelected) {
                          buttonColor = isCorrect ? Colors.green.shade50 : Colors.red.shade50;
                          borderColor = isCorrect ? Colors.green : Colors.red;
                        }

                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            color: buttonColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor, width: 1.5),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                            title: Text(question.options[index], style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                            trailing: isSelected
                                ? Icon(isCorrect ? Icons.check_circle : Icons.cancel, color: isCorrect ? Colors.green : Colors.red)
                                : null,
                            onTap: hasAnswered ? null : () => _answer(index),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 9. MODEL & HALAMAN PEMBAHASAN JAWABAN
// ---------------------------------------------------------------------------
class QuizDiscussionItem {
  final String question;
  final List<String> options;
  final int selectedIndex;
  final int correctIndex;
  final String explanation;

  QuizDiscussionItem({
    required this.question,
    required this.options,
    required this.selectedIndex,
    required this.correctIndex,
    required this.explanation,
  });

  bool get isCorrect => selectedIndex == correctIndex;
}

class DiscussionScreen extends StatelessWidget {
  final List<QuizDiscussionItem> history;

  const DiscussionScreen({super.key, required this.history});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembahasan Jawaban', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF2D3142),
        elevation: 0,
      ),
      body: history.isEmpty
          ? const Center(child: Text('Belum ada riwayat pembahasan.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: history.length,
              itemBuilder: (context, index) {
                final item = history[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 2,
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: item.isCorrect ? Colors.green.shade100 : Colors.red.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Soal ${index + 1} • ${item.isCorrect ? 'BENAR' : 'SALAH'}',
                                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: item.isCorrect ? Colors.green.shade900 : Colors.red.shade900),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(item.question, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF2D3142))),
                        const SizedBox(height: 12),
                        Column(
                          children: List.generate(item.options.length, (optIdx) {
                            bool isUserChoice = optIdx == item.selectedIndex;
                            bool isCorrectChoice = optIdx == item.correctIndex;

                            Color tileBg = Colors.grey.shade100;
                            Color borderColor = Colors.transparent;

                            if (isCorrectChoice) {
                              tileBg = Colors.green.shade50;
                              borderColor = Colors.green;
                            } else if (isUserChoice && !item.isCorrect) {
                              tileBg = Colors.red.shade50;
                              borderColor = Colors.red;
                            }

                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: tileBg,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: borderColor, width: 1.5),
                              ),
                              child: Row(
                                children: [
                                  Expanded(child: Text(item.options[optIdx], style: TextStyle(fontSize: 13, fontWeight: isUserChoice || isCorrectChoice ? FontWeight.bold : FontWeight.normal))),
                                  if (isCorrectChoice)
                                    const Icon(Icons.check_circle, color: Colors.green, size: 20)
                                  else if (isUserChoice && !item.isCorrect)
                                    const Icon(Icons.cancel, color: Colors.red, size: 20),
                                ],
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.lightbulb_outline, color: Colors.blue.shade800, size: 20),
                              const SizedBox(width: 8),
                              Expanded(child: Text('Pembahasan:\n${item.explanation}', style: TextStyle(fontSize: 12, color: Colors.blue.shade900))),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _ProgressMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ProgressMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          const SizedBox(height: 4),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Colors.grey)),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 10. HALAMAN PROFIL PENGGUNA
// ---------------------------------------------------------------------------
class ProfileScreen extends StatefulWidget {
  final String currentEmail;
  final String currentName;
  final int userXP;
  final int level;
  final Color themeColor;
  final String? currentAvatarPath;
  final int unlockedStageIndex;
  final int completedStageCount;
  final int quizCount;
  final Function(String newName) onProfileUpdated;

  const ProfileScreen({
    super.key,
    required this.currentEmail,
    required this.currentName,
    required this.userXP,
    required this.level,
    required this.themeColor,
    this.currentAvatarPath,
    required this.unlockedStageIndex,
    required this.completedStageCount,
    required this.quizCount,
    required this.onProfileUpdated,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late TextEditingController _nameController;
  late TextEditingController _passwordController;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.currentName);
    _passwordController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _saveProfileChanges() async {
    final newName = _nameController.text.trim();
    final newPassword = _passwordController.text;
    final user = FirebaseService.currentUser;

    if (newName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama tidak boleh kosong!')),
      );
      return;
    }
    if (user == null) return;

    try {
      await FirebaseService.updateProfile(user.uid, {'displayName': newName});
      await user.updateDisplayName(newName);

      if (newPassword.isNotEmpty) {
        try {
          await user.updatePassword(newPassword);
        } on FirebaseAuthException catch (error) {
          if (!mounted) return;
          if (error.code == 'requires-recent-login') {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Nama berhasil disimpan. Untuk mengganti password, login ulang lalu coba kembali.'),
              ),
            );
            widget.onProfileUpdated(newName);
            setState(() => _isEditing = false);
            return;
          }
          rethrow;
        }
      }

      widget.onProfileUpdated(newName);
      if (!mounted) return;
      setState(() {
        _isEditing = false;
        _passwordController.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil berhasil diperbarui!'), backgroundColor: Colors.green),
      );
    } on FirebaseAuthException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message ?? 'Gagal memperbarui akun.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyimpan profil: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isGuest =
        FirebaseService.currentUser?.isAnonymous ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Pengguna', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF2D3142),
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(_isEditing ? Icons.cancel : Icons.edit_note, color: widget.themeColor, size: 28),
            onPressed: () => setState(() => _isEditing = !_isEditing),
          )
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            CircleAvatar(
              radius: 50,
              backgroundColor: widget.themeColor.withValues(alpha: 0.15),
              child: widget.currentAvatarPath != null && widget.currentAvatarPath!.isNotEmpty
                  ? ClipOval(child: Image.asset(widget.currentAvatarPath!, width: 96, height: 96, fit: BoxFit.contain))
                  : Icon(Icons.person_rounded, size: 60, color: widget.themeColor),
            ),
            const SizedBox(height: 16),
            Text(_nameController.text, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF2D3142))),
            const SizedBox(height: 4),
           Text(
            widget.currentEmail.isNotEmpty
                ? widget.currentEmail
                : 'Akun Tamu • Belum terhubung dengan email',
            style: const TextStyle(
              fontSize: 13,
              color: Colors.black54,
            ),
          ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  Column(
                    children: [
                      const Text('LEVEL', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                      const SizedBox(height: 4),
                      Text('Lv. ${widget.level}', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: widget.themeColor)),
                    ],
                  ),
                  Container(width: 1, height: 35, color: Colors.grey.shade300),
                  Column(
                    children: [
                      const Text('TOTAL XP', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey)),
                      const SizedBox(height: 4),
                      Text('${widget.userXP} XP', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.amber)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Progres Pembelajaran', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _ProgressMetric(label: 'BABAK SELESAI', value: '${widget.completedStageCount}/8', color: Colors.green),
                      _ProgressMetric(label: 'BABAK TERBUKA', value: '${(widget.unlockedStageIndex + 1).clamp(1, 8)}/8', color: widget.themeColor),
                      _ProgressMetric(label: 'KUIS SELESAI', value: '${widget.quizCount}', color: Colors.orange),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.grey.shade200)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Detail Informasi Akun', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _nameController,
                    enabled: _isEditing,
                    decoration: InputDecoration(labelText: 'Nama Lengkap', prefixIcon: const Icon(Icons.person_outline), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                  ),
                  const SizedBox(height: 16),

                  if (_isEditing && !isGuest)
                    TextField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: 'Password Baru (Opsional)',
                        hintText: 'Kosongkan jika tidak ingin mengubah password',
                        helperText: 'Password dikelola oleh Firebase Authentication, bukan disimpan di profil.',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  if (_isEditing) ...[
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(backgroundColor: widget.themeColor, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                        icon: const Icon(Icons.save_rounded, color: Colors.white),
                        label: const Text('SIMPAN PERUBAHAN', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                        onPressed: _saveProfileChanges,
                      ),
                    ),
                  ],
                ],
              ),
            ),

if (isGuest) ...[
  const SizedBox(height: 28),

  SizedBox(
    width: double.infinity,
    height: 50,
    child: ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: widget.themeColor,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      icon: const Icon(Icons.cloud_upload_rounded),
      label: const Text(
        'SIMPAN PROGRES DENGAN EMAIL',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const AuthLoginScreen(
              initialSignUp: true,
            ),
          ),
        );
      },
    ),
  ),
] else ...[
  const SizedBox(height: 28),

  SizedBox(
    width: double.infinity,
    height: 48,
    child: OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.red,
        side: const BorderSide(color: Colors.redAccent),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      icon: const Icon(Icons.logout_rounded),
      label: const Text(
        'KELUAR / LOGOUT AKUN',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      onPressed: () async {
        try {
          await FirebaseService.auth.signOut();

          if (!context.mounted) return;

          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (_) => const AuthGate(),
            ),
            (route) => false,
          );
        } catch (error) {
          if (!context.mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Gagal logout: $error'),
            ),
          );
        }
      },
    ),
  ),
],

          ],
        ),
      ),
    );
  }
}