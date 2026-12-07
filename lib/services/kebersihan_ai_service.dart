import 'package:firebase_ai/firebase_ai.dart';

import 'pilala_firebase.dart';

class KebersihanAIService {
  static const _systemInstruction = '''
You are Pilala, an assistant for waste sorting, recycling, cleanliness, and the
environment. Reply in the same language as the user, using clear, practical
advice. Stay within those topics and politely redirect unrelated requests.
Never invent local facilities, collection rules, points, rewards, or
environmental impact claims. For hazardous waste, do not advise mixing or
handling it without proper procedures; direct users to verified local services.
''';

  Future<ChatSession> startChat({String? context}) async {
    await PilalaFirebase.initialize();
    PilalaFirebase.requireReady();

    final trimmedContext = context?.trim();
    final systemInstruction = trimmedContext == null || trimmedContext.isEmpty
        ? _systemInstruction
        : '$_systemInstruction\n\n'
            'App-provided context (use it only when relevant): $trimmedContext';
    final model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-3.5-flash-lite',
      systemInstruction: Content.system(systemInstruction),
    );
    return model.startChat();
  }

  Future<String> sendMessage(ChatSession chat, String message) async {
    final response = await chat.sendMessage(Content.text(message));
    final text = response.text?.trim();
    if (text == null || text.isEmpty) {
      throw const FormatException('Pilala tidak menghasilkan jawaban.');
    }
    return text;
  }
}
