import 'dart:math';
import 'package:flutter/material.dart';
import 'package:helio/dashboard.dart';
import 'package:helio/database_helper.dart';
import 'package:helio/email_services.dart';

void main() => runApp(MaterialApp(
      initialRoute: '/splash',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0A0E21),
      ),
      routes: {
        '/splash': (context) => const SplashScreen(),
        '/login': (context) => const Home(),
        '/dashboard': (context) => const DashboardPage(),
      },
    ));

// ─── Splash Screen ───────────────────────────────────────────────────────────

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnim;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _scaleAnim = Tween<double>(begin: 0.6, end: 1.0).animate(CurvedAnimation(parent: _controller, curve: Curves.elasticOut));
    _fadeAnim  = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    Future.delayed(const Duration(milliseconds: 300), () => _controller.forward());

    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) Navigator.pushReplacementNamed(context, '/login');
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1120),
      body: Center(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: ScaleTransition(
            scale: _scaleAnim,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'HELI',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 48, fontWeight: FontWeight.w900,
                        color: Color(0xFFDEEEFF), letterSpacing: 5,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Image.asset('assets/helmetLogo.png', width: 52, height: 52),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'Your Safety is our Priority',
                  style: TextStyle(fontSize: 15, color: Color(0x998CBEFF), letterSpacing: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Login Screen ─────────────────────────────────────────────────────────────

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with SingleTickerProviderStateMixin {
  final TextEditingController userController = TextEditingController();
  final TextEditingController passController = TextEditingController();
  final DatabaseHelper dbHelper = DatabaseHelper();

  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  final Color bgColor = const Color(0xFF0A0E21);
  final Color cardColor = const Color(0xFF161B33);
  final Color accentCyan = const Color(0xFF00E5FF);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    userController.dispose();
    passController.dispose();
    super.dispose();
  }

  void _showForgotDialog() {
    final TextEditingController emailForgotC = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text("Recovery Mode", style: TextStyle(color: accentCyan)),
        content: TextField(
          controller: emailForgotC,
          decoration: const InputDecoration(labelText: "Enter Registered Email"),
          style: const TextStyle(color: Colors.white),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("BACK")),
          ElevatedButton(
            onPressed: () async {
              String email = emailForgotC.text.trim();
              String? storedPass = await dbHelper.getPasswordByEmail(email);

              if (storedPass == null) {
                Navigator.pop(context);
                _showSnack("Email not found in database.", Colors.redAccent);
              } else {
                Navigator.pop(context);
                _sendAndVerifyOTP(email, storedPass);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: accentCyan),
            child: const Text("SEND OTP", style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }

  void _sendAndVerifyOTP(String email, String password) async {
    String otp = (Random().nextInt(9000) + 1000).toString();
    _showSnack("Sending OTP to $email...", accentCyan);

    bool sent = await EmailService.sendOTP(email, otp);
    if (!sent) {
      _showSnack("Failed to send OTP. Check connection.", Colors.redAccent);
      return;
    }

    final TextEditingController otpInputC = TextEditingController();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: cardColor,
        title: Text("Verify Identity", style: TextStyle(color: accentCyan)),
        content: TextField(
          controller: otpInputC,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: "Enter 4-Digit Code"),
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              if (otpInputC.text.trim() == otp) {
                Navigator.pop(context);
                _showPasswordReveal(password);
              } else {
                _showSnack("Incorrect OTP!", Colors.redAccent);
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: accentCyan),
            child: const Text("VERIFY", style: TextStyle(color: Colors.black)),
          ),
        ],
      ),
    );
  }

  void _showPasswordReveal(String password) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: cardColor,
        title: const Text("Verified", style: TextStyle(color: Colors.greenAccent)),
        content: Text("Your password is: $password", style: const TextStyle(fontSize: 18, color: Colors.white)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("OK")),
        ],
      ),
    );
  }

  void _handleLogin() async {
    String user = userController.text.trim();
    String pass = passController.text.trim();
    if (user.isEmpty || pass.isEmpty) {
      _showSnack("Please fill all fields", Colors.orangeAccent);
      return;
    }
    bool isValid = await dbHelper.checkLogin(user, pass);
    if (isValid) {
      if (mounted) Navigator.pushReplacementNamed(context, '/dashboard');
    } else {
      _showSnack("Invalid Credentials!", Colors.redAccent);
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('HELIO', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 4, color: Colors.cyanAccent)),
        centerTitle: true, backgroundColor: Colors.transparent, elevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Stack(
            clipBehavior: Clip.none, alignment: Alignment.topCenter,
            children: [
              Container(
                width: double.infinity, margin: const EdgeInsets.symmetric(horizontal: 30),
                padding: const EdgeInsets.fromLTRB(25, 70, 25, 30),
                decoration: BoxDecoration(
                  color: cardColor, borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.cyan.withAlpha(51)),
                  boxShadow: [BoxShadow(color: Colors.black.withAlpha(125), blurRadius: 20)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Login', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 30),
                    _buildTextField(userController, 'Username', Icons.person_outline),
                    const SizedBox(height: 15),
                    _buildTextField(passController, 'Secure Password', Icons.lock_outline, isObscure: true),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _showForgotDialog,
                        child: Text("Forgot Password?", style: TextStyle(color: accentCyan.withAlpha(150), fontSize: 12)),
                      ),
                    ),
                    const SizedBox(height: 15),
                    ElevatedButton(
                      onPressed: _handleLogin,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 55), backgroundColor: accentCyan, foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      child: const Text("ACCESS SYSTEM", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.5)),
                    ),
                    const SizedBox(height: 25),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text("New User? ", style: TextStyle(color: Colors.white54)),
                        GestureDetector(
                          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (context) => const SignUpPage())),
                          child: Text("REGISTER HELMET", style: TextStyle(color: accentCyan, fontWeight: FontWeight.bold, fontSize: 12)),
                        ),
                      ],
                    )
                  ],
                ),
              ),
              Positioned(
                top: -50,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: accentCyan.withAlpha(80), blurRadius: 20, spreadRadius: 5)],
                    ),
                    child: CircleAvatar(
                      radius: 46, backgroundColor: bgColor,
                      child: CircleAvatar(
                        radius: 42, backgroundColor: accentCyan,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Image.asset('assets/helmetLogo.png', fit: BoxFit.contain),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController controller, String label, IconData icon, {bool isObscure = false}) {
    return TextField(
      controller: controller, obscureText: isObscure, style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: Colors.cyanAccent.withAlpha(125), size: 20),
        labelText: label, labelStyle: const TextStyle(color: Colors.white38, fontSize: 14),
        filled: true, fillColor: Colors.black26,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.white10)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.cyanAccent)),
      ),
    );
  }
}

