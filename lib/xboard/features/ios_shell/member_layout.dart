import 'package:fl_clash/common/common.dart';
import 'package:flutter/widgets.dart';

BoxConstraints get memberPageConstraints => system.isDesktop
    ? const BoxConstraints()
    : const BoxConstraints(maxWidth: 720);

class MemberColumns extends StatelessWidget {
  const MemberColumns({
    super.key,
    required this.primary,
    required this.secondary,
  });

  final List<Widget> primary;
  final List<Widget> secondary;

  @override
  Widget build(BuildContext context) {
    Widget stack(List<Widget> children) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 880 ||
            MediaQuery.textScalerOf(context).scale(16) > 21) {
          return stack([...primary, const SizedBox(height: 12), ...secondary]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: stack(primary)),
            const SizedBox(width: 16),
            Expanded(child: stack(secondary)),
          ],
        );
      },
    );
  }
}
