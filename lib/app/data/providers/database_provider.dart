import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'package:go/app/data/services/offline_routing_service.dart';
import 'package:go/app/data/models/address_search_result.dart';

class DatabaseProvider {
  static const int _dbVersion = 4;

  static Future<Database> initDb() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'routing.db');

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: (db, version) async {
        await _createTables(db);
        await _seedMockData(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Limpa tabelas antigas e recria com a nova nomenclatura tbl_*
        await db.execute('DROP TABLE IF EXISTS road_nodes;');
        await db.execute('DROP TABLE IF EXISTS road_edges;');
        await db.execute('DROP TABLE IF EXISTS road_index;');
        await db.execute('DROP TABLE IF EXISTS tbl_nos_viarios;');
        await db.execute('DROP TABLE IF EXISTS tbl_arestas_viarias;');
        await db.execute('DROP TABLE IF EXISTS tbl_indices_espaciais;');
        await db.execute('DROP TABLE IF EXISTS tbl_lugares;');
        await _createTables(db);
        await _seedMockData(db);
      },
    );
  }

  static Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE tbl_nos_viarios (
        co_no INTEGER PRIMARY KEY,
        nu_latitude REAL,
        nu_longitude REAL
      )
    ''');

    await db.execute('''
      CREATE TABLE tbl_arestas_viarias (
        co_aresta INTEGER PRIMARY KEY AUTOINCREMENT,
        co_no_origem INTEGER,
        co_no_destino INTEGER,
        nu_distancia REAL,
        nu_velocidade_maxima INTEGER,
        ic_pedagio INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE tbl_indices_espaciais (
        co_indice INTEGER PRIMARY KEY,
        nu_min_x REAL,
        nu_max_x REAL,
        nu_min_y REAL,
        nu_max_y REAL
      )
    ''');

    await db.execute('''
      CREATE TABLE tbl_lugares (
        co_lugar INTEGER PRIMARY KEY AUTOINCREMENT,
        no_lugar TEXT,
        no_endereco TEXT,
        nu_latitude REAL,
        nu_longitude REAL,
        no_categoria TEXT,
        nu_telefone TEXT
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_nos_viarios_coords ON tbl_nos_viarios (nu_latitude, nu_longitude);',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_lugares_busca ON tbl_lugares (no_lugar, no_endereco);',
    );
  }

  static Future<void> _seedMockData(Database db) async {
    // 1. Nós viários (malha interconectada em Brasília e Belém/PA)
    final nodes = [
      // Distrito Federal
      {'co_no': 1, 'nu_latitude': -15.793889, 'nu_longitude': -47.882778}, // Ponto A (Eixo Monumental Oeste)
      {'co_no': 2, 'nu_latitude': -15.794000, 'nu_longitude': -47.880000}, // Ponto B (Cruzamento Central)
      {'co_no': 3, 'nu_latitude': -15.796000, 'nu_longitude': -47.880000}, // Ponto C (Setor Comercial Sul)
      {'co_no': 4, 'nu_latitude': -15.796000, 'nu_longitude': -47.882778}, // Ponto D (Avenida W3 Sul)
      {'co_no': 5, 'nu_latitude': -15.792000, 'nu_longitude': -47.880000}, // Ponto E (Setor Hoteleiro Norte)
      {'co_no': 6, 'nu_latitude': -15.799722, 'nu_longitude': -47.864167}, // Ponto F (Esplanada dos Ministérios)
      {'co_no': 7, 'nu_latitude': -15.798333, 'nu_longitude': -47.875556}, // Ponto G (Catedral Metropolitana)
      {'co_no': 8, 'nu_latitude': -15.801667, 'nu_longitude': -47.892222}, // Ponto H (Hospital de Base do DF)
      // Pará (Belém)
      {'co_no': 101, 'nu_latitude': -1.452778, 'nu_longitude': -48.502778}, // Ponto PA-1 (Ver-o-Peso)
      {'co_no': 102, 'nu_latitude': -1.449722, 'nu_longitude': -48.498889}, // Ponto PA-2 (Estação das Docas)
      {'co_no': 103, 'nu_latitude': -1.453056, 'nu_longitude': -48.494722}, // Ponto PA-3 (Theatro da Paz)
      {'co_no': 104, 'nu_latitude': -1.452500, 'nu_longitude': -48.479167}, // Ponto PA-4 (Basílica de Nazaré)
      {'co_no': 105, 'nu_latitude': -1.464444, 'nu_longitude': -48.504167}, // Ponto PA-5 (Mangal das Garças)
      {'co_no': 106, 'nu_latitude': -1.4679641, 'nu_longitude': -48.4553151}, // Ponto PA-6 (Residencial Riacho Doce 2)
    ];

    for (var n in nodes) {
      await db.insert('tbl_nos_viarios', n);
    }

    // 2. Arestas viárias (conexões da malha)
    final edges = [
      // DF
      {'co_no_origem': 1, 'co_no_destino': 2, 'nu_distancia': 300.0, 'nu_velocidade_maxima': 60, 'ic_pedagio': 0},
      {'co_no_origem': 2, 'co_no_destino': 3, 'nu_distancia': 220.0, 'nu_velocidade_maxima': 60, 'ic_pedagio': 0},
      {'co_no_origem': 3, 'co_no_destino': 4, 'nu_distancia': 300.0, 'nu_velocidade_maxima': 60, 'ic_pedagio': 0},
      {'co_no_origem': 2, 'co_no_destino': 5, 'nu_distancia': 250.0, 'nu_velocidade_maxima': 60, 'ic_pedagio': 0},
      {'co_no_origem': 2, 'co_no_destino': 7, 'nu_distancia': 500.0, 'nu_velocidade_maxima': 70, 'ic_pedagio': 0},
      {'co_no_origem': 7, 'co_no_destino': 6, 'nu_distancia': 1200.0, 'nu_velocidade_maxima': 80, 'ic_pedagio': 0},
      {'co_no_origem': 3, 'co_no_destino': 8, 'nu_distancia': 800.0, 'nu_velocidade_maxima': 60, 'ic_pedagio': 0},
      {'co_no_origem': 4, 'co_no_destino': 8, 'nu_distancia': 950.0, 'nu_velocidade_maxima': 60, 'ic_pedagio': 0},
      // PA (Belém)
      {'co_no_origem': 101, 'co_no_destino': 102, 'nu_distancia': 480.0, 'nu_velocidade_maxima': 50, 'ic_pedagio': 0},
      {'co_no_origem': 102, 'co_no_destino': 103, 'nu_distancia': 620.0, 'nu_velocidade_maxima': 50, 'ic_pedagio': 0},
      {'co_no_origem': 103, 'co_no_destino': 104, 'nu_distancia': 1750.0, 'nu_velocidade_maxima': 60, 'ic_pedagio': 0},
      {'co_no_origem': 101, 'co_no_destino': 105, 'nu_distancia': 1400.0, 'nu_velocidade_maxima': 50, 'ic_pedagio': 0},
      {'co_no_origem': 105, 'co_no_destino': 103, 'nu_distancia': 1600.0, 'nu_velocidade_maxima': 50, 'ic_pedagio': 0},
      {'co_no_origem': 104, 'co_no_destino': 106, 'nu_distancia': 3100.0, 'nu_velocidade_maxima': 60, 'ic_pedagio': 0},
      {'co_no_origem': 106, 'co_no_destino': 104, 'nu_distancia': 3100.0, 'nu_velocidade_maxima': 60, 'ic_pedagio': 0},
    ];

    for (var e in edges) {
      await db.insert('tbl_arestas_viarias', e);
    }

    // 3. Lugares e Pontos de Interesse para busca de endereços offline
    final places = [
      // Distrito Federal
      {
        'no_lugar': 'Esplanada dos Ministérios',
        'no_endereco': 'Zona Cívico-Administrativa, Eixo Monumental, Brasília - DF',
        'nu_latitude': -15.799722,
        'nu_longitude': -47.864167,
        'no_categoria': 'Ponto Turístico / Governo',
        'nu_telefone': '(61) 3411-1221',
      },
      {
        'no_lugar': 'Catedral Metropolitana de Brasília',
        'no_endereco': 'Esplanada dos Ministérios, lote 12, Brasília - DF',
        'nu_latitude': -15.798333,
        'nu_longitude': -47.875556,
        'no_categoria': 'Ponto Turístico / Igreja',
        'nu_telefone': '(61) 3224-4073',
      },
      {
        'no_lugar': 'Hospital de Base do Distrito Federal (HBDF)',
        'no_endereco': 'SMHS - Área Especial, Asa Sul, Brasília - DF',
        'nu_latitude': -15.801667,
        'nu_longitude': -47.892222,
        'no_categoria': 'Hospital / Emergência',
        'nu_telefone': '(61) 3556-5000',
      },
      {
        'no_lugar': 'Setor Comercial Sul (SCS)',
        'no_endereco': 'Quadra 4, Asa Sul, Brasília - DF',
        'nu_latitude': -15.796000,
        'nu_longitude': -47.880000,
        'no_categoria': 'Comércio / Centro',
        'nu_telefone': '(61) 3321-0000',
      },
      {
        'no_lugar': 'Setor Hoteleiro Norte (SHN)',
        'no_endereco': 'Quadra 1, Asa Norte, Brasília - DF',
        'nu_latitude': -15.792000,
        'nu_longitude': -47.880000,
        'no_categoria': 'Hotelaria',
        'nu_telefone': '(61) 3424-9000',
      },
      {
        'no_lugar': 'Avenida W3 Sul',
        'no_endereco': 'Entrequadra 502/702 Sul, Brasília - DF',
        'nu_latitude': -15.796000,
        'nu_longitude': -47.882778,
        'no_categoria': 'Avenida / Comércio',
        'nu_telefone': '',
      },
      {
        'no_lugar': 'Posto PRF - Santa Maria (BR-040)',
        'no_endereco': 'Rodovia BR-040, KM 02, Santa Maria - DF',
        'nu_latitude': -16.012500,
        'nu_longitude': -47.986111,
        'no_categoria': 'Polícia Rodoviária Federal / SOS',
        'nu_telefone': '191',
      },
      {
        'no_lugar': 'Borracharia e Auto Elétrica 24 Horas',
        'no_endereco': 'SIA Trecho 3, Lote 110, Brasília - DF',
        'nu_latitude': -15.823611,
        'nu_longitude': -47.954167,
        'no_categoria': 'Socorro Mecânico / SOS',
        'nu_telefone': '(61) 98888-2424',
      },
      // Pará (Belém e Região Metropolitana)
      {
        'no_lugar': 'Mercado Ver-o-Peso',
        'no_endereco': 'Boulevard Castilhos França, s/n, Campina, Belém - PA',
        'nu_latitude': -1.452778,
        'nu_longitude': -48.502778,
        'no_categoria': 'Ponto Turístico / Mercado',
        'nu_telefone': '(91) 3212-0000',
      },
      {
        'no_lugar': 'Estação das Docas',
        'no_endereco': 'Av. Boulevard Castilhos França, Reduto, Belém - PA',
        'nu_latitude': -1.449722,
        'nu_longitude': -48.498889,
        'no_categoria': 'Ponto Turístico / Gastronomia',
        'nu_telefone': '(91) 3212-5555',
      },
      {
        'no_lugar': 'Basílica Santuário de Nazaré',
        'no_endereco': 'Av. Nazaré, 1300, Nazaré, Belém - PA',
        'nu_latitude': -1.452500,
        'nu_longitude': -48.479167,
        'no_categoria': 'Ponto Turístico / Religioso',
        'nu_telefone': '(91) 4009-8400',
      },
      {
        'no_lugar': 'Theatro da Paz',
        'no_endereco': 'Praça da República, Campina, Belém - PA',
        'nu_latitude': -1.453056,
        'nu_longitude': -48.494722,
        'no_categoria': 'Cultura / Teatro',
        'nu_telefone': '(91) 4009-8750',
      },
      {
        'no_lugar': 'Mangal das Garças',
        'no_endereco': 'Rua Carneiro da Rocha, s/n, Cidade Velha, Belém - PA',
        'nu_latitude': -1.464444,
        'nu_longitude': -48.504167,
        'no_categoria': 'Parque Ecológico / Lazer',
        'nu_telefone': '(91) 3242-5052',
      },
      {
        'no_lugar': 'Hospital Metropolitano de Urgência e Emergência (HMUE)',
        'no_endereco': 'Rod. BR-316, Km 3, Coqueiro, Ananindeua / Belém - PA',
        'nu_latitude': -1.389444,
        'nu_longitude': -48.423611,
        'no_categoria': 'Hospital / Emergência',
        'nu_telefone': '(91) 3073-3700',
      },
      {
        'no_lugar': 'Posto PRF - Castanhal (BR-316)',
        'no_endereco': 'Rodovia BR-316, KM 60, Castanhal - PA',
        'nu_latitude': -1.295000,
        'nu_longitude': -47.925000,
        'no_categoria': 'Polícia Rodoviária Federal / SOS',
        'nu_telefone': '191',
      },
      {
        'no_lugar': 'Residencial Riacho Doce 2',
        'no_endereco': 'Riacho Doce II, Rua do Olaria, Guamá, Belém - PA',
        'nu_latitude': -1.4679641,
        'nu_longitude': -48.4553151,
        'no_categoria': 'Residencial / Condomínio',
        'nu_telefone': '',
      },
      {
        'no_lugar': 'Residencial Riacho Doce 1',
        'no_endereco': 'Riacho Doce I, Passagem Tucunduba, Guamá, Belém - PA',
        'nu_latitude': -1.4687511,
        'nu_longitude': -48.4533949,
        'no_categoria': 'Residencial / Condomínio',
        'nu_telefone': '',
      },
      {
        'no_lugar': 'Riacho Doce (Comunidade / Bairro)',
        'no_endereco': 'Área esportiva e residencial do Corujão, Guamá, Belém - PA',
        'nu_latitude': -1.4685000,
        'nu_longitude': -48.4540000,
        'no_categoria': 'Bairro / Comunidade',
        'nu_telefone': '',
      },
    ];

    for (var p in places) {
      await db.insert('tbl_lugares', p);
    }
  }

  // Funções de acesso aos nós e arestas com nova nomenclatura de tabelas
  static Future<List<Map<String, dynamic>>> getNodes() async {
    final db = await initDb();
    return await db.query('tbl_nos_viarios');
  }

  static Future<List<Map<String, dynamic>>> getEdges() async {
    final db = await initDb();
    return await db.query('tbl_arestas_viarias');
  }

  // Busca textual de lugares no banco local (100% offline)
  static Future<List<AddressSearchResult>> searchPlaces(String query) async {
    if (query.trim().isEmpty) return [];
    final db = await initDb();
    final sanitized = '%${query.trim()}%';

    final results = await db.query(
      'tbl_lugares',
      where: 'no_lugar LIKE ? OR no_endereco LIKE ?',
      whereArgs: [sanitized, sanitized],
      limit: 10,
    );

    return results.map((row) => AddressSearchResult.fromMap(row)).toList();
  }

  // Encontra o nó viário mais próximo de uma coordenada qualquer
  static Future<Node?> findNearestNode(double lat, double lon) async {
    final nodesData = await getNodes();
    if (nodesData.isEmpty) return null;

    Node? nearestNode;
    double minDistanceSquared = double.infinity;

    for (var n in nodesData) {
      final nodeLat = (n['nu_latitude'] as num).toDouble();
      final nodeLon = (n['nu_longitude'] as num).toDouble();
      final dLat = nodeLat - lat;
      final dLon = nodeLon - lon;
      final distSquared = dLat * dLat + dLon * dLon;

      if (distSquared < minDistanceSquared) {
        minDistanceSquared = distSquared;
        nearestNode = Node(n['co_no'] as int, nodeLat, nodeLon);
      }
    }

    return nearestNode;
  }
}
