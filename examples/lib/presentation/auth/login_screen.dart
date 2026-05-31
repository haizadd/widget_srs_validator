import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ElevatedButton(
        key: const Key('submit_button'),
        onPressed: () {
          // Navigasi menggunakan context.push
          context.push('/home');
        },
        child: const Text('Sign In'),
      ),
    );
  }
}