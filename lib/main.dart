import 'package:flutter/material.dart';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

// --- UTILITY UNTUK FORMAT TANGGAL MANUAL ---

String _getMonthName(int month) {
  const names = [
    '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];
  return names[month];
}

String _formatDate(DateTime date) {
  final day = date.day.toString().padLeft(2, '0');
  final monthName = _getMonthName(date.month);
  final year = date.year;
  return '$day $monthName $year';
}

String _formatDateTime(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year;
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year Pukul $hour:$minute';
}

String _generateRedemptionCode() {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  final random = Random();
  // FIX: Menggunakan .join() untuk mengubah List<String> menjadi String
  // FIX: Menggunakan chars.length untuk memastikan semua karakter dipilih secara acak
  return List.generate(8, (index) => chars[random.nextInt(chars.length)]).join();
}

// --- ENUMS, EXTENSIONS & DATA HARGA KOIN PER KG ---

enum WasteType { plastic, paper, metal, glass }
enum WasteCondition {wet,dry}

extension WasteConditionExtension on WasteCondition {
  String get label => this == WasteCondition.wet ? 'Sampah Basah' : 'Sampah Kering';
}

extension WasteTypeExtension on WasteType {
  String get typeName {
    switch (this) {
      case WasteType.plastic: return 'Plastik';
      case WasteType.paper: return 'Kertas';
      case WasteType.metal: return 'Logam';
      case WasteType.glass: return 'Kaca';
    }
  }
  
  IconData get icon {
    switch (this) {
      case WasteType.plastic: return Icons.local_drink;
      case WasteType.paper: return Icons.menu_book;
      case WasteType.metal: return Icons.engineering;
      case WasteType.glass: return Icons.wine_bar;
    }
  }
}

const Map<WasteType, int> _coinPricePerKg = {
  WasteType.plastic: 120,
  WasteType.paper: 80,
  WasteType.metal: 150,
  WasteType.glass: 90,
};

// --- MODELS & MOCK PERSISTENCE SERVICE ---
class UserProfile {
  String email;
  String phone;
  String fullName;
  String address;
  String password;
  int coinBalance;

  UserProfile({
    required this.email,
    required this.phone,
    required this.fullName,
    required this.address,
    required this.password,
    required this.coinBalance,
  });

  Map<String, dynamic> toJson() => {
    'email': email,
    'phone': phone,
    'fullName': fullName,
    'address': address,
    'password': password,
    'coinBalance': coinBalance,
  };

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    email: json['email'],
    phone: json['phone'],
    fullName: json['fullName'],
    address: json['address'],
    password: json['password'],
    coinBalance: json['coinBalance'],
  );
}

class WasteEntry {
  final String id;
  final WasteType type;
  final WasteCondition condition;
  final double weight;
  final int coinsEarned; 
  final DateTime date; 
  final bool isCompleted; 
  
  final String? fullName; 
  final String? pickupAddress; 
  final DateTime? pickupDate; 
  final String? notes; 

  WasteEntry({
    required this.id,
    required this.type,
    required this.weight,
    required this.coinsEarned,
    required this.date,
    required this.condition,
    this.isCompleted = false, 
    this.fullName,
    this.pickupAddress,
    this.pickupDate,
    this.notes,
  });
  
  WasteEntry copyWith({
    bool? isCompleted,
  }) {
    return WasteEntry(
      id: id,
      type: type,
      weight: weight,
      coinsEarned: coinsEarned,
      date: date,
      condition: condition,
      isCompleted: isCompleted ?? this.isCompleted,
      fullName: fullName,
      pickupAddress: pickupAddress,
      pickupDate: pickupDate,
      notes: notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.toString().split('.').last,
        'weight': weight,
        'coinsEarned': coinsEarned,
        'date': date.toIso8601String(),
        'condition': condition.toString().split('.').last,
        'isCompleted': isCompleted, 
        'fullName': fullName,
        'pickupAddress': pickupAddress,
        'pickupDate': pickupDate?.toIso8601String(),
        'notes': notes,
      };

  factory WasteEntry.fromJson(Map<String, dynamic> json) {
    return WasteEntry(
      id: json['id'],
      type: WasteType.values.firstWhere((e) => e.toString().split('.').last == json['type']),
      weight: (json['weight'] as num).toDouble(),
      coinsEarned: json['coinsEarned'],
      date: DateTime.parse(json['date']),
      condition: WasteCondition.values.firstWhere(
      (e) => e.toString().split('.').last == (json['condition'] ?? 'dry'),
    ),
      isCompleted: json['isCompleted'] as bool? ?? false, 
      fullName: json['fullName'] as String?,
      pickupAddress: json['pickupAddress'] as String?,
      pickupDate: json['pickupDate'] != null ? DateTime.parse(json['pickupDate']) : null,
      notes: json['notes'] as String?,
    );
  }
}

class Voucher {
  final String id;
  final String rewardName;
  final int cost;
  final DateTime dateRedeemed;
  final DateTime expiryDate; 
  final String redemptionCode;

