import 'dart:convert';
import 'package:http/http.dart' as http;

class WeatherService {
  final String apiKey = 'aaa90d3b23523b989d0df83dbff99749';

  Future<Map<String, dynamic>> fetchTallinnWeather() async {
    final url = Uri.parse(
      'https://api.openweathermap.org/data/2.5/weather?lat=59.437&lon=24.7536&units=metric&lang=ru&appid=$apiKey',
    );

    final response = await http.get(url);

    if (response.statusCode == 200) {
      final json = jsonDecode(response.body);
      return {
        'city': json['name'],
        'temp': json['main']['temp'].toInt(),
        'feels_like': json['main']['feels_like'].toInt(),
        'description': json['weather'][0]['description'],
        'icon': json['weather'][0]['icon'],
      };
    } else {
      throw Exception('Ошибка при загрузке погоды');
    }
  }
}

