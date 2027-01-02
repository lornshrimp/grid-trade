// 错误口径模板（v1.0 Wave 5，需求 8.3 / 8.4）。
//
// 原则：
//   1) 正文只说「发生了什么、你该怎么办」，不出现英文异常类名、栈或路径；
//   2) 四类已知错误给固定话术（文件被占用 / 文件格式 / 本地密钥 / 行情接口），其余走兜底；
//   3) 技术细节只进「复制诊断信息」，脱敏后复制（`fmtError` = `redactErrorMessage`）。
//
// 为什么不用 SnackBar / AlertDialog：错误要能停下来读、能重试，所以页内给 `ErrorPanel`，
// 轻提示（保存成功、导出失败之类）继续用 `showTopToast`。

import 'dart:io';

import 'package:data/data.dart' show DatabaseKeyException;
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import 'format.dart';
import 'theme/tokens.dart';
import 'widgets/top_toast.dart';

typedef UiErrorAction = ({String label, VoidCallback? onPressed});

/// 一条可展示的错误：`what` 说结论，`hint` 说怎么办，`actions` 给可直接执行的动作，
/// `details` 是可以复制的技术细节（不进正文）。
class UiError {
  const UiError({
    required this.what,
    required this.hint,
    this.actions = const <UiErrorAction>[],
    this.details,
  });

  final String what;
  final String hint;
  final List<UiErrorAction> actions;
  final String? details;
}

/// 把任意异常翻译成用户能读的话。传 `retry` 时统一挂一个「重试」动作。
UiError mapError(Object? e, {VoidCallback? retry}) {
  final raw = e == null ? '' : _rawMessage(e);
  final details = e == null ? null : fmtError(e);

  UiError build(String what, String hint) => UiError(
        what: what,
        hint: hint,
        details: details,
        actions: retry == null ? const <UiErrorAction>[] : <UiErrorAction>[(label: '重试', onPressed: retry)],
      );

  if (e is DatabaseKeyException) {
    return build(
      '打不开本地数据库',
      '本地密钥和数据库对不上（换过 Windows 账户，或把数据目录从别的机器复制过来时会出现）。'
          '数据没有丢：把数据目录里的数据库与密钥一起备份好，再按「帮助 → 数据目录」确认位置。',
    );
  }
  if (e is FileSystemException && e.osError?.errorCode == 32) {
    return build(
      '文件正被别的程序占用',
      '这个文件现在在 Excel / WPS / 网盘同步里开着。关掉它，再点一次「重试」。',
    );
  }
  if (e is FileSystemException) {
    return build(
      '文件读写失败',
      '确认文件还在原位置、没被改名或移动，并且当前账户有读写权限；然后再试一次。',
    );
  }
  if (_looksLikeFormat(raw)) {
    return build(
      '这个文件的内容对不上表结构',
      '请确认用的是券商导出的对账单 / 交割单，或本软件的模板（第一行是表头）。'
          '不确定时先下载模板，把数据粘进去再导入。',
    );
  }
  if (_looksLikeNetwork(raw)) {
    return build(
      '行情接口没有响应',
      '可能是网络不通或接口临时不可用。已有行情不会被清掉，稍后重试即可；'
          '连续失败时到「数据管理 → 数据体检」看是哪一步缺数据。',
    );
  }
  return build('操作没有完成', '可以直接重试；反复失败时点「复制诊断信息」，把那段文本发给我。');
}

/// 页内错误面板：结论 + 怎么办 + 动作 + 「复制诊断信息」。
class ErrorPanel extends StatelessWidget {
  const ErrorPanel({
    super.key,
    required this.error,
    this.appControllerHint,
    this.retry,
    this.compact = false,
  });

  /// 原始异常（推荐）；已经是 [UiError] 时直接用。
  final Object? error;

  /// 保留参数位，便于后续按控制器状态细化话术（当前未使用）。
  final String? appControllerHint;
  final VoidCallback? retry;

  /// 紧凑模式：嵌在小卡片里时用，不画外框。
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ui = error is UiError ? error! as UiError : mapError(error, retry: retry);
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Icon(Icons.error_outline, size: 18, color: cs.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ui.what,
                style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700, color: cs.error),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(ui.hint, style: tt.bodySmall),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final a in ui.actions)
              FilledButton.tonal(
                onPressed: a.onPressed,
                child: Text(a.label),
              ),
            if ((ui.details ?? '').isNotEmpty)
              TextButton.icon(
                key: const Key('error-copy-details'),
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: ui.details!));
                  if (context.mounted) showTopToast(context, '已复制诊断信息');
                },
                icon: const Icon(Icons.copy_all_outlined, size: 16),
                label: const Text('复制诊断信息'),
              ),
          ],
        ),
      ],
    );
    // v1.3 UI-07（需求 5.1）：错误出现时让读屏主动播报；compact 与普通分支都包，Key 仍在 Container 上。
    if (compact) {
      return Semantics(liveRegion: true, container: true, child: body);
    }
    return Semantics(
      liveRegion: true,
      container: true,
      child: Container(
        key: const Key('error-panel'),
        width: double.infinity,
        padding: const EdgeInsets.all(V2Space.md),
        decoration: BoxDecoration(
          color: cs.errorContainer.withValues(alpha: 0.28),
          borderRadius: BorderRadius.circular(V2Radius.md),
        ),
        child: body,
      ),
    );
  }
}

/// 居中版（整页加载失败时用）：`ErrorPanel` + 垂直居中留白。
class CenteredErrorPanel extends StatelessWidget {
  const CenteredErrorPanel({super.key, required this.error, this.retry});

  final Object? error;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ErrorPanel(error: error, retry: retry),
        ),
      ),
    );
  }
}

String _rawMessage(Object e) {
  if (e is FileSystemException) return '${e.message} ${e.osError?.message ?? ''}';
  return e.toString();
}

bool _looksLikeFormat(String s) {
  const keys = <String>['格式', 'xlsx', 'xls', 'Excel', 'excel', '列', '表头', '解析', 'CSV', 'csv'];
  return keys.any(s.contains);
}

bool _looksLikeNetwork(String s) {
  const keys = <String>['SocketException', 'HTTP', 'http', '接口', '行情', 'Timeout', '超时', '连接'];
  return keys.any(s.contains);
}
