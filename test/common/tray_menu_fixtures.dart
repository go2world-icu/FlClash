part of 'tray_menu_test.dart';

const _proxyGroup = Group(
  name: 'Proxy',
  type: GroupType.Selector,
  all: [
    Proxy(name: 'A', type: 'Direct'),
    Proxy(name: 'B', type: 'Direct'),
    Proxy(name: 'C', type: 'Direct'),
  ],
);

HotKeyAction _bind(HotAction action, PhysicalKeyboardKey key) {
  return HotKeyAction(
    action: action,
    key: key.usbHidUsage,
    modifiers: const {KeyboardModifier.control, KeyboardModifier.shift},
  );
}

TrayState _trayState({
  bool isStart = false,
  bool tunEnable = false,
  bool systemProxy = false,
  bool autoLaunch = false,
  bool showTrayTitle = false,
  bool monochromeTrayIcon = false,
  bool developerBuild = false,
  Mode mode = Mode.rule,
  List<Group> groups = const [],
  Map<String, String> selectedNames = const {},
  Map<HotAction, HotKeyAction> hotKeys = const {},
}) {
  return TrayState(
    mode: mode,
    port: 7890,
    autoLaunch: autoLaunch,
    systemProxy: systemProxy,
    tunEnable: tunEnable,
    tunActive: tunEnable,
    isStart: isStart,
    groups: groups,
    selectedNames: selectedNames,
    showTrayTitle: showTrayTitle,
    monochromeTrayIcon: monochromeTrayIcon,
    developerBuild: developerBuild,
    hotKeys: hotKeys,
  );
}

Map<String, Object?> _describe(TrayItem item) {
  return {
    'id': item.id,
    'type': item.kind.name,
    'label': item.label,
    if (item.detail != null) 'detail': item.detail,
    'enabled': item.enabled,
    'checked': item.checked,
    'items': item.items.map(_describe).toList(),
  };
}

List<Map<String, Object?>> _items(TrayContent? content) {
  return content?.menu.map(_describe).toList() ?? const [];
}

Map<String, Object?> _item(TrayContent? content, String label) {
  return _items(content).firstWhere((item) => item['label'] == label);
}

List<String> _labels(TrayContent? content) {
  return _items(
    content,
  ).map((item) => item['label']).whereType<String>().toList();
}
