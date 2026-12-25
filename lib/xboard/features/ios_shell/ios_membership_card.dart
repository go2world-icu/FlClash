part of 'ios_home_tab.dart';

class IosMembershipCard extends ConsumerWidget {
  const IosMembershipCard({super.key, this.showDetails = false});

  final bool showDetails;

  Future<void> _renew(BuildContext context, Uri website) async {
    try {
      if (await launchUrl(website, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    if (context.mounted) {
      dialogs.showBanner(
        context.iosMemberStrings.openWebsiteFailed,
        level: BannerLevel.error,
      );
    }
  }

  Widget _membershipDetails(
    BuildContext context,
    DomainSubscription? plan,
    bool active,
    String label,
    Uri? website,
    DateTime? syncedAt,
    DateFormat dateFormat,
  ) {
    final strings = context.iosMemberStrings;
    final expiry = plan?.expiredAt;
    final details = <(String, String)>[
      if (plan != null && plan.transferLimit > 0)
        (
          strings.usedDataLabel,
          '${plan.formattedUsedTraffic} / ${plan.formattedTotalTraffic}',
        ),
      if (expiry != null)
        (strings.expiryDate, dateFormat.format(expiry.toLocal())),
      if (syncedAt != null)
        (
          strings.latestConfigSync,
          dateFormat.add_jm().format(syncedAt.toLocal()),
        ),
    ];
    return Card(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan?.planName?.isNotEmpty == true
                      ? plan!.planName!
                      : strings.membership,
                  style: AppTextStyle.headline.of(context),
                ),
              ),
              if (website != null)
                TextButton.icon(
                  onPressed: () => _renew(context, website),
                  icon: const GlyphIcon(AppGlyphs.openExternal),
                  label: Text(strings.renewedOnWebsite),
                ),
            ],
          ),
          if (plan == null || !active)
            Text(label, style: AppTextStyle.footnote.of(context)),
          for (final (index, (title, value)) in details.indexed) ...[
            if (index > 0) const Divider(height: 1),
            _DetailRow(label: title, value: value),
          ],
        ],
      ),
    );
  }

  List<Widget> _traffic(BuildContext context, DomainSubscription plan) {
    final strings = context.iosMemberStrings;
    final colors = context.colorScheme;
    return [
      const SizedBox(height: 10),
      Text(strings.remainingData, style: AppTextStyle.footnote.of(context)),
      Row(
        children: [
          Expanded(
            child: Text(
              plan.formattedRemainingTraffic,
              style: AppTextStyle.title1.of(context, emphasized: true),
            ),
          ),
          Text(
            strings.total(plan.formattedTotalTraffic),
            style: AppTextStyle.footnote.of(context),
          ),
        ],
      ),
      const SizedBox(height: 6),
      Semantics(
        label: strings.remainingData,
        value: plan.formattedRemainingTraffic,
        child: LayoutBuilder(
          builder: (_, constraints) => Container(
            height: 5,
            decoration: ShapeDecoration(
              color: colors.surfaceContainerHighest,
              shape: AppShape.full,
            ),
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              width: constraints.maxWidth * (1 - plan.usagePercentage / 100),
              decoration: ShapeDecoration(
                color: colors.primary,
                shape: AppShape.full,
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 4),
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(subscriptionInfoProvider);
    final user = ref.watch(userInfoProvider);
    final colors = context.colorScheme;
    final active = hasActiveIosPlan(plan, user);
    final expiry = plan?.expiredAt;
    final days = plan?.daysRemaining;
    final strings = context.iosMemberStrings;
    final nearExpiry = days != null && days < 10;
    final website = ref.watch(iosMembershipWebsiteProvider);
    final offerRenewal =
        website != null &&
        user?.banned != true &&
        (showDetails ||
            !active ||
            nearExpiry ||
            (plan?.usagePercentage ?? 0) >= 80);
    final syncedAt = showDetails
        ? ref.watch(
            iosManagedProfileProvider.select(
              (state) => state.asData?.value?.lastUpdateDate,
            ),
          )
        : null;
    final label = switch (plan) {
      _ when user?.banned == true => context.iosMemberStrings.accountRestricted,
      null => xboardL10n.xboardNoSubscriptionInfo,
      _ when plan.isExpired => xboardL10n.subscriptionExpired,
      _ when plan.transferLimit > 0 && plan.isTrafficExhausted =>
        xboardL10n.subscriptionTrafficExhausted,
      _ when active && nearExpiry => strings.daysRemaining(days),
      _ when active => xboardL10n.subscriptionValid,
      _ => xboardL10n.subscriptionNoSubscription,
    };
    final dateFormat = DateFormat.yMMMd(
      Localizations.localeOf(context).languageCode,
    );
    if (showDetails) {
      return _membershipDetails(
        context,
        plan,
        active,
        label,
        offerRenewal ? website : null,
        syncedAt,
        dateFormat,
      );
    }
    return Card(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan?.planName?.isNotEmpty == true
                      ? plan!.planName!
                      : strings.membership,
                  style: AppTextStyle.headline.of(context),
                ),
              ),
              DecoratedBox(
                decoration: ShapeDecoration(
                  color: active
                      ? IosMemberColors.badge
                      : colors.surfaceContainerHighest,
                  shape: AppShape.full,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  child: Text(
                    label,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(
                          color: active
                              ? IosMemberColors.foreground
                              : colors.onSurfaceVariant,
                        ),
                  ),
                ),
              ),
            ],
          ),
          if (plan != null && plan.transferLimit > 0) ...[
            ..._traffic(context, plan),
          ],
          if (expiry != null || offerRenewal)
            Row(
              children: [
                Expanded(
                  child: Text(
                    expiry == null
                        ? ''
                        : strings.expiresOn(
                            dateFormat.format(expiry.toLocal()),
                          ),
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
                if (offerRenewal)
                  TextButton.icon(
                    onPressed: () => _renew(context, website),
                    icon: const GlyphIcon(AppGlyphs.openExternal),
                    label: Text(strings.renewedOnWebsite),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: AppTextStyle.subheadline
                .of(context)
                .copyWith(color: context.colorScheme.onSurfaceVariant),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTextStyle.subheadline.of(context, emphasized: true),
          ),
        ),
      ],
    ),
  );
}
