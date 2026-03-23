import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

// 1. Siguraduhin na ang path na ito ay tama base sa iyong folder structure.
// Kung ang firebase_options ay nasa kabilang package, dapat itong i-import mula doon.
import 'package:social_app_final/firebase_options.dart';

// 2. Siguraduhin na ang 'socialapp_ui' ay nakalista bilang dependency sa iyong pubspec.yaml
import 'package:social_app_final/screens/login_screen.dart';
import 'package:social_app_final/screens/home_screen.dart';
import 'package:social_app_final/screens/chat_screen.dart';
import 'package:social_app_final/screens/profile_screen.dart';
import 'package:social_app_final/screens/settings_screen.dart';
import 'package:social_app_final/screens/edit_profile_screen.dart';
import 'package:social_app_final/screens/account_management_screen.dart';
import 'package:social_app_final/screens/register_screen.dart';

void main() async {
  // 3. Mahalaga: Tiyaking laging nauuna ang WidgetsFlutterBinding
  WidgetsFlutterBinding.ensureInitialized();

  // 4. Firebase Initialization
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // 5. Persistence para sa Web
  if (kIsWeb) {
    try {
      await FirebaseAuth.instance.setPersistence(Persistence.LOCAL);
    } catch (e) {
      debugPrint("Auth persistence error: $e");
    }
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'DreamChat',
      theme: ThemeData(
        // 6. ColorScheme ang ginagamit sa mas bagong bersyon ng Flutter
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF527DA3),
          primary: const Color(0xFF527DA3),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF527DA3),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        useMaterial3: true, // Inirerekomenda para sa modernong UI
      ),
      home: const AuthWrapper(),
      routes: {
        '/home': (context) => const HomeScreen(),
        '/chat': (context) {
          // 7. Safer type casting para sa arguments
          final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
          return ChatScreen(
            embeddedPeerId: args?['peerId'] as String?,
            embeddedPeerName: args?['peerName'] as String?,
          );
        },
        '/profile': (context) => const ProfileScreen(),
        '/settings': (context) => const SettingsScreen(),
        '/edit_profile': (context) => const EditProfileScreen(),
        '/account_management': (context) => const AccountManagementScreen(),
        '/register': (context) => const RegisterScreen(),
      },
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 8. Connection state handling
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        // Kung may user, diretso sa Home. Kung wala, sa Login.
        if (snapshot.hasData && snapshot.data != null) {
          return const HomeScreen();
        }
        return const LoginScreen();
      },
    );
  }
}