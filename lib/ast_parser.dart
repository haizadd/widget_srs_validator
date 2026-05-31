import 'dart:io';
import 'package:analyzer/dart/analysis/analysis_context_collection.dart';
import 'package:analyzer/dart/analysis/results.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:analyzer/dart/ast/visitor.dart';
import 'package:path/path.dart' as p;
import 'package:glob/glob.dart';
import 'package:glob/list_local_fs.dart';

class WidgetSrsAnalyzer {
  final String projectRoot;
  final List<Map<String, dynamic>> routesReport = [];
  late AnalysisContextCollection contextCollection;

  WidgetSrsAnalyzer(this.projectRoot) {
    contextCollection = AnalysisContextCollection(includedPaths: [projectRoot]);
  }

  Future<void> startAnalysis() async {
    final mainPath = p.join(projectRoot, 'lib', 'main.dart');
    final mainFile = File(mainPath);
    if (!mainFile.existsSync()) return;

    final context = contextCollection.contextFor(mainPath);
    final session = context.currentSession;
    final mainResult = await session.getResolvedUnit(mainPath);

    if (mainResult is ResolvedUnitResult) {
      final routerVisitor = _RouterVisitor();
      mainResult.unit.accept(routerVisitor);

      for (var route in routerVisitor.discoveredRoutes) {
        final widgetName = route['target_widget'];
        final screenFilePath = await _findWidgetFile(widgetName);

        List<Map<String, dynamic>> widgetTree = [];
        List<Map<String, dynamic>> navigationCalls = [];

        if (screenFilePath != null) {
          final scanData = await _analyzeScreenWidgetsAndNavigation(screenFilePath, widgetName);
          widgetTree = scanData['widgets'] ?? [];
          navigationCalls = scanData['navigation'] ?? [];
        }

        routesReport.add({
          'path': route['path'],
          'route_name': route['name'],
          'screen_widget': widgetName,
          'file_location': screenFilePath != null ? p.relative(screenFilePath, from: projectRoot) : 'Unknown',
          'navigation_triggers': navigationCalls,
          'widget_tree': widgetTree,
        });
      }
    }
  }

  Future<String?> _findWidgetFile(String widgetName) async {
    final dartFiles = Glob('lib/**/*.dart');
    for (var entity in dartFiles.listSync(root: projectRoot)) {
      final file = File(entity.path);
      if (file.existsSync()) {
        final content = await file.readAsString();
        if (content.contains('class $widgetName')) {
          return entity.path;
        }
      }
    }
    return null;
  }

  Future<Map<String, List<Map<String, dynamic>>>> _analyzeScreenWidgetsAndNavigation(String filePath, String targetClassName) async {
    final context = contextCollection.contextFor(filePath);
    final session = context.currentSession;
    final result = await session.getResolvedUnit(filePath);

    if (result is ResolvedUnitResult) {
      final widgetVisitor = _DeepWidgetTreeVisitor(targetClassName);
      result.unit.accept(widgetVisitor);
      return {
        'widgets': widgetVisitor.collectedWidgets,
        'navigation': widgetVisitor.collectedNavigations,
      };
    }
    return {};
  }
}

class _RouterVisitor extends RecursiveAstVisitor<void> {
  final List<Map<String, dynamic>> discoveredRoutes = [];

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (node.constructorName.type.name2.lexeme == 'GoRoute') {
      String? path;
      String? name;
      String? targetWidget;

      for (final argument in node.argumentList.arguments) {
        if (argument is NamedExpression) {
          final label = argument.name.label.name;
          final expression = argument.expression;

          if (label == 'path' && expression is SimpleStringLiteral) path = expression.value;
          if (label == 'name' && expression is SimpleStringLiteral) name = expression.value;

          if ((label == 'builder' || label == 'pageBuilder') && expression is FunctionExpression) {
            final body = expression.body;
            InstanceCreationExpression? instanceNode;

            if (body is ExpressionFunctionBody && body.expression is InstanceCreationExpression) {
              instanceNode = body.expression as InstanceCreationExpression;
            } else if (body is BlockFunctionBody) {
              for (final statement in body.block.statements) {
                if (statement is ReturnStatement && statement.expression is InstanceCreationExpression) {
                  instanceNode = statement.expression as InstanceCreationExpression;
                }
              }
            }
            if (instanceNode != null) {
              targetWidget = instanceNode.constructorName.type.name2.lexeme;
            }
          }
        }
      }
      if (path != null) {
        discoveredRoutes.add({
          'path': path,
          'name': name ?? 'UnnamedRoute',
          'target_widget': targetWidget ?? 'UnknownWidget',
        });
      }
    }
    super.visitInstanceCreationExpression(node);
  }
}

class _DeepWidgetTreeVisitor extends RecursiveAstVisitor<void> {
  final String targetClassName;
  final List<Map<String, dynamic>> collectedWidgets = [];
  final List<Map<String, dynamic>> collectedNavigations = [];
  
  bool _isInTargetClass = false;

  _DeepWidgetTreeVisitor(this.targetClassName);

