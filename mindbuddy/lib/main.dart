import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'screens/simple_login.dart';
import 'screens/enhanced_chat.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  await Supabase.initialize(
    url: 'https://nrkfrdzuzfeggarzdxdd.supabase.co',
    anonKey:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im5ya2ZyZHp1emZlZ2dhcnpkeGRkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjEyOTU1OTAsImV4cCI6MjA3Njg3MTU5MH0.IHmekrIsHSacyD49xvUfiCiaiYNNvBDK0a00irh6te4',
  );

  runApp(const MindBuddyApp());
}

class MindBuddyApp extends StatelessWidget {
  const MindBuddyApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MindBuddy',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: StreamBuilder<firebase_auth.User?>(
        stream: firebase_auth.FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.data != null) {
            return const EnhancedChatScreen();
          }
          return const SimpleLoginScreen();
        },
      ),
      routes: {
        '/login': (context) => const SimpleLoginScreen(),
        '/chat': (context) => const EnhancedChatScreen(),
      },
    );
  }
}
