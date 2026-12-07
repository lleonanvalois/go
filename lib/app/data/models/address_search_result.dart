class AddressSearchResult {
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final String? category;
  final String? phone;

  const AddressSearchResult({
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.category,
    this.phone,
  });

  factory AddressSearchResult.fromMap(Map<String, dynamic> map) {
    return AddressSearchResult(
      name: map['no_lugar'] as String? ?? 'Local sem nome',
      address: map['no_endereco'] as String? ?? '',
      latitude: (map['nu_latitude'] as num).toDouble(),
      longitude: (map['nu_longitude'] as num).toDouble(),
      category: map['no_categoria'] as String?,
      phone: map['nu_telefone'] as String?,
    );
  }

  factory AddressSearchResult.fromNominatim(Map<String, dynamic> json) {
    final displayName = json['display_name'] as String? ?? '';
    final parts = displayName.split(',');
    final name = parts.isNotEmpty ? parts.first.trim() : 'Endereço encontrado';
    final address = parts.length > 1 ? parts.sublist(1).join(',').trim() : displayName;

    return AddressSearchResult(
      name: name,
      address: address,
      latitude: double.tryParse(json['lat']?.toString() ?? '') ?? 0.0,
      longitude: double.tryParse(json['lon']?.toString() ?? '') ?? 0.0,
      category: json['type'] as String?,
    );
  }

  factory AddressSearchResult.fromPhoton(Map<String, dynamic> feature) {
    final props = (feature['properties'] as Map<String, dynamic>?) ?? {};
    final geom = (feature['geometry'] as Map<String, dynamic>?) ?? {};
    final coords = (geom['coordinates'] as List?) ?? [0.0, 0.0];

    final lon = (coords[0] as num).toDouble();
    final lat = (coords[1] as num).toDouble();

    final name = props['name'] as String? ??
        props['street'] as String? ??
        props['district'] as String? ??
        'Local encontrado';

    final parts = <String>[];
    if (props['street'] != null && props['street'] != name) {
      parts.add(props['street'].toString());
    }
    if (props['district'] != null) parts.add(props['district'].toString());
    if (props['city'] != null) parts.add(props['city'].toString());
    if (props['state'] != null) parts.add(props['state'].toString());

    final address = parts.isNotEmpty
        ? parts.join(', ')
        : (props['country'] ?? 'Brasil').toString();

    return AddressSearchResult(
      name: name,
      address: address,
      latitude: lat,
      longitude: lon,
      category: props['osm_value'] as String?,
    );
  }
}
