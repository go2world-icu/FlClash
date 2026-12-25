import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/core/ios_lifecycle.dart';
import 'package:fl_clash/core/core.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final memberUsesIosTunnelProvider = Provider<bool>((ref) => system.isIOS);

final memberConnectionStatusProvider = Provider<String>((ref) {
  if (ref.watch(memberUsesIosTunnelProvider)) {
    return ref.watch(iosTunnelStatusProvider);
  }
  if (!ref.watch(isStartProvider)) return 'disconnected';
  return switch (ref.watch(coreStatusProvider)) {
    CoreStatus.connected => 'connected',
    CoreStatus.connecting => 'connecting',
    CoreStatus.disconnected => 'reasserting',
  };
});

typedef MemberCoreHealth = ({bool channelReady, bool coreReady});

final memberCoreHealthProvider = FutureProvider<MemberCoreHealth>((ref) async {
  if (ref.watch(memberUsesIosTunnelProvider)) {
    final channel = await ref.refresh(iosCoreChannelProvider.future);
    if (!channel) return (channelReady: false, coreReady: false);
    final state = await ref.refresh(iosCoreBootProvider.future);
    return (
      channelReady: channel,
      coreReady: state?.booted == true && state?.tunStarted == true,
    );
  }
  final connected = ref.watch(memberConnectionStatusProvider) == 'connected';
  if (!connected) return (channelReady: false, coreReady: false);
  try {
    return (
      channelReady: true,
      coreReady:
          (await ref.read(coreHandlerProvider).api.engineStatus()).state ==
          EngineState.running,
    );
  } catch (_) {
    return (channelReady: false, coreReady: false);
  }
});
