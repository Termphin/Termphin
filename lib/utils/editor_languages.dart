import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/languages/bash.dart';
import 'package:re_highlight/languages/c.dart';
import 'package:re_highlight/languages/cpp.dart';
import 'package:re_highlight/languages/csharp.dart';
import 'package:re_highlight/languages/css.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/languages/diff.dart';
import 'package:re_highlight/languages/dockerfile.dart';
import 'package:re_highlight/languages/go.dart';
import 'package:re_highlight/languages/ini.dart';
import 'package:re_highlight/languages/java.dart';
import 'package:re_highlight/languages/javascript.dart';
import 'package:re_highlight/languages/json.dart';
import 'package:re_highlight/languages/kotlin.dart';
import 'package:re_highlight/languages/less.dart';
import 'package:re_highlight/languages/lua.dart';
import 'package:re_highlight/languages/makefile.dart';
import 'package:re_highlight/languages/markdown.dart';
import 'package:re_highlight/languages/objectivec.dart';
import 'package:re_highlight/languages/php.dart';
import 'package:re_highlight/languages/powershell.dart';
import 'package:re_highlight/languages/python.dart';
import 'package:re_highlight/languages/ruby.dart';
import 'package:re_highlight/languages/rust.dart';
import 'package:re_highlight/languages/scss.dart';
import 'package:re_highlight/languages/sql.dart';
import 'package:re_highlight/languages/swift.dart';
import 'package:re_highlight/languages/typescript.dart';
import 'package:re_highlight/languages/xml.dart';
import 'package:re_highlight/languages/yaml.dart';
import 'package:re_highlight/re_highlight.dart';

/// The re_highlight language id and mode to colour [filename] with, or null
/// when there is none.
///
/// By what it is called, else by its ending, else - for the many scripts of a
/// server that have none - by the program its [firstLine] names.
({String id, CodeHighlightThemeMode mode})? editorLanguageForFile(
  String filename, {
  String firstLine = '',
}) {
  final name = filename.toLowerCase();
  final dot = name.lastIndexOf('.');
  final entry =
      _byName[name] ??
      (name.startsWith('dockerfile.') ? _byExtension['dockerfile'] : null) ??
      (name.startsWith('.env.') ? _byName['.env'] : null) ??
      (dot > 0 ? _byExtension[name.substring(dot + 1)] : null) ??
      _byProgram(firstLine);
  if (entry == null) return null;
  return (id: entry.$1, mode: CodeHighlightThemeMode(mode: entry.$2));
}

(String, Mode)? _byProgram(String firstLine) {
  if (!firstLine.startsWith('#!')) return null;
  final words = firstLine.substring(2).trim().split(RegExp(r'\s+'));
  var program = words.first.split('/').last;
  if (program == 'env') {
    program =
        words.skip(1).where((word) => !word.startsWith('-')).firstOrNull ?? '';
  }
  return switch (program.replaceAll(RegExp(r'[\d.]+$'), '')) {
    'sh' || 'bash' || 'zsh' || 'dash' || 'ksh' || 'ash' => ('bash', langBash),
    'python' => ('python', langPython),
    'ruby' => ('ruby', langRuby),
    'node' => ('javascript', langJavascript),
    'php' => ('php', langPhp),
    'lua' => ('lua', langLua),
    'pwsh' => ('powershell', langPowershell),
    _ => null,
  };
}

final _byName = <String, (String, Mode)>{
  'dockerfile': ('dockerfile', langDockerfile),
  'containerfile': ('dockerfile', langDockerfile),
  'makefile': ('makefile', langMakefile),
  'gnumakefile': ('makefile', langMakefile),
  'gemfile': ('ruby', langRuby),
  'rakefile': ('ruby', langRuby),
  'vagrantfile': ('ruby', langRuby),
  'jenkinsfile': ('java', langJava),
  'pkgbuild': ('bash', langBash),
  for (final name in [
    '.bashrc',
    '.bash_profile',
    '.bash_login',
    '.bash_logout',
    '.bash_aliases',
    '.profile',
    '.zshrc',
    '.zprofile',
    '.zshenv',
    '.zlogin',
    '.env',
    '.envrc',
    'profile',
    'bashrc',
    'bash.bashrc',
  ])
    name: ('bash', langBash),
  for (final name in [
    '.gitconfig',
    '.gitmodules',
    '.editorconfig',
    '.npmrc',
    '.wgetrc',
    '.my.cnf',
    'config',
  ])
    name: ('ini', langIni),
  '.prettierrc': ('json', langJson),
  '.eslintrc': ('json', langJson),
  '.babelrc': ('json', langJson),
};

final _byExtension = <String, (String, Mode)>{
  'dart': ('dart', langDart),
  'json': ('json', langJson),
  'jsonc': ('json', langJson),
  'yaml': ('yaml', langYaml),
  'yml': ('yaml', langYaml),
  'xml': ('xml', langXml),
  'svg': ('xml', langXml),
  'html': ('xml', langXml),
  'htm': ('xml', langXml),
  'xaml': ('xml', langXml),
  'md': ('markdown', langMarkdown),
  'markdown': ('markdown', langMarkdown),
  'js': ('javascript', langJavascript),
  'mjs': ('javascript', langJavascript),
  'cjs': ('javascript', langJavascript),
  'jsx': ('javascript', langJavascript),
  'ts': ('typescript', langTypescript),
  'tsx': ('typescript', langTypescript),
  'py': ('python', langPython),
  'java': ('java', langJava),
  'kt': ('kotlin', langKotlin),
  'kts': ('kotlin', langKotlin),
  'c': ('c', langC),
  'h': ('c', langC),
  'cpp': ('cpp', langCpp),
  'cc': ('cpp', langCpp),
  'cxx': ('cpp', langCpp),
  'hpp': ('cpp', langCpp),
  'hh': ('cpp', langCpp),
  'cs': ('csharp', langCsharp),
  'go': ('go', langGo),
  'rs': ('rust', langRust),
  'rb': ('ruby', langRuby),
  'php': ('php', langPhp),
  'sh': ('bash', langBash),
  'bash': ('bash', langBash),
  'zsh': ('bash', langBash),
  'sql': ('sql', langSql),
  'css': ('css', langCss),
  'scss': ('scss', langScss),
  'less': ('less', langLess),
  'swift': ('swift', langSwift),
  'toml': ('ini', langIni),
  'ini': ('ini', langIni),
  'cfg': ('ini', langIni),
  'conf': ('ini', langIni),
  'cnf': ('ini', langIni),
  'env': ('bash', langBash),
  for (final unit in [
    'service',
    'socket',
    'timer',
    'mount',
    'target',
    'network',
    'desktop',
  ])
    unit: ('ini', langIni),
  'properties': ('ini', langIni),
  'lua': ('lua', langLua),
  'mk': ('makefile', langMakefile),
  'makefile': ('makefile', langMakefile),
  'dockerfile': ('dockerfile', langDockerfile),
  'ps1': ('powershell', langPowershell),
  'm': ('objectivec', langObjectivec),
  'mm': ('objectivec', langObjectivec),
  'diff': ('diff', langDiff),
  'patch': ('diff', langDiff),
};
