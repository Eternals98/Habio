class CatalogItemModel {
  final String id;
  final String nombre;
  final String descripcion;
  final String icono;
  final String
  category; // 'fondo' | 'decoracion' | 'alimento' | 'accesorio' | 'mascota'

  // ⬇️ NUEVO
  final bool wheelEnabled; // participa en la ruleta
  final int wheelWeight; // peso/probabilidad relativa (>=1)

  /// Dónde sale: 'tienda', 'ruleta', 'misiones', 'evento'. Null en los objetos
  /// antiguos, que siguen usando [wheelEnabled].
  final List<String>? fuentes;

  CatalogItemModel({
    required this.id,
    required this.nombre,
    required this.descripcion,
    required this.icono,
    required this.category,
    this.wheelEnabled = false,
    this.wheelWeight = 1,
    this.fuentes,
  });

  /// Si la ruleta puede darlo (sin mirar el peso).
  bool get enRuleta => fuentes?.contains('ruleta') ?? wheelEnabled;

  /// [fuentes] con la ruleta puesta o quitada; null si el objeto no las tiene.
  List<String>? fuentesConRuleta(bool ruleta) =>
      fuentes == null
          ? null
          : [...fuentes!.where((f) => f != 'ruleta'), if (ruleta) 'ruleta'];

  factory CatalogItemModel.fromMap(Map<String, dynamic> map) {
    return CatalogItemModel(
      id: map['id'] ?? '',
      nombre: map['nombre'] ?? '',
      descripcion: map['descripcion'] ?? '',
      icono: map['icono'] ?? '',
      category: map['category'] ?? 'unknown',
      wheelEnabled: map['wheelEnabled'] as bool? ?? false,
      wheelWeight: (map['wheelWeight'] as num?)?.toInt() ?? 1,
      fuentes: (map['fuentes'] as List?)?.cast<String>(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'nombre': nombre,
      'descripcion': descripcion,
      'icono': icono,
      'category': category,
      'wheelEnabled': wheelEnabled,
      'wheelWeight': wheelWeight,
      if (fuentes != null) 'fuentes': fuentes,
    };
  }

  CatalogItemModel copyWith({
    String? id,
    String? nombre,
    String? descripcion,
    String? icono,
    String? category,
    bool? wheelEnabled,
    int? wheelWeight,
    List<String>? fuentes,
  }) {
    return CatalogItemModel(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      descripcion: descripcion ?? this.descripcion,
      icono: icono ?? this.icono,
      category: category ?? this.category,
      wheelEnabled: wheelEnabled ?? this.wheelEnabled,
      wheelWeight: wheelWeight ?? this.wheelWeight,
      fuentes: fuentes ?? this.fuentes,
    );
  }
}
