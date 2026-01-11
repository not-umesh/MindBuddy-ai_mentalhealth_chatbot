import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  static final SupabaseClient _client = Supabase.instance.client;

  // Create a new chat
  static Future<String> createChat(String userId, {String? title}) async {
    final response = await _client
        .from('chats')
        .insert({'user_id': userId, 'title': title ?? 'New Chat'})
        .select('id')
        .single();

    return response['id'] as String;
  }

  // Get all chats for a user
  static Future<List<Map<String, dynamic>>> getUserChats(String userId) async {
    final response = await _client
        .from('chats')
        .select('*')
        .eq('user_id', userId)
        .order('updated_at', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // Get messages for a specific chat
  static Future<List<Map<String, dynamic>>> getChatMessages(
    String chatId,
  ) async {
    final response = await _client
        .from('messages')
        .select('*')
        .eq('chat_id', chatId)
        .order('created_at', ascending: true);

    return List<Map<String, dynamic>>.from(response);
  }

  // Add a message to a chat
  static Future<void> addMessage({
    required String chatId,
    required String role,
    required String content,
  }) async {
    await _client.from('messages').insert({
      'chat_id': chatId,
      'role': role,
      'content': content,
    });

    // Update chat's updated_at timestamp
    await _client
        .from('chats')
        .update({'updated_at': DateTime.now().toIso8601String()})
        .eq('id', chatId);
  }

  // Get recent messages for context (last 10 messages)
  static Future<List<Map<String, dynamic>>> getRecentMessages(
    String chatId,
  ) async {
    final response = await _client
        .from('messages')
        .select('role, content')
        .eq('chat_id', chatId)
        .order('created_at', ascending: false)
        .limit(10);

    return List<Map<String, dynamic>>.from(response.reversed);
  }

  // Delete a chat and all its messages
  static Future<void> deleteChat(String chatId) async {
    await _client.from('chats').delete().eq('id', chatId);
  }

  // Update chat title
  static Future<void> updateChatTitle(String chatId, String title) async {
    await _client.from('chats').update({'title': title}).eq('id', chatId);
  }
}
