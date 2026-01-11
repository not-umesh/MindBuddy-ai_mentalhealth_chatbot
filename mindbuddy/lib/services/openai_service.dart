import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;

class OpenAIService {
  // API key should be set via environment variable or secure configuration
  // DO NOT hardcode API keys in source code
  static const String _apiKey = String.fromEnvironment('OPENAI_API_KEY', defaultValue: '');
  static const String _baseUrl = 'https://api.openai.com/v1/chat/completions';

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

  // Generate AI response with context from chat history
  static Future<String> generateResponse({
    required String userMessage,
    required List<Map<String, dynamic>> chatHistory,
    required String userId,
  }) async {
    try {
      // Build context from recent messages
      final contextMessages = _buildContextMessages(chatHistory, userMessage);

      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_apiKey',
        },
        body: jsonEncode({
          'model': 'gpt-4o-mini', // Using the cheaper model
          'messages': contextMessages,
          'max_tokens': 150, // Shorter responses for Indian users
          'temperature': 0.7, // Balanced creativity
          'presence_penalty': 0.5, // Penalize repetition
          'frequency_penalty': 0.5, // Penalize frequent words
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return data['choices'][0]['message']['content'].trim();
      } else {
        throw Exception('OpenAI API error: ${response.statusCode}');
      }
    } catch (e) {
      // Return a fallback response if API fails
      return getFallbackResponse();
    }
  }

  // Build context messages for the AI
  static List<Map<String, String>> _buildContextMessages(
    List<Map<String, dynamic>> chatHistory,
    String userMessage,
  ) {
    final messages = <Map<String, String>>[];

    // Add system prompt for English-first, India-focused responses
    messages.add({
      'role': 'system',
      'content':
          '''You are MindBuddy, an English-first AI companion for Indian youth.
Always reply in simple, clear English unless the user types in Hindi—then you can use friendly Hinglish back.
Never use pure Hindi unless the user clearly does.
Keep responses SHORT (2-3 sentences max).
Don't mention anything you CAN'T do (calling, sending files, meeting physically).
If the user seems stressed, give brief, practical advice that Indian young people relate to.
Use Hindi words sparingly for flavor only (yaar, bhai, dost, chill, scene).
Stay casual, friendly, and never preachy or robotic.
Reference past chats naturally when relevant.''',
    });

    // Add recent chat history (last 10 messages for better learning)
    final recentHistory = chatHistory.take(10).toList();
    for (final message in recentHistory) {
      messages.add({
        'role': message['role'] as String,
        'content': message['content'] as String,
      });
    }

    // Add current user message
    messages.add({'role': 'user', 'content': userMessage});

    return messages;
  }

  // Fallback for API issues, English-first
  static String getFallbackResponse() {
    final fallbackResponses = [
      "Oops, having trouble! Try messaging again.",
      "Network acting funny. What else is up?",
      "Not able to reply properly—slow internet?",
      "Let's chat, don't mind the tech glitch. Your turn!",
      "Servers are a bit busy. Ask me anything!",
    ];

    final random = Random();
    return fallbackResponses[random.nextInt(fallbackResponses.length)];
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
