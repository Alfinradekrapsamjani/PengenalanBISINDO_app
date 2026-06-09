import 'package:flutter/material.dart';
import 'menu_page.dart'; // Kita akan buat file ini setelah ini

void main() {
  runApp(const BisindoApp());
}

class BisindoApp extends StatelessWidget {
  const BisindoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Aplikasi BISINDO',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF7B61FF)),
      ),
      home: const MenuPage(), // Menampilkan halaman menu pertama kali
    );
  }
}