  Voucher({
    required this.id,
    required this.rewardName,
    required this.cost,
    required this.dateRedeemed,
    required this.expiryDate, 
    required this.redemptionCode,
  });

  bool get isExpired => expiryDate.isBefore(DateTime.now());

  Map<String, dynamic> toJson() => {
        'id': id,
        'rewardName': rewardName,
        'cost': cost,
        'dateRedeemed': dateRedeemed.toIso8601String(),
        'expiryDate': expiryDate.toIso8601String(), 
        'redemptionCode': redemptionCode,
      };

  factory Voucher.fromJson(Map<String, dynamic> json) => Voucher(
        id: json['id'],
        rewardName: json['rewardName'],
        cost: json['cost'],
        dateRedeemed: DateTime.parse(json['dateRedeemed']),
        expiryDate: DateTime.parse(json['expiryDate']), 
        redemptionCode: json['redemptionCode'],
      );
}

class LocalPersistenceService {
  static const _key = 'DAURUANG_DATA';

  Future<Map<String, dynamic>> loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_key);

    if (jsonString == null) {
      return {
        'allUsers': {},
        'history': {},
        'vouchers': {},
        'currentUserId': null,
      };
    }

    return jsonDecode(jsonString);
  }

  Future<void> saveData(Map<String, dynamic> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(data));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}


// --- LOGO URL ---
// Placeholder URL untuk logo Bank Sampah
const String _logoUrl = "https://placehold.co/100x100/1B5E20/ffffff?text=BS+LOGO"; 

// --- MAIN APP WIDGET ---
class DaurUangApp extends StatelessWidget {
  const DaurUangApp({super.key});

  // Skema Warna Kustom
  static const Color primaryColor = Color(0xFF1B5E20); // Hijau Tua (Dark Mint/Emerald)
  static const Color accentColor = Color(0xFFFFC107); // Kuning Emas
  static const Color backgroundColor = Color(0xFFF0F4F8); // Abu-abu Terang/Biru Muda

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aplikasi DaurUang',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          primary: primaryColor,
          secondary: accentColor,
          surface: Colors.white,
          background: backgroundColor,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: backgroundColor,
        appBarTheme: const AppBarTheme(
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
        ),
        // FIX ERROR TIPE DATA: Menggunakan CardThemeData (seperti yang diharapkan oleh ThemeData)
        cardTheme: CardThemeData(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16.0),
            topRight: Radius.circular(16.0),
            bottomLeft: Radius.circular(16.0),
            bottomRight: Radius.circular(16.0),
          )),
          elevation: 4,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: primaryColor, width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 12.0),
        ),
      ),
      home: const AppFlowManager(),
    );
  }
}

// --- STATE MANAGEMENT & APP FLOW ---
class AppFlowManager extends StatefulWidget {
  const AppFlowManager({super.key});

  @override
  State<AppFlowManager> createState() => _AppFlowManagerState();
}

class _AppFlowManagerState extends State<AppFlowManager> {
  final LocalPersistenceService _persistenceService = LocalPersistenceService();
  bool _isDataLoaded = false;
  bool _isLoadingData = false;

  Map<String, UserProfile> _allUsers = {};
  Map<String, List<WasteEntry>> _allHistory = {};
  Map<String, List<Voucher>> _allVouchers = {}; 
  String? _currentUserId; 

  @override
  void initState() {
    super.initState();
    _loadPersistentData();
  }

  Future<void> _loadPersistentData() async {
    setState(() {
      _isLoadingData = true;
    });

    await Future.delayed(const Duration(seconds: 3));

    final storedData = await _persistenceService.loadData();
    
    final Map<String, dynamic> usersJson = (storedData['allUsers'] as Map? ?? {}).cast<String, dynamic>();
    final Map<String, dynamic> historyJson = (storedData['history'] as Map? ?? {}).cast<String, dynamic>();
    final Map<String, dynamic> vouchersJson = (storedData['vouchers'] as Map? ?? {}).cast<String, dynamic>();

    Map<String, UserProfile> loadedUsers = usersJson.map((k, v) => MapEntry(k, UserProfile.fromJson(v as Map<String, dynamic>)));
    Map<String, List<WasteEntry>> loadedHistory = historyJson.map((k, v) {
      final List<dynamic> entriesJson = v as List<dynamic>;
      return MapEntry(k, entriesJson.map((e) => WasteEntry.fromJson(e as Map<String, dynamic>)).toList());
    });
    
    Map<String, List<Voucher>> loadedVouchers = vouchersJson.map((k, v) {
      final List<dynamic> entriesJson = v as List<dynamic>;
      return MapEntry(k, entriesJson.map((e) => Voucher.fromJson(e as Map<String, dynamic>)).toList());
    });

    setState(() {
      _allUsers = loadedUsers;
      _allHistory = loadedHistory;
      _allVouchers = loadedVouchers; 
      _currentUserId = storedData['currentUserId'] as String?;
      _isDataLoaded = true;
      _isLoadingData = false;
    });
  }

