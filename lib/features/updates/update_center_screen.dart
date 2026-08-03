import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../ui/ui.dart';
import 'capability_store.dart';

class UpdateCenterScreen extends StatelessWidget {
  const UpdateCenterScreen({
    required this.capabilityStore,
    required this.onReceiveUpdate,
    super.key,
  });

  final CapabilityStore capabilityStore;
  final VoidCallback onReceiveUpdate;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: capabilityStore,
      builder: (BuildContext context, Widget? child) {
        final InstalledCapabilityPack? installed = capabilityStore.installed;
        return SingleChildScrollView(
          padding: EdgeInsets.all(
            MediaQuery.sizeOf(context).width < 600
                ? QrxSpacing.sm
                : QrxSpacing.lg,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: QrxPane(
                children: <Widget>[
                  _ShellPanel(onReceiveUpdate: onReceiveUpdate),
                  if (installed == null)
                    QrxPanel(
                      title: '能力包',
                      subtitle: '未安装',
                      leadingIcon: Icons.extension_outlined,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: onReceiveUpdate,
                          icon: const Icon(Icons.qr_code_scanner_rounded),
                          label: const Text('接收能力包'),
                        ),
                      ),
                    )
                  else ...<Widget>[
                    QrxCapabilityPackEntry(
                      name: installed.name,
                      version: installed.version,
                      publisher: installed.publisher,
                      description: installed.notice,
                      trust: installed.requiresRiskWarning
                          ? QrxCapabilityTrust.unsigned
                          : QrxCapabilityTrust.official,
                    ),
                    QrxPanel(
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'SHA-256',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.labelMedium,
                                ),
                                const SizedBox(height: QrxSpacing.xxs),
                                SelectableText(
                                  installed.sha256,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: QrxSpacing.md),
                          OutlinedButton.icon(
                            onPressed: () => _confirmRemove(context),
                            icon: const Icon(Icons.delete_outline_rounded),
                            label: const Text('卸载'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmRemove(BuildContext context) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('卸载能力包'),
        content: const Text('快捷文本与本地公告将被移除。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('卸载'),
          ),
        ],
      ),
    );
    if (confirmed == true) await capabilityStore.remove();
  }
}

class _ShellPanel extends StatelessWidget {
  const _ShellPanel({required this.onReceiveUpdate});

  final VoidCallback onReceiveUpdate;

  @override
  Widget build(BuildContext context) {
    return QrxPanel(
      title: '应用外壳',
      subtitle: 'Android APK / 桌面安装包',
      leadingIcon: Icons.apps_rounded,
      trailing: const QrxStatusBadge(
        label: '需系统验签',
        tone: QrxStatusTone.warning,
        icon: Icons.gpp_maybe_outlined,
      ),
      child: FutureBuilder<PackageInfo>(
        future: PackageInfo.fromPlatform(),
        builder: (BuildContext context, AsyncSnapshot<PackageInfo> snapshot) {
          final String version = snapshot.hasData
              ? '${snapshot.data!.version}+${snapshot.data!.buildNumber}'
              : '读取中';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const QrxCapabilityRiskNotice(trust: QrxCapabilityTrust.unsigned),
              const SizedBox(height: QrxSpacing.md),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final Widget versionLabel = Text(
                    '当前版本  $version',
                    style: Theme.of(context).textTheme.titleMedium,
                  );
                  final Widget receiveButton = FilledButton.icon(
                    onPressed: onReceiveUpdate,
                    icon: const Icon(Icons.qr_code_scanner_rounded),
                    label: const Text('接收离线更新'),
                  );
                  if (constraints.maxWidth < 430) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        versionLabel,
                        const SizedBox(height: QrxSpacing.sm),
                        receiveButton,
                      ],
                    );
                  }
                  return Row(
                    children: <Widget>[
                      Expanded(child: versionLabel),
                      receiveButton,
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
