import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;

class BackendService {
  // Replace this with your actual Render backend URL
  static const String _baseUrl = 'https://mindbuddy-backend-b2ph.onrender.com';

  // Fun suggestions tailored for Indian youth, mostly in English
  List<String> funSuggestions = [
    "How about a quick doodle break?",
    "Music therapy! Play your fav song for a bit, then update me.",
    "Go outside and feel some fresh air!",
    "Water break? Pick up a bottle and have a sip.",
    "Quick: Message me your top 1 meme of the day!",
    "Time for tiny dance party in your chair 🕺",
    "If you have a pet, give them a hi-five from me!",
  ];

  String getRandomFunSuggestion() {
    final rand = Random();
    return funSuggestions[rand.nextInt(funSuggestions.length)];
  }

  // Generate AI response using backend API
  static Future<String> generateResponse({
    required String userMessage,
    required List<Map<String, dynamic>> chatHistory,
    required String userId,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/chat'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'message': userMessage,
          'chatHistory': chatHistory,
          'userId': userId,
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final aiResponse = data['response'] as String;
        
        // Check if response is too similar to recent messages
        if (isResponseTooSimilar(aiResponse, chatHistory)) {
          // If too similar, get a different response
          return getFallbackResponse();
        }
        
        return aiResponse;
      } else {
        throw Exception('Backend API error: ${response.statusCode}');
      }
    } catch (e) {
      // Return a fallback response if backend fails
      return getFallbackResponse();
    }
  }

  // Fallback for API issues, English-first
  static String getFallbackResponse() {
    final fallbackResponses = [
      "Oops, having trouble! Try messaging again.",
      "Network acting funny. What else is up?",
      "Not able to reply properly—slow internet?",
      "Let's chat, don't mind the tech glitch. Your turn!",
      "Servers are a bit busy. Ask me anything!",
      "Having some technical difficulties, but I'm here!",
      "Connection's being stubborn, but I'm listening!",
      "Tech hiccup moment! What's your story?",
      "Network's having a mood, but our chat continues!",
      "Some server drama, but I'm still your buddy!",
    ];

    final random = Random();
    return fallbackResponses[random.nextInt(fallbackResponses.length)];
  }

  // Check backend health
  static Future<bool> checkBackendHealth() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/health'),
        headers: {'Content-Type': 'application/json'},
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  // Check API status
  static Future<Map<String, dynamic>> getApiStatus() async {
    try {
      final response = await http.get(
        Uri.parse('$_baseUrl/api/status'),
        headers: {'Content-Type': 'application/json'},
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      } else {
        return {
          'openai_configured': false,
          'offline_responses_available': true,
          'error': 'Backend not responding',
        };
      }
    } catch (e) {
      return {
        'openai_configured': false,
        'offline_responses_available': true,
        'error': e.toString(),
      };
    }
  }

  // Check if response is too similar to recent messages (basic deduplication)
  static bool isResponseTooSimilar(
    String response,
    List<Map<String, dynamic>> recentMessages,
  ) {
    if (recentMessages.isEmpty) return false;

    final recentAssistantMessages = recentMessages
        .where((msg) => msg['role'] == 'assistant')
        .map((msg) => (msg['content'] as String).toLowerCase())
        .toList();

    final responseLower = response.toLowerCase();

    // Check for high similarity with recent assistant messages
    for (final recentMsg in recentAssistantMessages) {
      if (_calculateSimilarity(responseLower, recentMsg) > 0.7) {
        return true;
      }
    }

    return false;
  }

  // Simple similarity calculation (Jaccard similarity)
  static double _calculateSimilarity(String text1, String text2) {
    final words1 = text1.split(' ').toSet();
    final words2 = text2.split(' ').toSet();

    final intersection = words1.intersection(words2).length;
    final union = words1.union(words2).length;

    return union > 0 ? intersection / union : 0.0;
  }
}