/// Catálogos de apoyo: tablas `grado`, `tipo_texto` y `categoria`.
class Grado {
  final int idGrado;
  final String nombres;
  final String nivel;

  const Grado({required this.idGrado, required this.nombres, required this.nivel});

  factory Grado.fromJson(Map<String, dynamic> json) => Grado(
        idGrado: json['id_grado'] as int,
        nombres: json['nombres'] as String? ?? '',
        nivel: json['nivel'] as String? ?? '',
      );
}

/// Tipo de texto que el docente elige como material (HUD02).
class TipoTexto {
  final int idTipoTexto;
  final String nombres;
  final String? descripcion;

  const TipoTexto({
    required this.idTipoTexto,
    required this.nombres,
    this.descripcion,
  });

  factory TipoTexto.fromJson(Map<String, dynamic> json) => TipoTexto(
        idTipoTexto: json['id_tipo_texto'] as int,
        nombres: json['nombres'] as String? ?? '',
        descripcion: json['descripcion'] as String?,
      );
}

/// Categoría de libros de un tipo de texto (HUE02 / HUD02).
class Categoria {
  final int idCategoria;
  final String nombre;
  final String? descripcion;
  final int idTipoTexto;
  final String? tipoTexto;

  const Categoria({
    required this.idCategoria,
    required this.nombre,
    this.descripcion,
    required this.idTipoTexto,
    this.tipoTexto,
  });

  factory Categoria.fromJson(Map<String, dynamic> json) => Categoria(
        idCategoria: json['id_categoria'] as int,
        nombre: json['nombre'] as String? ?? '',
        descripcion: json['descripcion'] as String?,
        idTipoTexto: json['id_tipo_texto'] as int? ?? 0,
        tipoTexto: json['tipo_texto'] as String?,
      );
}
