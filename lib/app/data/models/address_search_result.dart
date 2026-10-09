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
}
