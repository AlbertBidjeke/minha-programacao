import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'model.dart';
import 'planning.dart';

typedef FetchWeather = Future<Map> Function(Uri uri);

Future<Map> fetchWeather(Uri uri) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final response = await (await client.getUrl(uri))
        .close()
        .timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      throw const HttpException('Serviço indisponível');
    }
    return jsonDecode(
      await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 10)),
    ) as Map;
  } finally {
    client.close(force: true);
  }
}

Future<List<Map>> cities(String name, FetchWeather fetch) async {
  final response = await fetch(
    Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': name.trim(),
      'language': 'pt',
      'count': '5',
      'format': 'json',
    }),
  );
  return (response['results'] as List? ?? []).cast<Map>();
}

Future<List<String>> forecast(
  Map place,
  DateTime first,
  DateTime last,
  FetchWeather fetch,
) async {
  final response = await fetch(
    Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': place['latitude'].toString(),
      'longitude': place['longitude'].toString(),
      'daily':
          'temperature_2m_max,temperature_2m_min,precipitation_probability_max',
      'timezone': 'auto',
      'forecast_days': '16',
    }),
  );
  final data = response['daily'] as Map;
  final lines = <String>[];
  for (final (i, raw) in (data['time'] as List).indexed) {
    final day = DateTime.parse(raw);
    if (day.isBefore(dayOnly(first)) || day.isAfter(dayOnly(last))) continue;
    String value(String key, String unit) {
      final v = data[key]?[i];
      return v is num ? '${v.round()}$unit' : '–';
    }

    lines.add(
      '${dateBR(day)}  ·  ${value("temperature_2m_min", "°")} a ${value("temperature_2m_max", "°C")}\nChance de chuva  ${value("precipitation_probability_max", "%")}',
    );
  }
  return lines;
}

class WeatherPage extends StatefulWidget {
  final DateTime first, last;
  final ValueChanged<Map<String, String>>? saveForecast;
  const WeatherPage({
    super.key,
    required this.first,
    required this.last,
    this.saveForecast,
  });
  @override
  State<WeatherPage> createState() => _WeatherState();
}

class _WeatherState extends State<WeatherPage> {
  final name = TextEditingController();
  bool busy = false;
  List<Map> matches = [];
  List<String> days = [];
  String status = '';
  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  String label(Map place) => [
    place['name'],
    place['admin1'],
    place['country'],
  ].whereType<String>().join(' · ');
  Future<void> load([Map? city]) async {
    if (busy) return;
    if (city == null && name.text.trim().length < 3) {
      setState(() => status = 'Digite pelo menos três letras.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      matches = [];
      days = [];
      status = '';
    });
    try {
      if (city == null) {
        matches = await cities(name.text, fetchWeather);
        status = matches.isEmpty
            ? 'Cidade não encontrada. Tente apenas o nome da cidade.'
            : 'Escolha o destino';
      } else {
        days = await forecast(city, widget.first, widget.last, fetchWeather);
        status = days.isEmpty
            ? 'Não há previsão disponível nessas datas.'
            : label(city);
      }
    } catch (_) {
      status = 'Não foi possível consultar a previsão. Verifique a conexão e tente novamente.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.saveForecast == null
            ? 'Previsão da viagem'
            : 'Previsão do widget',
      ),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          Text(
            '${dateBR(widget.first)} a ${dateBR(widget.last)}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          const Text(
            'Previsão para as datas da viagem nos próximos 16 dias. A busca envia apenas a cidade digitada ao Open-Meteo. Ao escolher o destino, a consulta usa as coordenadas da cidade.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: name,
            maxLength: 80,
            enabled: !busy,
            decoration: const InputDecoration(
              labelText: 'Cidade de destino',
              prefixIcon: Icon(Icons.place_outlined),
            ),
            onSubmitted: (_) => load(),
          ),
          FilledButton.icon(
            onPressed: busy ? null : () => load(),
            icon: const Icon(Icons.search),
            label: const Text('Buscar cidade'),
          ),
          if (busy) const LinearProgressIndicator(),
          const SizedBox(height: 18),
          Text(status, style: Theme.of(context).textTheme.titleMedium),
          for (final place in matches)
            ListTile(
              title: Text(label(place)),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => load(place),
            ),
          if (widget.saveForecast != null && days.isNotEmpty)
            FilledButton(
              onPressed: () {
                final forecast = <String, String>{};
                for (final line in days) {
                  final date = line
                      .substring(0, 10)
                      .split('/')
                      .reversed
                      .join('-');
                  forecast[date] =
                      '${status.split(" · ").first} · ${line.split("  ·  ").last.split("\n").first} · Open-Meteo';
                }
                widget.saveForecast!(forecast);
              },
              child: const Text('Usar no widget Bom dia'),
            ),
          for (final line in days)
            Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_outlined),
                title: Text(line),
              ),
            ),
          const SizedBox(height: 16),
          const Text(
            'Dados meteorológicos por Open-Meteo · open-meteo.com · CC BY 4.0\nCidades por GeoNames',
          ),
        ],
      ),
    ),
  );
}
