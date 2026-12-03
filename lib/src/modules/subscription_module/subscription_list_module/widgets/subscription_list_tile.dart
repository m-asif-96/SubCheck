import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:sub_check/src/core/common/main_app_controller/main_app_controller.dart';
import 'package:sub_check/src/core/constants/app_colors.dart';
import 'package:sub_check/src/core/models/subscription_model.dart';
import 'package:sub_check/src/core/utils/currency_formatter.dart';
import 'package:sub_check/src/core/utils/custom_widgets/brand_avatar.dart';
import 'package:sub_check/src/core/utils/custom_widgets/custom_card.dart';

class SubscriptionListTile extends StatelessWidget {
  final SubscriptionModel subscription;
  final VoidCallback onTap;
  final VoidCallback onToggleStatus;
  final VoidCallback onDelete;
  final VoidCallback? onMarkPaid;

  const SubscriptionListTile({
    super.key,
    required this.subscription,
    required this.onTap,
    required this.onToggleStatus,
    required this.onDelete,
    this.onMarkPaid,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String targetCurrency = 'USD';
    String targetSymbol = '\$';
    if (Get.isRegistered<MainAppController>()) {
      final mainApp = Get.find<MainAppController>();
      targetCurrency = mainApp.currency.value;
      targetSymbol = mainApp.currencySymbol.value;
    }
    final isDifferentCurrency = subscription.currency.toUpperCase() != targetCurrency.toUpperCase();
    final monthlyDisplay = isDifferentCurrency
        ? '≈ $targetSymbol${subscription.monthlyEquivalentIn(targetCurrency).toStringAsFixed(2)}/mo'
        : '≈ ${subscription.currencySymbol}${subscription.monthlyEquivalent.toStringAsFixed(2)}/mo';

    return Dismissible(
      key: Key('sub_${subscription.id}'),
      direction: onMarkPaid != null ? DismissDirection.horizontal : DismissDirection.endToStart,
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.accent,
          borderRadius: BorderRadius.circular(18),
        ),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 22),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline_rounded, color: Colors.white, size: 24),
            SizedBox(width: 8),
            Text(
              'Mark as Paid',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
      secondaryBackground: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: AppColors.danger,
          borderRadius: BorderRadius.circular(18),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 22),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24),
            SizedBox(width: 6),
            Text(
              'Delete',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          onMarkPaid?.call();
          return false;
        }
        return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(
              'Delete Subscription?',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary,
              ),
            ),
            content: Text(
              'Are you sure you want to delete "${subscription.name}"? This action cannot be undone.',
              style: TextStyle(
                fontSize: 14,
                color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(
                  'Cancel',
                  style: TextStyle(
                    color: isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  elevation: 0,
                ),
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Delete'),
              ),
            ],
          ),
        );
      },
      onDismissed: (direction) => onDelete(),
      child: CustomCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
        margin: const EdgeInsets.only(bottom: 12),
        borderRadius: 18,
        child: Row(
          children: [
            // Brand Logo / Icon
            Opacity(
              opacity: subscription.isActive ? 1.0 : 0.45,
              child: BrandAvatar(
                name: subscription.name,
                category: subscription.category,
                brandColorHex: subscription.brandColorHex,
                size: 48,
              ),
            ),
            const SizedBox(width: 14),

            // Name, Category & Status Tag
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subscription.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: subscription.isActive
                                ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
                                : (isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary),
                            decoration: subscription.isActive ? null : TextDecoration.lineThrough,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      if (!subscription.isActive) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.darkSurfaceSecondary : AppColors.lightSurfaceSecondary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            'Paused',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subscription.isOverdue
                        ? '${subscription.category.label} • Overdue (${subscription.daysUntilPayment.abs()}d ago)'
                        : '${subscription.category.label} • Renews ${CurrencyFormatter.formatShortDate(subscription.nextPaymentDate)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: subscription.isOverdue
                          ? AppColors.danger
                          : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            // Price & Monthly Equivalent Calculation
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Actual Billed Price
                Text(
                  '${subscription.currencySymbol}${subscription.price.toStringAsFixed(2)} / ${subscription.billingCycle.shortLabel}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: subscription.isActive
                        ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
                        : (isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary),
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),

                // Monthly Equivalent (Prominent Pill)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: subscription.isActive
                        ? AppColors.primary.withValues(alpha: 0.1)
                        : (isDark ? AppColors.darkSurfaceSecondary : AppColors.lightSurfaceSecondary),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    monthlyDisplay,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: subscription.isActive
                          ? AppColors.primary
                          : (isDark ? AppColors.darkTextTertiary : AppColors.lightTextTertiary),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
