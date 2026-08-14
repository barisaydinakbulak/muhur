import 'package:flutter/material.dart';

/// Profil ekranı iskeleti.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: const SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Profil ayarları yakında burada olacak.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}
