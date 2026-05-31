import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          IconButton(
            key: const Key('logout_icon_button'),
            icon: const Icon(Icons.logout),
            onPressed: () {
              // Navigasi menggunakan context.go
              context.go('/login');
            },
          ),
          TextButton(
            onPressed: () {
              // Navigasi menggunakan context.pop
              context.pop();
            },
            child: const Text('Back'),
          ),
        ],
      ),
    );
  }
}