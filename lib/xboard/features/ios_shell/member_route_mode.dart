import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/xboard/adapter/flclash_gateway.dart';

String? memberAutomaticGlobalProxy(List<Group> groups) {
  final global = groups.getGroup(GroupName.GLOBAL.name);
  if (global == null) return null;
  for (final type in [GroupType.URLTest, GroupType.Fallback]) {
    for (final proxy in global.all) {
      if (groups.getGroup(proxy.name)?.type == type) return proxy.name;
    }
  }
  return null;
}

Future<void> selectMemberAutomaticGlobalProxy(
  FlClashGateway gateway,
  List<Group> groups,
) async {
  final name = memberAutomaticGlobalProxy(groups);
  if (name == null) return;
  await gateway.selectProxy(groupName: GroupName.GLOBAL.name, proxyName: name);
}
