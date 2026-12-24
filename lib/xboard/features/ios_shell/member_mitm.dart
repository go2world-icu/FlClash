// Adapted from upstream 3bd22c49. Use its standalone certificate sheet after the next merge.
import 'dart:async';
import 'dart:convert';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/mitm_trust.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/action.dart';
import 'package:fl_clash/providers/app.dart';
import 'package:fl_clash/providers/config.dart';
import 'package:fl_clash/providers/mitm.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/widgets/widgets.dart';
import 'package:fl_clash/xboard/l10n/xboard_strings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

String? _mitmTrustLabel(
  AppLocalizations appLocalizations,
  AsyncValue<MitmTrustCheck> trust,
) {
  if (trust.hasError) {
    return appLocalizations.unknown;
  }
  return switch (trust.value?.trust) {
    MitmTrust.ready => appLocalizations.mitmTrustReady,
    MitmTrust.untrusted => appLocalizations.mitmTrustUntrusted,
    MitmTrust.notInstalled => appLocalizations.mitmTrustNotInstalled,
    MitmTrust.notGenerated => xboardL10n.mitmTrustNotGenerated,
    null => null,
  };
}

class MemberCertificateItem extends ConsumerWidget {
  const MemberCertificateItem({super.key, required this.isAndroid});

  final bool isAndroid;

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    final appLocalizations = context.appLocalizations;
    final ca = ref.read(mitmCaProvider.future);
    final read = await globalState.safeRun(
      () async => (await ca,),
      title: xboardL10n.certificate,
      silence: false,
    );
    if (read == null || !context.mounted) {
      return;
    }
    if (read.$1 == null) {
      if (!await _confirmGenerate(context)) {
        return;
      }
      if (!context.mounted) return;
      final generated = await globalState.loadingRun(
        () async {
          if (await ref.read(mitmCaProvider.future) == null &&
              context.mounted) {
            await ref.read(mitmCaProvider.notifier).generate();
          }
          return true;
        },
        tag: LoadingTag.mitm,
        title: appLocalizations.generateCertificate,
      );
      if (generated != true) return;
    }
    if (context.mounted) {
      await showSheet<void>(
        context: context,
        builder: (_) => _CertificateSheet(isAndroid: isAndroid),
      );
    }
  }

  Future<bool> _confirmGenerate(BuildContext context) async {
    final appLocalizations = context.appLocalizations;
    final confirmed = await dialogs.showMessage(
      title: appLocalizations.generateCertificate,
      message: TextSpan(text: xboardL10n.mitmNoCertificateTip),
      confirmText: xboardL10n.generate,
    );
    return confirmed == true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appLocalizations = context.appLocalizations;
    final status = _mitmTrustLabel(
      appLocalizations,
      ref.watch(mitmTrustStateProvider),
    );
    return ListItem(
      leading: const GlyphIcon(AppGlyphs.certificate),
      title: Text(xboardL10n.certificate),
      subtitle: status == null ? null : Text(status),
      trailing: const GlyphIcon(Glyphs.chevronForward),
      onTap: () => _open(context, ref),
    );
  }
}

class _CertificateSheet extends ConsumerStatefulWidget {
  const _CertificateSheet({required this.isAndroid});

  final bool isAndroid;

  @override
  ConsumerState<_CertificateSheet> createState() => _CertificateSheetState();
}

