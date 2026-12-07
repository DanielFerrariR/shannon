/// A cmux notification, as `notification.list` sends it.
class CmuxNotification {
  CmuxNotification({
    required this.id,
    this.title,
    this.subtitle,
    this.body,
    this.tabTitle,
    this.workspaceId,
    this.surfaceId,
    this.isRead = false,
    this.createdAt,
  });

  final String id;
  final String? title;
  final String? subtitle;
  final String? body;
  final String? tabTitle;
  final String? workspaceId;
  final String? surfaceId;
  final bool isRead;
  final DateTime? createdAt;

  factory CmuxNotification.fromJson(Map<String, dynamic> j) => CmuxNotification(
    id: j['id'] as String? ?? '',
    title: _str(j['title']),
    subtitle: _str(j['subtitle']),
    body: _str(j['body']),
    tabTitle: _str(j['tab_title']),
    workspaceId: _str(j['workspace_id']),
    surfaceId: _str(j['surface_id']),
    isRead: _bool(j['is_read']),
    createdAt: _time(j['created_at'] ?? j['timestamp']),
  );
}

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;
bool _bool(Object? v) => v == true;

/// An ISO 8601 string or Unix seconds, as cmux sends times.
DateTime? _time(Object? v) => v is String
    ? DateTime.tryParse(v)?.toLocal()
    : v is num
    ? DateTime.fromMillisecondsSinceEpoch((v * 1000).round())
    : null;