  Future<void> _savePersistentData() async {
    final Map<String, dynamic> usersJson = _allUsers.map((k, v) => MapEntry(k, v.toJson()));
    final Map<String, dynamic> historyJson = _allHistory.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()));
    final Map<String, dynamic> vouchersJson = _allVouchers.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())); 

    final dataToSave = {
      'allUsers': usersJson,
      'history': historyJson,
      'vouchers': vouchersJson, 
      'currentUserId': _currentUserId,
    };

    await _persistenceService.saveData(dataToSave);
  }

  Future<void> _handleLogin(String identifier, String password) async {
    try {
      final user = _allUsers.values.firstWhere(
        (u) =>
          (u.email == identifier || u.phone == identifier) &&
          u.password == password,
      );

      setState(() {
        _currentUserId = user.email; // email tetap jadi ID internal
      });

      await _savePersistentData();
    } catch (e) {
      throw 'Email / No. Telepon atau Kata Sandi salah.';
    }
  }

  Future<void> _handleRegister(
    String email,
    String password,
    String fullName,
    String phone,
    String address,
  ) async {

    if (_allUsers.containsKey(email)) {
      throw 'Email sudah terdaftar.';
    }

    final newUser = UserProfile(
      email: email,
      phone: phone,
      fullName: fullName,
      address: address,
      password: password,
      coinBalance: 0,
    );

    setState(() {
      _allUsers[email] = newUser;
      _allHistory[email] = [];
      _allVouchers[email] = [];
      _currentUserId = email;
    });

    await _savePersistentData();
  }

  
  void _handleLogout() async {
    setState(() {
      _currentUserId = null;
    });
    await _savePersistentData();
  }

  Future<void> _addWaste({
    required WasteType type, 
    required double weight,
    required WasteCondition condition,
    required String fullName,
    required String pickupAddress,
    required DateTime pickupDate,
    String? notes,
  }) async {
    if (weight <= 0 || _currentUserId == null) return;

    final int pricePerKg = _coinPricePerKg[type] ?? 0;
    int coins = (weight * pricePerKg).round();

    final now = DateTime.now();

    final newEntry = WasteEntry(
      id: 'h_${now.millisecondsSinceEpoch}_${Random().nextInt(1000)}',
      type: type,
      weight: weight,
      coinsEarned: coins,
      date: now,
      condition: condition,
      fullName: fullName,
      pickupAddress: pickupAddress,
      pickupDate: pickupDate,
      notes: notes,
      isCompleted: false, 
    );

    setState(() {
      _allHistory.putIfAbsent(_currentUserId!, () => []);
      _allHistory[_currentUserId!]!.insert(0, newEntry); 
    });
    
    await _savePersistentData(); 
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Permintaan Setoran ${type.typeName} berhasil dibuat! Silakan lakukan penyetoran pada ${_formatDate(pickupDate)}. Anda akan mendapatkan estimasi $coins Koin setelah diverifikasi.')),
      );
    }
  }
  
  Future<void> _confirmWastePickup(WasteEntry entry) async {
    if (_currentUserId == null || entry.isCompleted) return;

    setState(() {
      final user = _allUsers[_currentUserId!]!;
      user.coinBalance += entry.coinsEarned; 
      
      final historyList = _allHistory[_currentUserId!]!;
      final index = historyList.indexWhere((e) => e.id == entry.id);
      
      if (index != -1) {
        historyList[index] = entry.copyWith(isCompleted: true);
      }
    });

    await _savePersistentData(); 

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verifikasi berhasil! ${entry.coinsEarned} Koin telah ditambahkan ke saldo Anda.')),
      );
    }
  }
  
  Future<void> _redeemReward(int cost, String rewardName) async {
    if (_currentUserId == null) return;

    final user = _allUsers[_currentUserId!]!;
    if (user.coinBalance < cost) {
       ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Koin tidak cukup untuk menukarkan reward ini.')),
      );
      return;
    }
    
    final now = DateTime.now();
    final expiry = now.add(const Duration(days: 30)); 

    final newVoucher = Voucher(
      id: 'v_${now.millisecondsSinceEpoch}_${Random().nextInt(1000)}',
      rewardName: rewardName,
      cost: cost,
      dateRedeemed: now,
      expiryDate: expiry, 
      redemptionCode: _generateRedemptionCode(), 
    );


    setState(() {
      user.coinBalance -= cost;
      
      // Catat penukaran sebagai entry riwayat negatif
      _allHistory.putIfAbsent(_currentUserId!, () => []);
      _allHistory[_currentUserId!]!.insert(0, WasteEntry(
        id: 'r_${now.millisecondsSinceEpoch}_${Random().nextInt(1000)}',
        type: WasteType.plastic, 
        weight: 0,
        coinsEarned: -cost, 
        date: now,
        condition: WasteCondition.dry,
        fullName: user.fullName,
        isCompleted: true, 
      ));

      _allVouchers.putIfAbsent(_currentUserId!, () => []);
      _allVouchers[_currentUserId!]!.insert(0, newVoucher);
    });

    await _savePersistentData(); 

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Selamat! Anda menukar $cost Koin untuk $rewardName. Voucher berlaku hingga ${_formatDate(expiry)}.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isDataLoaded || _isLoadingData) {
      return const SplashScreen(message: 'sedang memuat...');
    } else if (_currentUserId == null) {
      return AuthScreen(
        onLogin: _handleLogin,
        onRegister: _handleRegister,
      );
    } else {
      final currentUserProfile = _allUsers[_currentUserId!]!;
      final currentHistory = _allHistory[_currentUserId!] ?? [];
      final currentVouchers = _allVouchers[_currentUserId!] ?? [];

      return HomeScreen(
        userName: currentUserProfile.fullName,
        coinBalance: currentUserProfile.coinBalance,
        history: currentHistory,
        vouchers: currentVouchers, 
        onAddWaste: _addWaste,
        onRedeemReward: _redeemReward,
        onConfirmPickup: _confirmWastePickup, 
        onLogout: _handleLogout,
        currentEmail: _currentUserId!,
      );
    }
  }
}

