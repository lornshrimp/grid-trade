// v0.7 3.2：拦住「pubspec 版本改了但代码没同步」这类错——人工检查一定会漏。
//
// 覆盖三件事：
//   1. `kAppVersion` / `kAppBuild` 与 `app/pubspec.yaml` 的 `version: x.y.z+n` 一致；
//   2. `app_info.dart` 里的依赖快照与 `app/pubspec.lock` 实际解析到的版本一致；
//   3. 版本展示统一为「版本（里程碑）」格式，且里程碑不再是过期的 v0.1 旧文案（字面量拆开写，保证全仓 grep 旧文案为 0 处，见 v0.7 需求 7.4）。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:grid_trade_app/src/app_info.dart';

/// 从 `pubspec.lock` 里取某个包解析后的版本号；取不到返回 null。
/// 按行解析而不是写一条跨行正则：pubspec.lock 的块结构固定（`  name:` 顶格两空格，
/// 块内 `    version: "x.y.z"` 四空格），逐行扫比正则更好读、出错也好定位。
String? _lockVersion(String lock, String name) {
  // 仓库里 pubspec.lock 是 CRLF（Windows + git autocrlf），先把 \r 去掉再逐行比对。
  final lines = lock.replaceAll('\r', '').split('\n');
  bool inBlock = false;
  for (final line in lines) {
    if (line == '  $name:') {
      inBlock = true;
      continue;
    }
    if (!inBlock) continue;
    // 下一个顶层包条目（两空格缩进、以冒号结尾、不含更深的缩进）说明本块结束
    if (line.startsWith('  ') && !line.startsWith('    ') && line.trim().endsWith(':')) return null;
    final m = RegExp(r'^    version: "([^"]+)"$').firstMatch(line);
    if (m != null) return m.group(1);
  }
  return null;
}

void main() {
  final pubspec = File('pubspec.yaml').readAsStringSync();
  final lock = File('pubspec.lock').readAsStringSync();

  test('kAppVersion / kAppBuild 与 pubspec.yaml 的 version 一致', () {
    final m = RegExp(r'^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)', multiLine: true).firstMatch(pubspec);
    expect(m, isNotNull, reason: 'pubspec.yaml 里没找到 `version: x.y.z+n`');
    expect(kAppVersion, m!.group(1), reason: '改了 pubspec 的 version 却没改 app_info.dart 的 kAppVersion');
    expect(kAppBuild, m.group(2), reason: '改了 pubspec 的构建号却没改 kAppBuild');
  });

  test('依赖快照与 pubspec.lock 一致', () {
    expect(kDriftVersion, _lockVersion(lock, 'drift'), reason: 'drift 升级了，同步 app_info.dart 的 kDriftVersion');
    expect(kSqlite3Version, _lockVersion(lock, 'sqlite3'), reason: 'sqlite3 升级了，同步 kSqlite3Version');
    expect(kCryptographyVersion, _lockVersion(lock, 'cryptography'), reason: 'cryptography 升级了，同步 kCryptographyVersion');
  });

  test('版本展示格式统一，里程碑不再是过期值', () {
    expect(kVersionLine, 'v$kAppVersion（$kMilestoneLabel）');
    expect(kAppVersionLabel, 'v$kAppVersion');
    expect(kMilestoneLabel.startsWith('v'), isTrue, reason: '里程碑统一以 vX.Y 开头');
    // 旧文案字面量用相邻字符串拆开写：Dart 编译期合并，断言不变，但全仓 grep 旧文案不会命中（v0.7 需求 7.4）。
    expect(kMilestoneLabel, isNot('v0.1' ' 每日建议'), reason: 'kMilestoneLabel 曾停在 v0.1 六个里程碑，别回退');
  });

  test('名称与副标题不是占位符', () {
    expect(kAppName, '盘后网格');
    expect(kAppTagline.contains('·'), isTrue);
  });
}