  @override
  void visitClassDeclaration(ClassDeclaration node) {
    if (node.name.lexeme == targetClassName) {
      _isInTargetClass = true;
      super.visitClassDeclaration(node);
      _isInTargetClass = false;
    } else {
      super.visitClassDeclaration(node);
    }
  }

  @override
  void visitInstanceCreationExpression(InstanceCreationExpression node) {
    if (!_isInTargetClass) {
      super.visitInstanceCreationExpression(node);
      return;
    }

    final widgetName = node.constructorName.type.name2.lexeme;
    const targetWidgets = {
      'ElevatedButton', 'TextButton', 'IconButton', 'OutlinedButton',
      'TextField', 'Text', 'Image', 'DropdownButton', 'Checkbox', 'Switch'
    };

    if (targetWidgets.contains(widgetName)) {
      // 🛠️ DIPERBAIKI: Isytihar jenis Map secara eksplisit bagi mengelakkan ralat sub-type
      Map<String, dynamic> widgetData = {
        'widget_type': widgetName,
        'key': _extractKey(node),
        'properties': <String, dynamic>{},
        'styles': <String, dynamic>{},
      };

      for (final argument in node.argumentList.arguments) {
        if (argument is NamedExpression) {
          final label = argument.name.label.name;
          final expr = argument.expression;

          if (widgetName == 'TextField' && label == 'decoration' && expr is InstanceCreationExpression) {
            _extractInputDecoration(expr, widgetData['properties']);
          }
          if (label == 'style' && expr is InstanceCreationExpression && expr.constructorName.type.name2.lexeme == 'TextStyle') {
            _extractTextStyle(expr, widgetData['styles']);
          }
        } else if (argument is SimpleStringLiteral && widgetName == 'Text') {
          widgetData['properties']['text_value'] = argument.value;
        }
      }

      if (widgetName.contains('Button')) {
        _extractButtonText(node, widgetData['properties']);
      }

      collectedWidgets.add(widgetData);
    }

    super.visitInstanceCreationExpression(node);
  }

  @override
  void visitMethodInvocation(MethodInvocation node) {
    if (!_isInTargetClass) {
      super.visitMethodInvocation(node);
      return;
    }

    final target = node.target;
    final methodName = node.methodName.name;

    if (target != null && target.toString() == 'context') {
      const navMethods = {'push', 'go', 'pop', 'pushNamed', 'goNamed'};
      
      if (navMethods.contains(methodName)) {
        String targetPath = 'none';
        
        if (node.argumentList.arguments.isNotEmpty) {
          final firstArg = node.argumentList.arguments.first;
          if (firstArg is SimpleStringLiteral) {
            targetPath = firstArg.value;
          } else {
            targetPath = firstArg.toString();
          }
        }

        collectedNavigations.add({
          'nav_type': 'context.$methodName',
          'target_param': targetPath,
        });
      }
    }

    super.visitMethodInvocation(node);
  }

  String? _extractKey(InstanceCreationExpression node) {
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression && arg.name.label.name == 'key') {
        return arg.expression.toString().replaceAll('const', '').replaceAll('Key', '').replaceAll('(', '').replaceAll(')', '').replaceAll("'", "").trim();
      }
    }
    return null;
  }

  // 🛠️ DIPERBAIKI: Tukar hujah penerimaan param ke Map<dynamic, dynamic> supaya lebih toleran
  void _extractInputDecoration(InstanceCreationExpression node, Map<dynamic, dynamic> properties) {
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression) {
        final label = arg.name.label.name;
        if ((label == 'labelText' || label == 'hintText') && arg.expression is SimpleStringLiteral) {
          properties[label] = (arg.expression as SimpleStringLiteral).value;
        }
      }
    }
  }

  // 🛠️ DIPERBAIKI: Tukar hujah penerimaan param ke Map<dynamic, dynamic>
  void _extractTextStyle(InstanceCreationExpression node, Map<dynamic, dynamic> styles) {
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression) {
        final label = arg.name.label.name;
        final expr = arg.expression;

        if (label == 'fontSize') styles['font_size'] = expr.toString();
        if (label == 'fontWeight') styles['font_weight'] = expr.toString().replaceAll('FontWeight.', '');
        if (label == 'color') styles['color'] = expr.toString().replaceAll('Colors.', '');
      }
    }
  }

  // 🛠️ DIPERBAIKI: Tukar hujah penerimaan param ke Map<dynamic, dynamic>
  void _extractButtonText(InstanceCreationExpression node, Map<dynamic, dynamic> properties) {
    for (final arg in node.argumentList.arguments) {
      if (arg is NamedExpression && (arg.name.label.name == 'child' || arg.name.label.name == 'label')) {
        final expr = arg.expression;
        if (expr is InstanceCreationExpression && expr.constructorName.type.name2.lexeme == 'Text') {
          for (final textArg in expr.argumentList.arguments) {
            if (textArg is SimpleStringLiteral) {
              properties['button_text'] = textArg.value;
            }
          }
        }
      }
    }
  }
}