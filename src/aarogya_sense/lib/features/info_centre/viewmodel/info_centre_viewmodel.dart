// features/info_centre/viewmodel/info_centre_viewmodel.dart
import 'package:aarogya_sense/features/info_centre/model/info_centre_model.dart';
import 'package:flutter/material.dart';
import '../service/info_centre_service.dart';

class InfoCentreViewModel extends ChangeNotifier {
  final InfoCentreService _service = InfoCentreService();

  List<InfoTopic> _topics = [];
  InfoTopic? _selectedTopic;
  bool _isLoading = false;
  String? _error;

  List<InfoTopic> get topics => _topics;
  InfoTopic? get selectedTopic => _selectedTopic;
  bool get isLoading => _isLoading;
  String? get error => _error;

  bool useDummyData = true;

  Future<void> fetchTopics() async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      _topics = await _service.fetchTopics();
    } catch (e) {
      _error = 'Topics do not exist';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchTopicById(String id) async {
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      if (useDummyData) {
        _selectedTopic = _topics.firstWhere(
          (t) => t.id == id,
          orElse: () => _topics.first,
        );
        _isLoading = false;
        notifyListeners();
        return;
      }

      _selectedTopic = await _service.fetchTopicById(id);
    } catch (e) {
      _error = 'Failed to fetch topic: $e';
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> searchTopics(String query) async {
    _isLoading = true;
    notifyListeners();
    try {
      if (query.isEmpty) {
        _topics = await _service.fetchTopics();
      } else {
        final allTopics = await _service.fetchTopics();
        _topics = allTopics
            .where(
              (topic) =>
                  topic.title.toLowerCase().contains(query.toLowerCase()) ||
                  topic.description.toLowerCase().contains(query.toLowerCase()),
            )
            .toList();
      }
      _error = null;
    } catch (e) {
      _error = 'Failed to search topics: $e';
    }
    _isLoading = false;
    notifyListeners();
  }
}
