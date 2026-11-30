import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// ===================== MODEL =====================
// Cada classe guarda os dados de uma parte do JSON.

// Uma cidade encontrada na busca (API de geocoding)
class Cidade {
  final String nome;
  final String estado;
  final String pais;
  final double latitude;
  final double longitude;

  const Cidade({
    required this.nome,
    required this.estado,
    required this.pais,
    required this.latitude,
    required this.longitude,
  });

  factory Cidade.fromJson(Map<String, dynamic> json) {
    return Cidade(
      nome: json['name'] as String,
      // "admin1" (estado) e "country" (país) podem não existir
      estado: (json['admin1'] ?? '') as String,
      pais: (json['country'] ?? '') as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }
}

// O clima de agora
class ClimaAtual {
  final num temperatura;
  final num umidade;
  final num precipitacao;
  final num chuva;
  final num vento;

  const ClimaAtual({
    required this.temperatura,
    required this.umidade,
    required this.precipitacao,
    required this.chuva,
    required this.vento,
  });

  factory ClimaAtual.fromJson(Map<String, dynamic> json) {
    return ClimaAtual(
      temperatura: json['temperature_2m'] as num,
      umidade: json['relative_humidity_2m'] as num,
      precipitacao: json['precipitation'] as num,
      chuva: json['rain'] as num,
      vento: json['wind_speed_10m'] as num,
    );
  }
}

// A previsão de um dia
class PrevisaoDia {
  final String data;
  final num maxima;
  final num minima;
  final num chuvaTotal;
  final num probabilidade;

  const PrevisaoDia({
    required this.data,
    required this.maxima,
    required this.minima,
    required this.chuvaTotal,
    required this.probabilidade,
  });
}

// A previsão de uma hora
class PrevisaoHora {
  final String hora;
  final num temperatura;
  final num probabilidade;
  final num precipitacao;
  final num chuva;

  const PrevisaoHora({
    required this.hora,
    required this.temperatura,
    required this.probabilidade,
    required this.precipitacao,
    required this.chuva,
  });
}

// Junta tudo: atual + dias + horas
class Previsao {
  final ClimaAtual atual;
  final List<PrevisaoDia> dias;
  final List<PrevisaoHora> horas;

  const Previsao({
    required this.atual,
    required this.dias,
    required this.horas,
  });

  factory Previsao.fromJson(Map<String, dynamic> json) {
    // Pega os 3 blocos do JSON
    final daily = json['daily'] as Map<String, dynamic>;
    final hourly = json['hourly'] as Map<String, dynamic>;

    // Monta a lista de dias (a API manda listas separadas, uma por campo)
    final List<PrevisaoDia> dias = [];
    final datas = daily['time'] as List<dynamic>;
    for (int i = 0; i < datas.length; i++) {
      dias.add(
        PrevisaoDia(
          data: datas[i] as String,
          maxima: daily['temperature_2m_max'][i] as num,
          minima: daily['temperature_2m_min'][i] as num,
          chuvaTotal: daily['precipitation_sum'][i] as num,
          probabilidade:
              (daily['precipitation_probability_max'][i] ?? 0) as num,
        ),
      );
    }

    // Monta a lista de horas (só as primeiras 24)
    final List<PrevisaoHora> horas = [];
    final tempos = hourly['time'] as List<dynamic>;
    for (int i = 0; i < 24 && i < tempos.length; i++) {
      horas.add(
        PrevisaoHora(
          hora: tempos[i] as String,
          temperatura: hourly['temperature_2m'][i] as num,
          probabilidade: (hourly['precipitation_probability'][i] ?? 0) as num,
          precipitacao: hourly['precipitation'][i] as num,
          chuva: hourly['rain'][i] as num,
        ),
      );
    }

    return Previsao(
      atual: ClimaAtual.fromJson(json['current'] as Map<String, dynamic>),
      dias: dias,
      horas: horas,
    );
  }
}

// ===================== SERVICE =====================
// Funções que conversam com as APIs.

// API 1: busca cidades pelo nome
Future<List<Cidade>> buscarCidades(String nome) async {
  final url = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
    'name': nome,
    'count': '10',
    'language': 'pt',
    'format': 'json',
  });
  final response = await http.get(url).timeout(const Duration(seconds: 10));

  if (response.statusCode != 200) {
    throw Exception('Erro ${response.statusCode} ao buscar a cidade');
  }

  final dados =
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;

  // Se não achou nenhuma cidade, "results" não vem no JSON
  if (dados['results'] == null) {
    return [];
  }

  final lista = dados['results'] as List<dynamic>;
  return lista
      .map((item) => Cidade.fromJson(item as Map<String, dynamic>))
      .toList();
}

// API 2: busca a previsão do tempo pela latitude e longitude
Future<Previsao> buscarPrevisao(double latitude, double longitude) async {
  final url = Uri.https('api.open-meteo.com', '/v1/forecast', {
    'latitude': latitude.toString(),
    'longitude': longitude.toString(),
    'current':
        'temperature_2m,relative_humidity_2m,precipitation,rain,wind_speed_10m',
    'hourly': 'temperature_2m,precipitation_probability,precipitation,rain',
    'daily':
        'temperature_2m_max,temperature_2m_min,precipitation_sum,precipitation_probability_max',
    'timezone': 'America/Sao_Paulo',
  });
  final response = await http.get(url).timeout(const Duration(seconds: 10));

  if (response.statusCode != 200) {
    throw Exception('Erro ${response.statusCode} ao buscar a previsão');
  }

  final dados =
      jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  return Previsao.fromJson(dados);
}

