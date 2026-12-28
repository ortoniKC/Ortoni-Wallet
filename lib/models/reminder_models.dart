/// User preferences for opt-in local Android notifications.
class ReminderSettings {
  const ReminderSettings({
    this.billRemindersEnabled = false,
    this.leadDays = 1,
    this.hour = 9,
    this.minute = 0,
    this.monthStartEnabled = false,
    this.monthStartDay = 1,
    this.backupReminderEnabled = false,
    this.backupIntervalDays = 30,
  });

  final bool billRemindersEnabled;

  /// Days before a category's due date to fire (`0` = on due day, `1..3` = days before).
  final int leadDays;
  final int hour;
  final int minute;

  final bool monthStartEnabled;
  final int monthStartDay;

  final bool backupReminderEnabled;
  final int backupIntervalDays;

  bool get anyEnabled =>
      billRemindersEnabled || monthStartEnabled || backupReminderEnabled;

  ReminderSettings copyWith({
    bool? billRemindersEnabled,
    int? leadDays,
    int? hour,
    int? minute,
    bool? monthStartEnabled,
    int? monthStartDay,
    bool? backupReminderEnabled,
    int? backupIntervalDays,
  }) {
    return ReminderSettings(
      billRemindersEnabled: billRemindersEnabled ?? this.billRemindersEnabled,
      leadDays: leadDays ?? this.leadDays,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      monthStartEnabled: monthStartEnabled ?? this.monthStartEnabled,
      monthStartDay: monthStartDay ?? this.monthStartDay,
      backupReminderEnabled:
          backupReminderEnabled ?? this.backupReminderEnabled,
      backupIntervalDays: backupIntervalDays ?? this.backupIntervalDays,
    );
  }

  Map<String, dynamic> toJson() => {
        'billRemindersEnabled': billRemindersEnabled,
        'leadDays': leadDays,
        'hour': hour,
        'minute': minute,
        'monthStartEnabled': monthStartEnabled,
        'monthStartDay': monthStartDay,
        'backupReminderEnabled': backupReminderEnabled,
        'backupIntervalDays': backupIntervalDays,
      };

  factory ReminderSettings.fromJson(Map<String, dynamic> json) {
    final lead = (json['leadDays'] as num?)?.toInt() ?? 1;
    final hour = (json['hour'] as num?)?.toInt() ?? 9;
    final minute = (json['minute'] as num?)?.toInt() ?? 0;
    final monthStartDay = (json['monthStartDay'] as num?)?.toInt() ?? 1;
    final backupInterval = (json['backupIntervalDays'] as num?)?.toInt() ?? 30;

    return ReminderSettings(
      billRemindersEnabled: json['billRemindersEnabled'] as bool? ?? false,
      leadDays: lead.clamp(0, 3),
      hour: hour.clamp(0, 23),
      minute: minute.clamp(0, 59),
      monthStartEnabled: json['monthStartEnabled'] as bool? ?? false,
      monthStartDay: monthStartDay.clamp(1, 28),
      backupReminderEnabled: json['backupReminderEnabled'] as bool? ?? false,
      backupIntervalDays: backupInterval.clamp(7, 90),
    );
  }
}

/// Returns the last valid calendar day of ([year], [month]).
int lastDayOfMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// Clamps a configured [dueDay] (`1..31`) to a valid date inside ([year], [month]).
/// For example, `dueDay: 31` in Feb 2026 resolves to `2026-02-28`, and in Feb 2028 to `2028-02-29`.
DateTime clampDueDate(
  int year,
  int month,
  int dueDay, {
  int hour = 9,
  int minute = 0,
}) {
  final maxDay = lastDayOfMonth(year, month);
  final safeDay = dueDay.clamp(1, maxDay);
  return DateTime(year, month, safeDay, hour, minute);
}

/// Formats a day of month with English ordinal suffix (e.g. `1st`, `2nd`, `5th`, `21st`).
String formatOrdinalDay(int day) {
  final mod100 = day % 100;
  if (mod100 >= 11 && mod100 <= 13) return '${day}th';
  return switch (day % 10) {
    1 => '${day}st',
    2 => '${day}nd',
    3 => '${day}rd',
    _ => '${day}th',
  };
}