class _CertificateSheetState extends ConsumerState<_CertificateSheet>
    with RouteSettledMixin<_CertificateSheet> {
  late final AppLifecycleListener _lifecycle;

  bool get isAndroid => widget.isAndroid;

  @override
  void initState() {
    super.initState();
    // The user may come back from installing the certificate in Settings.
    _lifecycle = AppLifecycleListener(onResume: _checkTrust);
  }

  @override
  void didSettleRoute() => unawaited(
    whenNothingAnimates().then((_) {
      if (mounted) {
        _checkTrust();
      }
    }),
  );

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _checkTrust() {
    unawaited(ref.read(mitmTrustStateProvider.notifier).refresh());
  }

  String? _certificateTip(
    AppLocalizations appLocalizations, {
    required bool canTrust,
    required MitmTrustCheck? check,
  }) {
    if (!canTrust) {
      return appLocalizations.mitmCertificateExportTip;
    }
    if (isAndroid) {
      return check?.systemStore == true
          ? null
          : appLocalizations.mitmCertificateAndroidReadyTip;
    }
    if (check?.trust == MitmTrust.ready) {
      return null;
    }
    final lines = [
      if (check?.certutilInstall case final command?)
        appLocalizations.mitmCertutilMissing(command)
      else if (check?.missingStores case final stores? when stores.isNotEmpty)
        appLocalizations.mitmMissingStores(stores.toSet().join(', ')),
      if (check?.untrustedStores case final stores? when stores.isNotEmpty)
        appLocalizations.mitmUntrustedStores(stores.toSet().join(', ')),
      if (system.isLinux) appLocalizations.mitmCertificateLinuxTip,
    ];
    return lines.isEmpty ? null : lines.join('\n');
  }

  Future<void> _confirmRemove(
    BuildContext context,
    MitmCertificate certificate,
  ) async {
    final appLocalizations = context.appLocalizations;
    final remove = await dialogs.showMessage(
      title: appLocalizations.removeCertificate,
      message: TextSpan(text: certificate.subject),
      confirmText: appLocalizations.removeCertificate,
      destructive: true,
    );
    if (remove == true && context.mounted) {
      await _remove(context, ref, certificate);
    }
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    MitmCertificate certificate,
  ) async {
    final appLocalizations = context.appLocalizations;
    final systemAction = ref.read(systemActionProvider.notifier);
    final outcome = await globalState.loadingRun<MitmRemoveOutcome?>(
      ref.read(mitmTrustStateProvider.notifier).remove,
      tag: LoadingTag.mitm,
      title: appLocalizations.removeCertificate,
    );
    if (!context.mounted) {
      return;
    }
    switch (outcome) {
      case MitmRemoveOutcome.removed:
        dialogs.showBanner(
          appLocalizations.removeCertificateSuccess,
          level: BannerLevel.success,
        );
      case MitmRemoveOutcome.userStore:
        final open = await dialogs.showMessage(
          title: appLocalizations.mitmRemoveInSettings,
          message: TextSpan(
            text: appLocalizations.mitmRemoveUserCertificateTip(
              certificate.subject,
            ),
          ),
          confirmText: appLocalizations.openSettings,
        );
        if (open == true) {
          await systemAction.openCertificateSettings(userCredentials: true);
        }
      case MitmRemoveOutcome.needsRoot:
        await dialogs.showAlert(
          title: appLocalizations.mitmCannotRemove,
          message: TextSpan(
            text: appLocalizations.mitmRemoveSystemCertificateTip,
          ),
        );
      case MitmRemoveOutcome.failed:
        dialogs.showBanner(
          appLocalizations.mitmSystemStoreRemoveFailed,
          level: BannerLevel.error,
        );
      case null:
        break;
    }
  }

  Future<bool> _confirmAndroidInstall(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final appLocalizations = context.appLocalizations;
    await ref.read(mitmTrustStateProvider.notifier).refresh();
    final root = ref.read(mitmTrustStateProvider).value?.rootAvailable == true;
    final res = await dialogs.showMessage(
      title: appLocalizations.installCertificate,
      message: TextSpan(
        text: root
            ? appLocalizations.mitmInstallSystemCaTip
            : appLocalizations.mitmInstallUserCaTip,
      ),
      confirmText: appLocalizations.installCertificate,
    );
    return res == true;
  }

  Future<void> _install(
    BuildContext context,
    WidgetRef ref, {
    bool confirm = true,
  }) async {
    if (isAndroid && confirm && !await _confirmAndroidInstall(context, ref)) {
      return;
    }
    if (!context.mounted) {
      return;
    }
    final appLocalizations = context.appLocalizations;
    final trust = ref.read(mitmTrustStateProvider.notifier);
    final systemAction = ref.read(systemActionProvider.notifier);
    final outcome = await globalState.loadingRun<MitmInstallOutcome?>(
      trust.install,
      tag: LoadingTag.mitm,
      title: appLocalizations.installCertificate,
    );
    if (!context.mounted) {
      return;
    }
    final check = ref.read(mitmTrustStateProvider).value;
    switch (outcome) {
      // Only su installs straight away on Android.
      case MitmInstallOutcome.installed
          when isAndroid && check?.systemStore != true:
        await dialogs.showAlert(
          message: TextSpan(text: appLocalizations.mitmRootPendingReboot),
        );
      case MitmInstallOutcome.untilReboot:
        await dialogs.showAlert(
          message: TextSpan(text: appLocalizations.mitmRootUntilReboot),
        );
      case MitmInstallOutcome.installed when check?.trust == MitmTrust.ready:
        dialogs.showBanner(
          appLocalizations.installCertificateSuccess,
          level: BannerLevel.success,
        );
      case MitmInstallOutcome.saved:
        final ca = ref.read(mitmCaProvider).value;
        final open = await dialogs.showMessage(
          title: appLocalizations.installCertificate,
          message: TextSpan(
            text: appLocalizations.mitmCertificateSavedTip(
              ca == null ? mitmCertificateFileName : mitmSavedFileName(ca),
            ),
          ),
          confirmText: appLocalizations.openSettings,
        );
        if (open == true) {
          await systemAction.openCertificateSettings();
        }
      case MitmInstallOutcome.installed || MitmInstallOutcome.prompted || null:
        break;
    }
  }

  Future<void> _export(
    BuildContext context,
    MitmCertificate certificate,
  ) async {
    final appLocalizations = context.appLocalizations;
    final res = await globalState.safeRun<bool>(() async {
      final uri = await picker.saveFile(
        mitmCertificateFileName,
        utf8.encode(certificate.pem),
      );
      return uri != null;
    }, title: appLocalizations.exportCertificate);
    if (res == true && context.mounted) {
      dialogs.showBanner(
        appLocalizations.exportSuccess,
        level: BannerLevel.success,
      );
    }
  }

  Future<void> _regenerate(
    BuildContext context,
    WidgetRef ref, {
    required MitmCertificate old,
    required bool canTrust,
  }) async {
    final appLocalizations = context.appLocalizations;
    final systemAction = ref.read(systemActionProvider.notifier);
    final systemStore =
        ref.read(mitmTrustStateProvider).value?.systemStore == true;
    final res = await dialogs.showMessage(
      title: appLocalizations.regenerateCertificate,
      message: TextSpan(text: appLocalizations.regenerateCertificateTip),
      destructive: true,
    );
    if (res != true || !context.mounted) {
      return;
    }
    final removed = await globalState.loadingRun<bool>(
      ref.read(mitmTrustStateProvider.notifier).regenerate,
      tag: LoadingTag.mitm,
      title: appLocalizations.regenerateCertificate,
    );
    if (removed == null || !context.mounted) {
      return;
    }
    if (!removed) {
      if (isAndroid &&
          systemStore &&
          !await ref.read(rootAccessProvider.future)) {
        await dialogs.showAlert(
          message: TextSpan(
            text: appLocalizations.mitmOldSystemCertificateLeftTip(old.subject),
          ),
        );
        return;
      }
      if (!context.mounted) {
        return;
      }
      if (isAndroid) {
        final open = await dialogs.showMessage(
          message: TextSpan(
            text: appLocalizations.mitmRemoveOldCertificateTip(old.subject),
          ),
          confirmText: appLocalizations.openSettings,
        );
        if (open == true) {
          await systemAction.openCertificateSettings(userCredentials: true);
        }
        return;
      }
      await dialogs.showAlert(
        message: TextSpan(
          text: appLocalizations.mitmOldCertificateLeftTip(old.subject),
        ),
      );
    }
    if (canTrust && (!isAndroid || systemStore) && context.mounted) {
      await _install(context, ref, confirm: false);
    }
  }

  Widget _status(BuildContext context, AsyncValue<MitmTrustCheck> trust) {
    final colorScheme = context.colorScheme;
    final appLocalizations = context.appLocalizations;
    final color = switch (trust) {
      AsyncValue(hasError: true) => colorScheme.error,
      AsyncValue(
        value: MitmTrustCheck(
          trust: MitmTrust.notInstalled || MitmTrust.untrusted,
        ),
      ) =>
        colorScheme.warning,
      _ => null,
    };
    return ListItem(
      title: Text(appLocalizations.status),
      trailing: Text(
        _mitmTrustLabel(appLocalizations, trust) ??
            appLocalizations.mitmTrustChecking,
        style: context.listValueStyle.copyWith(color: color),
      ),
    );
  }

  List<Widget> _certificateSections(
    BuildContext context,
    MitmCertificate certificate,
    AsyncValue<MitmTrustCheck> trust, {
    required bool canTrust,
  }) {
    final appLocalizations = context.appLocalizations;
    final danger = TextStyle(color: context.colorScheme.error);
    final installable = switch (trust.value) {
      MitmTrustCheck(trust: MitmTrust.notInstalled || MitmTrust.untrusted) =>
        canTrust,
      MitmTrustCheck(
        trust: MitmTrust.ready,
        systemStore: false,
        rootAvailable: true,
      ) =>
        canTrust,
      _ => false,
    };
    final removable =
        canTrust &&
        switch (trust.value?.trust) {
          MitmTrust.ready || MitmTrust.untrusted => true,
          _ => false,
        };
    return [
      generateSection(items: [_status(context, trust)]),
      generateSection(
        items: [
          ListItem(
            title: Text(certificate.subject),
            subtitle: Text(
              appLocalizations.validUntil(certificate.notAfter.show),
            ),
          ),
          ListItem(
            title: const Text('SHA-256'),
            subtitle: Text(
              certificate.fingerprint,
              style: AppTextStyle.footnote.of(context).toJetBrainsMono,
            ),
          ),
        ],
      ),
      generateSection(
        items: [
          if (installable)
            ListItem(
              title: Text(appLocalizations.installCertificate),
              onTap: () => _install(context, ref),
            ),
          ListItem(
            title: Text(appLocalizations.exportCertificate),
            onTap: () => _export(context, certificate),
          ),
        ],
      ),
      generateSection(
        items: [
          if (removable)
            ListItem(
              title: Text(appLocalizations.removeCertificate, style: danger),
              onTap: () => _confirmRemove(context, certificate),
            ),
          ListItem(
            title: Text(appLocalizations.regenerateCertificate, style: danger),
            onTap: () =>
                _regenerate(context, ref, old: certificate, canTrust: canTrust),
          ),
        ],
        footer: _certificateTip(
          appLocalizations,
          canTrust: canTrust,
          check: trust.value,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(mitmCaProvider);
    final certificate = state.value;
    final canTrust =
        ref.watch(mitmTrustStoreProvider) != null &&
        !ref.watch(safeModeProvider);
    final trust = ref.watch(mitmTrustStateProvider);
    return Scaffold(
      title: xboardL10n.certificate,
      isLoading: ref.watch(loadingProvider(LoadingTag.mitm)),
      body: NullStatusSwitcher(
        isLoading: state.isLoading && !state.hasValue,
        child: ListView(
          shrinkWrap: true,
          children: [
            if (certificate != null)
              ..._certificateSections(
                context,
                certificate,
                trust,
                canTrust: canTrust,
              ),
          ],
        ),
      ),
    );
  }
}

void _updateMitm(WidgetRef ref, Mitm Function(Mitm) update) {
  ref
      .read(patchClashConfigProvider.notifier)
      .update((state) => state.copyWith(mitm: update(state.mitm)));
}

ConfigWriter<T> _mitmWriter<T>(Mitm Function(Mitm, T) update) {
  return (ref, value) => _updateMitm(ref, (state) => update(state, value));
}

class MemberMitmOptions extends StatelessWidget {
  const MemberMitmOptions({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      title: context.appLocalizations.options,
      body: ListView(
        padding: context.listInsets.page().copyWith(
          top: context.sectionsTopPadding,
          bottom: 16 + context.bottomInset,
        ),
        children: [
          generateSection(
            items: [
              ConfigToggleItem(
                title: (l) => l.skipServerCertVerify,
                selector: patchClashConfigProvider.select(
                  (state) => state.mitm.skipServerCertVerify,
                ),
                onChanged: _mitmWriter(
                  (state, value) => state.copyWith(skipServerCertVerify: value),
                ),
              ),
              ConfigToggleItem(
                title: (l) => l.blockQuic,
                selector: patchClashConfigProvider.select(
                  (state) => state.mitm.autoQuicBlock,
                ),
                onChanged: _mitmWriter(
                  (state, value) => state.copyWith(autoQuicBlock: value),
                ),
              ),
              ConfigToggleItem(
                title: (l) => l.http2,
                selector: patchClashConfigProvider.select(
                  (state) => state.mitm.h2,
                ),
                onChanged: _mitmWriter(
                  (state, value) => state.copyWith(h2: value),
                ),
              ),
              ConfigToggleItem(
                title: (l) => l.decryptUntrusted,
                selector: patchClashConfigProvider.select(
                  (state) => state.mitm.decryptUntrusted,
                ),
                onChanged: _mitmWriter(
                  (state, value) => state.copyWith(decryptUntrusted: value),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