// ===================== APP =====================
void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Previsão do Tempo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.green, useMaterial3: true),
      home: const BuscaScreen(),
    );
  }
}

// ===================== SCREEN 1: BUSCA =====================
class BuscaScreen extends StatefulWidget {
  const BuscaScreen({super.key});

  @override
  State<BuscaScreen> createState() => _BuscaScreenState();
}

class _BuscaScreenState extends State<BuscaScreen> {
  final TextEditingController _controller = TextEditingController();

  // Começa vazio (null) porque ainda não buscamos nada
  Future<List<Cidade>>? _futureCidades;

  void _buscar() {
    final nome = _controller.text.trim();
    if (nome.isEmpty) return;

    setState(() {
      _futureCidades = buscarCidades(nome);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Buscar cidade')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: const InputDecoration(
                      labelText: 'Cidade',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _buscar(),
                  ),
                ),
                IconButton(
                  onPressed: _buscar,
                  icon: const Icon(Icons.search),
                  tooltip: 'Buscar',
                ),
              ],
            ),
          ),

          // Expanded faz a lista ocupar o resto da tela
          Expanded(
            child: _futureCidades == null
                ? const Center(child: Text('Digite uma cidade e busque.'))
                : FutureBuilder<List<Cidade>>(
                    future: _futureCidades,
                    builder: (context, snapshot) {
                      // 1) Carregando
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      // 2) Erro
                      if (snapshot.hasError) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.cloud_off,
                                  size: 64,
                                  color: Colors.red,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  'Erro: ${snapshot.error}',
                                  textAlign: TextAlign.center,
                                ),
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  onPressed: _buscar,
                                  icon: const Icon(Icons.refresh),
                                  label: const Text('Tentar novamente'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      // 3) Dados
                      final cidades = snapshot.data ?? [];
                      if (cidades.isEmpty) {
                        return const Center(
                          child: Text('Nenhuma cidade encontrada.'),
                        );
                      }

                      return ListView.separated(
                        itemCount: cidades.length,
                        separatorBuilder: (context, index) =>
                            const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final cidade = cidades[index];
                          return ListTile(
                            leading: const Icon(Icons.location_city),
                            title: Text(cidade.nome),
                            subtitle: Text('${cidade.estado} - ${cidade.pais}'),
                            onTap: () {
                              // Abre a tela 2 levando a cidade escolhida
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      PrevisaoScreen(cidade: cidade),
                                ),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ===================== SCREEN 2: PREVISÃO =====================
class PrevisaoScreen extends StatefulWidget {
  final Cidade cidade;

  const PrevisaoScreen({super.key, required this.cidade});

  @override
  State<PrevisaoScreen> createState() => _PrevisaoScreenState();
}

class _PrevisaoScreenState extends State<PrevisaoScreen> {
  late Future<Previsao> _futurePrevisao;

  @override
  void initState() {
    super.initState();
    _carregar(); // chamado uma única vez
  }

  void _carregar() {
    _futurePrevisao = buscarPrevisao(
      widget.cidade.latitude,
      widget.cidade.longitude,
    );
  }

  void _recarregar() {
    setState(() {
      _carregar();
    });
  }

  // "2026-11-30" vira "30/11"
  String _formatarData(String data) {
    return '${data.substring(8, 10)}/${data.substring(5, 7)}';
  }

  // "2026-11-30T14:00" vira "14:00"
  String _formatarHora(String dataHora) {
    return dataHora.substring(11, 16);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.cidade.nome),
        actions: [
          IconButton(
            onPressed: _recarregar,
            icon: const Icon(Icons.refresh),
            tooltip: 'Recarregar',
          ),
        ],
      ),
      body: FutureBuilder<Previsao>(
        future: _futurePrevisao,
        builder: (context, snapshot) {
          // 1) Carregando
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          // 2) Erro
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off, size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text(
                      'Erro: ${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _recarregar,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tentar novamente'),
                    ),
                  ],
                ),
              ),
            );
          }

          // 3) Dados
          final previsao = snapshot.data!;
          final atual = previsao.atual;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // ---------- AGORA ----------
              const Text(
                'Agora',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${atual.temperatura} °C',
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text('Umidade: ${atual.umidade} %'),
                      Text('Precipitação: ${atual.precipitacao} mm'),
                      Text('Chuva: ${atual.chuva} mm'),
                      Text('Vento: ${atual.vento} km/h'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // ---------- PRÓXIMOS DIAS ----------
              const Text(
                'Próximos dias',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              for (final dia in previsao.dias)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.calendar_today),
                    title: Text(_formatarData(dia.data)),
                    subtitle: Text(
                      'Máx: ${dia.maxima} °C   Mín: ${dia.minima} °C\n'
                      'Chuva: ${dia.chuvaTotal} mm   '
                      'Prob. máx: ${dia.probabilidade} %',
                    ),
                    isThreeLine: true,
                  ),
                ),
              const SizedBox(height: 16),

              // ---------- POR HORA ----------
              const Text(
                'Por hora (24h)',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              for (final hora in previsao.horas)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.access_time),
                    title: Text(
                      '${_formatarHora(hora.hora)}  -  ${hora.temperatura} °C',
                    ),
                    subtitle: Text(
                      'Prob. chuva: ${hora.probabilidade} %   '
                      'Precip.: ${hora.precipitacao} mm   '
                      'Chuva: ${hora.chuva} mm',
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