// --- WIDGET KOMPONEN UI ---

class SplashScreen extends StatelessWidget {
  final String message;
  const SplashScreen({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DaurUangApp.primaryColor,
      body: Column(
        children: [
          // Bagian tengah (logo + loading)
          Expanded(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'images/DaurUang.png',
                    width: 250,
                    height: 250,
                  ),
                  const SizedBox(height: 20),

                  const SizedBox(height: 14),
                  const CircularProgressIndicator(color: Colors.white),
                  const SizedBox(height: 10),
                  Text(
                    message,
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ),

          // Branding paling bawah
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              children: const [
                Text(
                  'DaurUang',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'by Universitas Malahayati',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}



class AuthScreen extends StatefulWidget {
  final Future<void> Function(String, String) onLogin;
  final Future<void> Function(
  String email,
  String password,
  String fullName,
  String phone,
  String address,
  ) onRegister;
  const AuthScreen({
  Key? key,
  required this.onLogin,
  required this.onRegister,
  }) : super(key: key);

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  // Hapus nilai default dari controller
  final TextEditingController _emailController = TextEditingController(); 
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  String? _error;
  bool _isLoading = false;

  void _submitAuth() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    final fullName = _fullNameController.text.trim();
    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();

    if (email.isEmpty || password.isEmpty || (!isLogin && fullName.isEmpty)) {
      setState(() {
        _error = 'Semua kolom wajib diisi.';
        _isLoading = false;
      });
      return;
    }

    try {
      if (isLogin) {
        await widget.onLogin(email, password);
      } else {
        await widget.onRegister(email, password, fullName, phone, address);
      }
    } catch (e) {
      if (mounted) { 
        setState(() {
          _error = e is String ? e : 'Terjadi kesalahan autentikasi.'; 
        });
      }
    } finally {
      if (!mounted) return; 
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isLogin ? 'MASUK AKUN' : 'DAFTAR AKUN BARU'),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Image.asset(
                    'images/DaurUang.png',
                    width: 200 ,
                    height: 200,),
              const SizedBox(height: 30),
              if (!isLogin) ...[
                TextField(
                  controller: _fullNameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Lengkap',
                    prefixIcon: Icon(Icons.person),
                  ),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email),
                  ),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'No. Telepon',
                    prefixIcon: Icon(Icons.phone),
                  ),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: _addressController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Lengkap',
                    prefixIcon: Icon(Icons.location_on),
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // ================= LOGIN =================
              if (isLogin)
                TextField(
                  controller: _emailController,
                  decoration: const InputDecoration(
                    labelText: 'Email / No. Telepon',
                    prefixIcon: Icon(Icons.account_circle),
                  ),
                ),

              const SizedBox(height: 16),

              // ================= PASSWORD (UNTUK KEDUANYA) =================
              TextField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Kata Sandi',
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error!, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                ),
              const SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submitAuth,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  child: _isLoading 
                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
                    : Text(isLogin ? 'MASUK' : 'DAFTAR', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    isLogin = !isLogin;
                    _error = null;
                  });
                },
                child: Text(isLogin ? 'Belum punya akun? Daftar sekarang' : 'Sudah punya akun? Masuk di sini', style: TextStyle(color: Theme.of(context).colorScheme.primary)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class HomeScreen extends StatefulWidget {
  final String userName;
  final int coinBalance;
  final List<WasteEntry> history;
  final List<Voucher> vouchers; 
  final Future<void> Function({
    required WasteType type, 
    required double weight,
    required WasteCondition condition,
    required String fullName,
    required String pickupAddress,
    required DateTime pickupDate,
    String? notes,
  }) onAddWaste; 
  final Future<void> Function(int, String) onRedeemReward; 
  final Future<void> Function(WasteEntry) onConfirmPickup; 
  final VoidCallback onLogout;
  final String currentEmail;

  const HomeScreen({
    super.key,
    required this.userName,
    required this.coinBalance,
    required this.history,
    required this.vouchers, 
    required this.onAddWaste,
    required this.onRedeemReward,
    required this.onConfirmPickup, 
    required this.onLogout,
    required this.currentEmail,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentTabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = [
      HomeDashboard(
        userName: widget.userName,
        coinBalance: widget.coinBalance,
        currentEmail: widget.currentEmail,
        onAddWasteTapped: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => AddWasteScreen(
              onAddWaste: widget.onAddWaste,
              fullName: widget.userName, 
            )
          )
        ),
        onNavigateToRewards: () => setState(() => _currentTabIndex = 2),
        onLogout: widget.onLogout,
      ),
      HistoryScreen(history: widget.history, onConfirmPickup: widget.onConfirmPickup), 
      RewardScreen(coinBalance: widget.coinBalance, onRedeemReward: widget.onRedeemReward),
      VoucherScreen(vouchers: widget.vouchers), 
    ];

    return Scaffold(
      body: pages[_currentTabIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentTabIndex,
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Colors.grey,
        type: BottomNavigationBarType.fixed, 
        selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold),
        onTap: (index) => setState(() => _currentTabIndex = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Beranda'),
          BottomNavigationBarItem(icon: Icon(Icons.history), label: 'Riwayat'),
          BottomNavigationBarItem(icon: Icon(Icons.star), label: 'Reward'),
          BottomNavigationBarItem(icon: Icon(Icons.discount), label: 'Voucher'), 
        ],
      ),
    );
  }
}

class HomeDashboard extends StatelessWidget {
  final String userName;
  final int coinBalance;
  final VoidCallback onAddWasteTapped;
  final VoidCallback onNavigateToRewards;
  final VoidCallback onLogout;
  final String currentEmail;

