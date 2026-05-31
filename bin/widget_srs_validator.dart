import 'dart:convert';
import 'dart:io';
import 'package:widget_srs_validator/ast_parser.dart';

void main(List<String> arguments) async {
  print('====================================================');
  print('     🧩 widget_srs_validator | QA Engine v1.0.0     ');
  print('====================================================\n');

  // Dapatkan folder aktif projek semasa
  final currentDir = Directory.current.path;

  print('Analyzing active workspace: $currentDir');
  print('Scanning workspace hierarchy tree & specifications...\n');

  // 🛠️ DIPERBAIKI: Menggunakan WidgetSrsAnalyzer yang telah dikemas kini
  final analyzer = WidgetSrsAnalyzer(currentDir);
  await analyzer.startAnalysis();

  print('========= 📋 COMPREHENSIVE AS-BUILT UI SPEC (JSON) =========');
  print(JsonEncoder.withIndent('  ').convert(analyzer.routesReport));
  print('============================================================');
}