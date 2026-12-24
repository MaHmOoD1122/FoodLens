import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../services/local_auth_service.dart';
import '../../state.dart';
import '../../theme.dart';

/// Returns true when the signed-in user has active alerts to highlight on the bell icon.
bool hasUserNotifications() {
  final user = LocalAuthService.instance.currentUser;
  final allergyCount =
      app.allUserMeals.where((m) => m.hasAllergyWarning).length;
  final target = user?.targetCalories ?? 0;
  final overTarget = target > 0 && app.totalConsumedToday > target;
  return allergyCount > 0 || overTarget;
}

/// Opens a live notifications & alerts sheet powered by real Supabase/AppState data.
Future<void> showUserNotificationsSheet(BuildContext context) async {
  final user = LocalAuthService.instance.currentUser;
  final allergyMeals =
      app.allUserMeals.where((m) => m.hasAllergyWarning).toList();
  final target = user?.targetCalories ?? 2000;
  final eaten = app.totalConsumedToday;
  final remaining = target - eaten;

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Notifications', style: ts(18, w: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              'Real-time updates from your diary and targets',
              style: ts(12, color: C.sub),
            ),
            const SizedBox(height: 16),
            if (allergyMeals.isNotEmpty)
              _NotifTile(
                icon: LucideIcons.triangleAlert,
                iconColor: C.red,
                tint: C.redTint,
                title:
                    '${allergyMeals.length} allergen warning${allergyMeals.length == 1 ? '' : 's'} logged',
                subtitle: 'Latest: ${allergyMeals.first.title}',
              ),
            if (remaining < 0)
              _NotifTile(
                icon: LucideIcons.flame,
                iconColor: C.orange,
                tint: C.orangeTint,
                title: 'Daily calorie target exceeded',
                subtitle:
                    'You are ${remaining.abs()} kcal over your $target kcal goal today.',
              )
            else
              _NotifTile(
                icon: LucideIcons.target,
                iconColor: C.green,
                tint: C.greenTint,
                title: 'Daily calorie status',
                subtitle:
                    '$eaten / $target kcal logged today · $remaining kcal remaining.',
              ),
            _NotifTile(
              icon: LucideIcons.bell,
              iconColor: C.blue,
              tint: C.blueTint,
              title: (user?.mealReminders ?? true)
                  ? 'Meal reminders active'
                  : 'Meal reminders paused',
              subtitle: (user?.mealReminders ?? true)
                  ? 'You can toggle this anytime in Profile → Preferences.'
                  : 'Enable reminders in Profile → Preferences.',
            ),
            if (user?.doctorName != null && user!.doctorName!.isNotEmpty)
              _NotifTile(
                icon: LucideIcons.stethoscope,
                iconColor: C.green,
                tint: C.greenTint,
                title: 'Connected clinician',
                subtitle:
                    'Dr. ${user.doctorName} (${user.doctorCode ?? 'Active'})',
              ),
          ],
        ),
      ),
    ),
  );
}

class _NotifTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color tint;
  final String title;
  final String subtitle;

  const _NotifTile({
    required this.icon,
    required this.iconColor,
    required this.tint,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: C.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: C.cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: ts(13, w: FontWeight.w700, color: C.text)),
                const SizedBox(height: 2),
                Text(subtitle, style: ts(11.5, color: C.sub)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