  const HomeDashboard({
    super.key,
    required this.userName,
    required this.coinBalance,
    required this.onAddWasteTapped,
    required this.onNavigateToRewards,
    required this.onLogout,
    required this.currentEmail,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('DaurUang'),
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: onLogout, tooltip: 'Keluar (Logout)')
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kartu Saldo Koin (Premium Look)
            Container(
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withOpacity(0.5),
                    spreadRadius: 2,
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(25.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Saldo Koin Anda', style: TextStyle(fontSize: 18, color: Colors.white70)),
                  const SizedBox(height: 5),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$coinBalance',
                        style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w900, color: Colors.white, height: 1.0),
                      ),
                      Icon(Icons.toll, color: theme.colorScheme.secondary, size: 48),
                    ],
                  ),
                  const Divider(color: Colors.white24, height: 25),
                  Text('Hai, $userName', style: const TextStyle(fontSize: 16, color: Colors.white)),
                  Text('Mau Setor sampah apa Hari ini?', style: const TextStyle(fontSize: 16, color: Colors.white)),
                ],
              ),
            ),
            
            const SizedBox(height: 30),
            
            // Aksi Cepat
            Text('Aksi Cepat', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: theme.colorScheme.primary)),
            const SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildActionCard(context, icon: Icons.add_circle, label: 'Setor Sampah', color: Colors.green, onTap: onAddWasteTapped),
                _buildActionCard(context, icon: Icons.star, label: 'Tukar Reward', color: Colors.orange, onTap: onNavigateToRewards),
              ],
            ),
            const SizedBox(height: 30),
            
            // Informasi
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text('Tentang Kami', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: theme.colorScheme.primary)),
                    const Divider(height: 15),
                    Image.asset(
                    'images/barcode.jpeg',
                    width: 250 ,
                    height: 250,),
                  ],
                ),
              ),
            )
          ],
        ),
      ),
    );
  }

  // FIXED: Menggunakan color[700] dan color[900] untuk mengakses shade
  Widget _buildActionCard(BuildContext context, {required IconData icon, required String label, required ColorSwatch<int> color, required VoidCallback onTap}) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Card(
            elevation: 8,
            shadowColor: color.withOpacity(0.3),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(icon, size: 40, color: color[700]),
                  const SizedBox(height: 8),
                  Text(label, textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, color: color[900])),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AddWasteScreen extends StatefulWidget {
  final Future<void> Function({
    required WasteType type, 
    required double weight,
    required WasteCondition condition,
    required String fullName,
    required String pickupAddress,
    required DateTime pickupDate,
    String? notes,
  }) onAddWaste;
  final String fullName;

  const AddWasteScreen({super.key, required this.onAddWaste, required this.fullName});

  @override
  State<AddWasteScreen> createState() => _AddWasteScreenState();
}

