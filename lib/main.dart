import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter/material.dart';

import 'controllers/policy_controller.dart';
import 'models/policy.dart';
import 'views/home_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Hive.initFlutter();
  Hive.registerAdapter(PolicyAdapter());
  await Hive.openBox<Policy>(policyBoxName);
  runApp(const PolicyCopyScannerApp());
}

class PolicyCopyScannerApp extends StatelessWidget {
  const PolicyCopyScannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'Policy Copy Scanner',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1565C0)),
      ),
      initialBinding: BindingsBuilder(() { Get.put(PolicyController()); }),
      home: const HomeView(),
    );
  }
}
