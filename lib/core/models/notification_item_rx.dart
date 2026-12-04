enum NotificationPriority { normal, high, critical }

class NotificationItemRx {
  final String id;
  final String recipientRole; // 'patient', 'doctor', 'receptionist', 'all'
  final String recipientId; // phone for patient, doctorId ('ramprasath'/'anuradha') for doctor, 'receptionist'
  final String title;
  final String message;
  final String type; // 'booking_request', 'booking_confirmed', 'booking_cancelled', 'report_uploaded', 'rx_issued', 'bell_call', 'doctor_unavailable'
  final String? actionRoute;
  final Map<String, dynamic>? data;
  final NotificationPriority priority;
  final bool isRead;
  final DateTime createdAt;

  const NotificationItemRx({
    required this.id,
    required this.recipientRole,
    required this.recipientId,
    required this.title,
    required this.message,
    required this.type,
    this.actionRoute,
    this.data,
    this.priority = NotificationPriority.normal,
    this.isRead = false,
    required this.createdAt,
  });

  NotificationItemRx copyWith({
    String? id,
    String? recipientRole,
    String? recipientId,
    String? title,
    String? message,
    String? type,
    String? actionRoute,
    Map<String, dynamic>? data,
    NotificationPriority? priority,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return NotificationItemRx(
      id: id ?? this.id,
      recipientRole: recipientRole ?? this.recipientRole,
      recipientId: recipientId ?? this.recipientId,
      title: title ?? this.title,
      message: message ?? this.message,
      type: type ?? this.type,
      actionRoute: actionRoute ?? this.actionRoute,
      data: data ?? this.data,
      priority: priority ?? this.priority,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'recipientRole': recipientRole,
        'recipientId': recipientId,
        'title': title,
        'message': message,
        'type': type,
        'actionRoute': actionRoute,
        'data': data,
        'priority': priority.name,
        'isRead': isRead,
        'createdAt': createdAt.toIso8601String(),
      };

  factory NotificationItemRx.fromJson(Map<String, dynamic> json) {
    DateTime parsedDate;
    try {
      parsedDate = DateTime.parse(json['createdAt'] as String);
    } catch (_) {
      parsedDate = DateTime.now();
    }

    final prioStr = json['priority'] as String? ?? 'normal';
    final priority = NotificationPriority.values.firstWhere(
      (p) => p.name == prioStr,
      orElse: () => NotificationPriority.normal,
    );

    return NotificationItemRx(
      id: json['id'] as String? ?? '',
      recipientRole: json['recipientRole'] as String? ?? 'all',
      recipientId: json['recipientId'] as String? ?? '',
      title: json['title'] as String? ?? '',
      message: json['message'] as String? ?? '',
      type: json['type'] as String? ?? 'general',
      actionRoute: json['actionRoute'] as String?,
      data: json['data'] != null ? Map<String, dynamic>.from(json['data'] as Map) : null,
      priority: priority,
      isRead: json['isRead'] as bool? ?? false,
      createdAt: parsedDate,
    );
  }
}