class _AddWasteScreenState extends State<AddWasteScreen> {
  WasteCondition _selectedCondition = WasteCondition.dry;
  WasteType _selectedType = WasteType.plastic;
  DateTime _minDate = DateTime.now().add(const Duration(days: 1)); 
  late DateTime _selectedDate; 
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  
  final _formKey = GlobalKey<FormState>();
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _fullNameController.text = widget.fullName; 
    _selectedDate = _minDate;
  }
  
  @override
  void dispose() {
    _fullNameController.dispose();
    _weightController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Widget _buildCoinPriceInfo() {
    final int price = _coinPricePerKg[_selectedType] ?? 0;
    return Card(
      elevation: 0,
      color: Colors.yellow.shade50,
      margin: const EdgeInsets.symmetric(vertical: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(Icons.monetization_on, color: Colors.amber.shade700),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Estimasi: 1 Kg ${_selectedType.typeName} = $price Koin.',
                style: TextStyle(fontWeight: FontWeight.bold, color: Colors.amber.shade900),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(_minDate) ? _minDate : _selectedDate,
      firstDate: _minDate, 
      lastDate: DateTime.now().add(const Duration(days: 30)),
      helpText: 'Pilih Tanggal Penyetoran',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  void _submitWaste() async {
    if (_formKey.currentState!.validate()) {
      final weight = double.tryParse(_weightController.text.replaceAll(',', '.')); // Handle comma as decimal
      if (weight != null) {
        setState(() => _isSaving = true);
        
        try {
          await widget.onAddWaste(
            type: _selectedType,
            weight: weight,
            condition: _selectedCondition,
            fullName: _fullNameController.text.trim(),
            pickupAddress: _addressController.text.trim(),
            pickupDate: _selectedDate,
            notes: _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
          );
        } catch (e) {
          // Hanya mencetak error ke konsol, tidak perlu di UI
          print('Error adding waste: $e');
        }

        if (mounted) {
          Navigator.of(context).pop();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Jadwalkan Penyetoran')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Nama Lengkap (Read-only)
              _buildSectionTitle('Informasi Pengguna'),
              TextFormField(
                controller: _fullNameController,
                readOnly: true,
                style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.bold),
                decoration: InputDecoration(
                  labelText: 'Nama Lengkap',
                  prefixIcon: const Icon(Icons.person),
                  fillColor: Colors.grey.shade100,
                  filled: true,
                ),
              ),
              const SizedBox(height: 20),

              // 2. Kategori Sampah
              _buildSectionTitle('Detail Sampah'),
              DropdownButtonFormField<WasteType>(
                value: _selectedType,
                decoration: const InputDecoration(labelText: 'Pilih Kategori Sampah', prefixIcon: Icon(Icons.recycling)),
                items: WasteType.values.map((type) => DropdownMenuItem(value: type, child: Text(type.typeName))).toList(),
                onChanged: (WasteType? newValue) => setState(() => _selectedType = newValue!),
                validator: (value) => value == null ? 'Pilih tipe sampah' : null,
              ),
              _buildCoinPriceInfo(), 
              const SizedBox(height: 10),

              // 3. Berat (Kg)
              TextFormField(
                controller: _weightController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  hintText: 'Masukkan estimasi berat (contoh: 1.5)', 
                  labelText: 'Estimasi Berat (Kg)',
                  prefixIcon: Icon(Icons.scale), 
                  suffixText: 'Kg'
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) return 'Berat tidak boleh kosong';
                  final parsedWeight = double.tryParse(value.replaceAll(',', '.'));
                  if (parsedWeight == null || parsedWeight <= 0) return 'Masukkan berat yang valid (> 0)';
                  return null;
                },
              ),
              const SizedBox(height: 20),
              _buildSectionTitle('Kondisi Sampah'),
              Column(
                children: WasteCondition.values.map((condition) {
                  return RadioListTile<WasteCondition>(
                    value: condition,
                    groupValue: _selectedCondition,
                    title: Text(condition.label),
                    activeColor: DaurUangApp.primaryColor,
                    onChanged: (value) {
                      setState(() {
                        _selectedCondition = value!;
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 30),

              // 4. Tanggal Penjemputan - FIX OVERFLOW DENGAN EXPANDED
              _buildSectionTitle('Jadwal Penyetoran'),
              InkWell(
                onTap: _selectDate,
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today, color: DaurUangApp.primaryColor),
                      const SizedBox(width: 15),
                      // <--- PERBAIKAN DI SINI: Gunakan Expanded untuk Text agar tidak overflow --->
                      Expanded(
                        child: Text(
                          'Tanggal Penyetoran: ${_formatDate(_selectedDate)}', 
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              
              // 5. Alamat Penjemputan
              TextFormField(
                controller: _addressController,
                maxLines: 1,
                decoration: const InputDecoration(labelText: 'Petugas Penerima', prefixIcon: Icon(Icons.person_outline)),
                validator: (value) => value == null || value.isEmpty ? 'Petugas Penerima wajib diisi' : null,
              ),
              const SizedBox(height: 20),

              // 6. Catatan Tambahan (Opsional)
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Catatan Tambahan (Opsional)', prefixIcon: Icon(Icons.note)),
              ),
              const SizedBox(height: 40),

              // Tombol Simpan
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSaving ? null : _submitWaste,
                  icon: _isSaving ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Icon(Icons.send),
                  label: Text(_isSaving ? 'Membuat Jadwal...' : 'JADWALKAN PENYETORAN', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    backgroundColor: DaurUangApp.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    elevation: 5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: DaurUangApp.primaryColor)),
    );
  }
}

class HistoryScreen extends StatelessWidget {
  final List<WasteEntry> history;
  final Future<void> Function(WasteEntry) onConfirmPickup; 
  
  const HistoryScreen({super.key, required this.history, required this.onConfirmPickup}); 

  @override
  Widget build(BuildContext context) {
    final sortedHistory = List<WasteEntry>.from(history)..sort((a, b) => b.date.compareTo(a.date));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Transaksi')),
      body: sortedHistory.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history, size: 80, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  const Text('Belum ada riwayat setoran sampah atau penukaran koin.', style: TextStyle(color: Colors.grey)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(10.0),
              itemCount: sortedHistory.length,
              itemBuilder: (context, index) {
                final entry = sortedHistory[index];
                final isRedemption = entry.coinsEarned < 0;
                final isCompleted = entry.isCompleted;

                Color mainColor;
                if (isRedemption) {
                  mainColor = Colors.red.shade700;
                } else if (isCompleted) {
                  mainColor = theme.colorScheme.primary;
                } else {
                  mainColor = Colors.amber.shade700;
                }

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: mainColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isRedemption ? Icons.swap_horiz : (isCompleted ? Icons.check_circle_outline : Icons.schedule), 
                        color: mainColor,
                        size: 30,
                      ),
                    ),
                    title: Text(
                      isRedemption ? 'Penukaran Reward' : 'Setoran ${entry.type.typeName}', 
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    subtitle: Text(
                        isRedemption 
                        ? 'Koin Dipakai: ${entry.coinsEarned.abs()} | Tgl: ${_formatDate(entry.date)}'
                        : (isCompleted 
                            ? 'Selesai. Berat: ${entry.weight.toStringAsFixed(2)} Kg' 
                            : 'Menunggu Setor. Tgl: ${_formatDate(entry.pickupDate!)}'), 
                        style: TextStyle(color: Colors.grey.shade600)),
                    trailing: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${isRedemption ? '' : '+'}${entry.coinsEarned.abs()} Koin',
                          style: TextStyle(
                            color: isRedemption ? Colors.red.shade700 : theme.colorScheme.secondary,
                            fontWeight: FontWeight.w900,
                            fontSize: 16
                          ),
                        ),
                        Text(
                          isRedemption ? 'Tukar' : (isCompleted ? 'Diterima' : 'Estimasi'),
                          style: TextStyle(fontSize: 12, color: mainColor),
                        ),
                      ],
                    ),
                    onTap: () {
                      if (entry.pickupAddress != null && entry.pickupDate != null) {
                        _showSetoranDetail(context, entry);
                      }
                    },
                  ),
                );
              },
            ),
    );
  }
  
  void _showSetoranDetail(BuildContext context, WasteEntry entry) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        final bool isCompleted = entry.isCompleted;
        final theme = Theme.of(context);
        
        return AlertDialog(
          title: const Text('Detail Penyetoran', style: TextStyle(fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                // STATUS ALERT
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 15),
                  decoration: BoxDecoration(
                    color: isCompleted ? Colors.green.shade50 : Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isCompleted ? Colors.green.shade300 : Colors.amber.shade300)
                  ),
                  child: Row(
                    children: [
                      Icon(isCompleted ? Icons.check_circle_outline : Icons.schedule, color: isCompleted ? theme.colorScheme.primary : Colors.amber.shade700),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          isCompleted ? 'STATUS: SELESAI' : 'STATUS: MENUNGGU PENYETORAN',
                          style: TextStyle(fontWeight: FontWeight.bold, color: isCompleted ? theme.colorScheme.primary : Colors.amber.shade900),
                        ),
                      ),
                    ],
                  ),
                ),
                _buildDetailRow(label: 'Kategori', value: entry.type.typeName, icon: Icons.category),
                _buildDetailRow(label: 'Berat Estimasi', value: '${entry.weight.toStringAsFixed(2)} Kg', icon: Icons.scale),
                _buildDetailRow(label: 'Kondisi sampah', value: entry.condition.label, icon: entry.condition == WasteCondition.wet
    ? Icons.water_drop
    : Icons.inventory_2,),
                _buildDetailRow(label: 'Koin Ditransfer', 
                  value: isCompleted ? '${entry.coinsEarned} Koin' : '${entry.coinsEarned} Koin (Estimasi)', 
                  icon: Icons.monetization_on, 
                  color: isCompleted ? theme.colorScheme.primary : Colors.amber.shade700),
                const Divider(height: 30),
                _buildDetailRow(label: 'Nama Lengkap', value: entry.fullName ?? '-', icon: Icons.person),
                _buildDetailRow(label: 'Tgl. Penjemputan', value: _formatDate(entry.pickupDate!), icon: Icons.calendar_today),
                _buildDetailRow(label: 'Petugas Penerima', value: entry.pickupAddress ?? '-', icon: Icons.person_outline),
                _buildDetailRow(label: 'Catatan Tambahan', value: entry.notes ?? '(Tidak ada)', icon: Icons.note),
              ],
            ),
          ),
          actions: <Widget>[
            if (!isCompleted) 
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  onConfirmPickup(entry); 
                },
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('VERIFIKASI & TERIMA KOIN'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))
                ),
              ),
            TextButton(
              child: Text(isCompleted ? 'Tutup' : 'Batal', style: TextStyle(color: isCompleted ? Colors.blue : Colors.red)),
              onPressed: () {
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }
  
  Widget _buildDetailRow({required String label, required String value, required IconData icon, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: Colors.grey.shade600),
          const SizedBox(width: 8),
          Expanded( 
            flex: 4,
            child: Text('$label:', style: TextStyle(fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
          ),
          Flexible( 
            flex: 6,
            child: Text(value, style: TextStyle(color: color ?? Colors.black)),
          ),
        ],
      ),
    );
  }
}

