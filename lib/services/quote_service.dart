import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;

/// Model sederhana untuk satu kutipan motivasi.
class Quote {
  final String text;
  final String author;

  const Quote({required this.text, required this.author});
}

/// Mengambil kutipan motivasi acak dari ZenQuotes API.
/// Jika tidak ada internet / API gagal, otomatis memakai kutipan cadangan.
class QuoteService {
  static const String _url = 'https://zenquotes.io/api/random';
  static const Duration _timeout = Duration(seconds: 6);

  /// Kutipan cadangan saat offline.
  static const List<Quote> _fallbackQuotes = [
    Quote(
      text: 'The secret of getting ahead is getting started.',
      author: 'Mark Twain',
    ),
    Quote(
      text: 'It always seems impossible until it\'s done.',
      author: 'Nelson Mandela',
    ),
    Quote(
      text: 'Education is the most powerful weapon which you can use to change the world.',
      author: 'Nelson Mandela',
    ),
    Quote(
      text: 'Don\'t watch the clock; do what it does. Keep going.',
      author: 'Sam Levenson',
    ),
    Quote(
      text: 'Success is the sum of small efforts, repeated day in and day out.',
      author: 'Robert Collier',
    ),
    Quote(
      text: 'The expert in anything was once a beginner.',
      author: 'Helen Hayes',
    ),
  ];

  final http.Client _client;

  QuoteService({http.Client? client}) : _client = client ?? http.Client();

  /// Selalu mengembalikan sebuah [Quote] (tidak pernah melempar error).
  Future<Quote> fetchRandomQuote() async {
    try {
      final response = await _client.get(Uri.parse(_url)).timeout(_timeout);

      if (response.statusCode == 200) {
        // Format respons: [{"q": "isi kutipan", "a": "penulis", "h": "..."}]
        final data = jsonDecode(response.body);
        if (data is List && data.isNotEmpty) {
          final item = data.first as Map<String, dynamic>;
          final text = (item['q'] ?? '').toString().trim();
          final author = (item['a'] ?? '').toString().trim();

          // ZenQuotes mengirim pesan ini jika terlalu sering dipanggil
          final isRateLimited = text.toLowerCase().contains('too many requests');

          if (text.isNotEmpty && !isRateLimited) {
            return Quote(text: text, author: author.isEmpty ? 'Anonim' : author);
          }
        }
      }
    } catch (_) {
      // Tidak ada internet / timeout / format salah → pakai cadangan
    }
    return getFallbackQuote();
  }

  Quote getFallbackQuote() {
    return _fallbackQuotes[Random().nextInt(_fallbackQuotes.length)];
  }
}