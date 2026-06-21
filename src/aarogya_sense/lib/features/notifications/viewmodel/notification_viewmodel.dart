// features/notifications/viewmodel/notification_viewmodel.dart
import 'package:flutter/material.dart';
import '../model/alert.dart';
import '../service/notification_service.dart';

class NotificationViewModel extends ChangeNotifier {
  final NotificationService _service = NotificationService();

  List<Alert> _alerts = [];
  bool _isLoading = false;
  String? _error;

  List<Alert> get alerts => _alerts;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> fetchAlertsForUser(String userId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _alerts = await _service.fetchAlertsForUser(userId);
    } catch (e) {
      _error = 'Failed to fetch alerts: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> sendAlert(Alert alert, String userId) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      await _service.sendAlert(alert, userId);
      await fetchAlertsForUser(userId);
    } catch (e) {
      _error = 'Failed to send alert: $e';
    }
    _isLoading = false;
    notifyListeners();
  }
}