class RewardScreen extends StatelessWidget {
  final int coinBalance;
  final Future<void> Function(int, String) onRedeemReward;
  const RewardScreen({super.key, required this.coinBalance, required this.onRedeemReward});

  final List<Map<String, dynamic>> rewards = const [
    {'name': 'Voucher Pulsa 5K', 'cost': 500, 'icon': Icons.phone_android},
    {'name': 'Diskon Makanan 20%', 'cost': 1500, 'icon': Icons.local_dining},
    {'name': 'Voucher Belanja 20K', 'cost': 3000, 'icon': Icons.shopping_bag},
    {'name': 'Donasi Penanaman Pohon', 'cost': 1000, 'icon': Icons.park},
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Tukar Koin')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            color: theme.colorScheme.secondary.withOpacity(0.1),
            child: Row(
              children: [
                Icon(Icons.monetization_on, color: theme.colorScheme.secondary, size: 30),
                const SizedBox(width: 10),
                Text('Saldo Koin Anda: $coinBalance Koin', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: theme.colorScheme.secondary)),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(10.0),
              itemCount: rewards.length,
              itemBuilder: (context, index) {
                final reward = rewards[index];
                final bool canRedeem = coinBalance >= reward['cost'];
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  elevation: 4,
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(reward['icon'], color: theme.colorScheme.primary),
                    ),
                    title: Text(reward['name'], style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('Biaya: ${reward['cost']} Koin', style: TextStyle(color: theme.colorScheme.secondary)),
                    trailing: ElevatedButton(
                      onPressed: canRedeem ? () => onRedeemReward(reward['cost'], reward['name']) : null,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        backgroundColor: canRedeem ? theme.colorScheme.primary : Colors.grey.shade300,
                        foregroundColor: canRedeem ? Colors.white : Colors.grey.shade700,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      child: Text(canRedeem ? 'Tukar' : 'Koin Kurang', style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class VoucherScreen extends StatelessWidget {
  final List<Voucher> vouchers;
  const VoucherScreen({super.key, required this.vouchers});

  @override
  Widget build(BuildContext context) {
    final sortedVouchers = List<Voucher>.from(vouchers)..sort((a, b) => b.dateRedeemed.compareTo(a.dateRedeemed));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Voucher Saya')),
      body: sortedVouchers.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.discount, size: 80, color: Colors.grey.shade400),
                  const SizedBox(height: 16),
                  const Text('Belum ada voucher yang ditukarkan.', style: TextStyle(color: Colors.grey)),
                  Text('Tukar koin Anda di tab Reward!', style: TextStyle(color: theme.colorScheme.primary)),
                ],
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(10.0),
              itemCount: sortedVouchers.length,
              itemBuilder: (context, index) {
                final voucher = sortedVouchers[index];
                final isExpired = voucher.isExpired;

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  elevation: 4,
                  // Warna border berdasarkan status
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: isExpired ? Colors.red.shade300 : theme.colorScheme.primary.withOpacity(0.5), width: 2),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(15.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                voucher.rewardName, 
                                style: TextStyle(
                                  fontSize: 18, 
                                  fontWeight: FontWeight.bold, 
                                  color: isExpired ? Colors.grey.shade600 : theme.colorScheme.primary
                                ),
                                overflow: TextOverflow.ellipsis, 
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: isExpired ? Colors.red.shade100 : Colors.green.shade100,
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                isExpired ? 'KADALUWARSA' : 'AKTIF', 
                                style: TextStyle(
                                  fontSize: 12, 
                                  fontWeight: FontWeight.bold,
                                  color: isExpired ? Colors.red.shade800 : Colors.green.shade800,
                                )
                              ),
                            )
                          ],
                        ),
                        const Divider(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Kode Penukaran:', style: TextStyle(color: Colors.grey)),
                            SelectableText(
                              voucher.redemptionCode,
                              style: TextStyle(
                                fontWeight: FontWeight.w900, 
                                fontSize: 18, 
                                color: isExpired ? Colors.grey : theme.colorScheme.secondary
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                'Ditukar: ${_formatDate(voucher.dateRedeemed)} (${voucher.cost} Koin)', 
                                style: const TextStyle(color: Colors.grey),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Flexible(
                              child: Text(
                                'Kedaluwarsa: ${_formatDate(voucher.expiryDate)}', 
                                style: TextStyle(
                                  color: isExpired ? Colors.red.shade700 : Colors.orange.shade700, 
                                  fontWeight: FontWeight.bold
                                ),
                                textAlign: TextAlign.right,
                              ),
                            ),
                          ],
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


void main() {
  runApp(const DaurUangApp());
}