// ─── Shared validation helpers ───────────────────────────────────────────────

String? validateEmail(String email) {
  final emailRegex = RegExp(r'^[\w\.\-]+@[\w\.\-]+\.\w{2,}$');
  if (email.isEmpty) return "Email is required";
  if (!emailRegex.hasMatch(email)) return "Enter a valid email address";
  return null;
}

String? validatePassword(String password) {
  if (password.length < 8) return "Password must be at least 8 characters";
  if (!password.contains(RegExp(r'[A-Z]'))) {
    return "Password must contain at least 1 uppercase letter";
  }
  if (!password.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=\[\]\\\/`~;]'))) {
    return "Password must contain at least 1 special character";
  }
  return null;
}

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key});
  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> with SingleTickerProviderStateMixin {
  final TextEditingController nameC = TextEditingController();
  final TextEditingController userC = TextEditingController();
  final TextEditingController emailC = TextEditingController();
  final TextEditingController passC = TextEditingController();
  final TextEditingController confirmPassC = TextEditingController();
  final DatabaseHelper dbHelper = DatabaseHelper();

  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  final Color bgColor = const Color(0xFF0A0E21);
  final Color cardColor = const Color(0xFF161B33);
  final Color accentCyan = const Color(0xFF00E5FF);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    nameC.dispose();
    userC.dispose();
    emailC.dispose();
    passC.dispose();
    confirmPassC.dispose();
    super.dispose();
  }

  void _handleRegister() async {
    // Required fields check
    if (nameC.text.isEmpty || userC.text.isEmpty || emailC.text.isEmpty ||
        passC.text.isEmpty || confirmPassC.text.isEmpty) {
      _snack("All fields are required", Colors.orangeAccent);
      return;
    }

    // Email validation
    final emailError = validateEmail(emailC.text.trim());
    if (emailError != null) {
      _snack(emailError, Colors.orangeAccent);
      return;
    }

    // Password strength validation
    final passwordError = validatePassword(passC.text);
    if (passwordError != null) {
      _snack(passwordError, Colors.orangeAccent);
      return;
    }

    // Confirm password match
    if (passC.text != confirmPassC.text) {
      _snack("Passwords do not match", Colors.redAccent);
      return;
    }

    await dbHelper.registerUser(
      nameC.text.trim(),
      userC.text.trim(),
      passC.text.trim(),
      emailC.text.trim(),
      '',
    );

    if (mounted) {
      _snack("Account Created!", Colors.green);
      Navigator.pop(context);
    }
  }

  void _snack(String m, Color c) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m), backgroundColor: c));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text('HELIO', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 4, color: Colors.cyanAccent)),
        centerTitle: true, backgroundColor: Colors.transparent, elevation: 0,
      ),
      body: Center(
        child: SingleChildScrollView(
          child: Stack(
            clipBehavior: Clip.none, alignment: Alignment.topCenter,
            children: [
              Container(
                width: double.infinity, margin: const EdgeInsets.symmetric(horizontal: 30),
                padding: const EdgeInsets.fromLTRB(25, 70, 25, 30),
                decoration: BoxDecoration(
                  color: cardColor, borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.cyan.withAlpha(51)),
                  boxShadow: [BoxShadow(color: Colors.black.withAlpha(125), blurRadius: 20)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('New Registration', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                    const SizedBox(height: 30),
                    _buildRegField(nameC, 'Full Name', Icons.badge_outlined),
                    const SizedBox(height: 15),
                    _buildRegField(userC, 'Username', Icons.person_outline),
                    const SizedBox(height: 15),
                    _buildRegField(emailC, 'Email', Icons.email_outlined),
                    const SizedBox(height: 15),
                    _buildRegField(passC, 'Password', Icons.lock_outline, isObscure: true),
                    const SizedBox(height: 6),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        "Min 8 chars · 1 uppercase · 1 special character",
                        style: TextStyle(color: Colors.white38, fontSize: 11),
                      ),
                    ),
                    const SizedBox(height: 15),
                    _buildRegField(confirmPassC, 'Confirm Password', Icons.lock_reset, isObscure: true),
                    const SizedBox(height: 30),
                    ElevatedButton(
                      onPressed: _handleRegister,
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 55),
                        backgroundColor: accentCyan, foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                      ),
                      child: const Text("INITIALIZE TRACKING", style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),

              Positioned(
                top: -50,
                child: ScaleTransition(
                  scale: _scaleAnimation,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: accentCyan.withAlpha(80), blurRadius: 20, spreadRadius: 5)],
                    ),
                    child: CircleAvatar(
                      radius: 46, backgroundColor: bgColor,
                      child: CircleAvatar(
                        radius: 42, backgroundColor: accentCyan,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Image.asset('assets/helmetLogo.png', fit: BoxFit.contain),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRegField(TextEditingController controller, String label, IconData icon, {bool isObscure = false}) {
    return TextField(
      controller: controller, obscureText: isObscure, style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: Colors.cyanAccent.withAlpha(200)), labelText: label,
        labelStyle: const TextStyle(color: Colors.white38),
        filled: true, fillColor: Colors.black26,
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.white10)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(15), borderSide: const BorderSide(color: Colors.cyanAccent)),
      ),
    );
  }
}