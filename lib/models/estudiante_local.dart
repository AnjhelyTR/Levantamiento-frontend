/// Estudiante guardado en el dispositivo (tabla `estudiantes_locales`).
///
/// Lo crea la importación del Excel (HUD03) y se envía al servidor al
/// sincronizar (HUD04). El código del Excel es el DNI. [syncPendiente] indica
/// que el servidor todavía no lo confirmó; [rechazo] guarda el motivo si el
/// servidor lo rechazó.
class EstudianteLocal {
  final int idDocente;
  final String dni;
  final String nombres;
  final String apellidos;
  final int grado;

  /// Número de fila en el Excel de origen, para mostrar errores.
  final int fila;
  final bool syncPendiente;
  final String? rechazo;

  const EstudianteLocal({
    required this.idDocente,
    required this.dni,
    required this.nombres,
    required this.apellidos,
    required this.grado,
    this.fila = 0,
    this.syncPendiente = true,
    this.rechazo,
  });

  String get nombreCompleto => '$apellidos, $nombres';

  bool get fueRechazado => rechazo != null;

  /// Cuerpo de una fila para `POST /api/estudiante/importar`.
  Map<String, dynamic> toSyncJson() => {
        'dni': dni,
        'nombres': nombres,
        'apellidos': apellidos,
        'grado': grado,
        'fila': fila,
      };

  Map<String, Object?> toMap() => {
        'id_docente': idDocente,
        'dni': dni,
        'nombres': nombres,
        'apellidos': apellidos,
        'grado': grado,
        'fila': fila,
        'sync_pendiente': syncPendiente ? 1 : 0,
        'rechazo': rechazo,
      };

  factory EstudianteLocal.fromMap(Map<String, Object?> map) => EstudianteLocal(
        idDocente: map['id_docente'] as int,
        dni: map['dni'] as String,
        nombres: map['nombres'] as String,
        apellidos: map['apellidos'] as String,
        grado: map['grado'] as int,
        fila: (map['fila'] as int?) ?? 0,
        syncPendiente: (map['sync_pendiente'] as int?) == 1,
        rechazo: map['rechazo'] as String?,
      );

  @override
  bool operator ==(Object other) =>
      other is EstudianteLocal &&
      other.idDocente == idDocente &&
      other.dni == dni &&
      other.nombres == nombres &&
      other.apellidos == apellidos &&
      other.grado == grado &&
      other.fila == fila &&
      other.syncPendiente == syncPendiente &&
      other.rechazo == rechazo;

  @override
  int get hashCode => Object.hash(
        idDocente,
        dni,
        nombres,
        apellidos,
        grado,
        fila,
        syncPendiente,
        rechazo,
      );
}

/// Fila del Excel que pasó la validación (todavía sin docente ni estado).
class FilaValida {
  final int fila;
  final String dni;
  final String nombres;
  final String apellidos;
  final int grado;

  const FilaValida({
    required this.fila,
    required this.dni,
    required this.nombres,
    required this.apellidos,
    required this.grado,
  });

  EstudianteLocal aLocal(int idDocente) => EstudianteLocal(
        idDocente: idDocente,
        dni: dni,
        nombres: nombres,
        apellidos: apellidos,
        grado: grado,
        fila: fila,
      );
}

/// Fila del Excel descartada, con su número y el motivo.
class FilaConError {
  final int fila;
  final String? dni;
  final String motivo;

  const FilaConError({required this.fila, this.dni, required this.motivo});
}

/// Resultado de leer un Excel: filas válidas y filas con error.
class ResultadoLectura {
  final List<FilaValida> validas;
  final List<FilaConError> errores;

  const ResultadoLectura({this.validas = const [], this.errores = const []});

  bool get sinFilas => validas.isEmpty && errores.isEmpty;
}

/// Un estudiante que el servidor rechazó al sincronizar.
class RechazoSync {
  final int fila;
  final String? dni;
  final String motivo;

  const RechazoSync({required this.fila, this.dni, required this.motivo});

  factory RechazoSync.fromJson(Map<String, dynamic> json) => RechazoSync(
        fila: json['fila'] as int? ?? 0,
        dni: json['dni'] as String?,
        motivo: json['motivo'] as String? ?? 'Rechazado por el servidor',
      );
}

/// Respuesta de `POST /api/estudiante/importar`.
class ResultadoImportacion {
  final int creados;
  final int actualizados;
  final List<RechazoSync> rechazados;

  const ResultadoImportacion({
    this.creados = 0,
    this.actualizados = 0,
    this.rechazados = const [],
  });

  factory ResultadoImportacion.fromJson(Map<String, dynamic> json) =>
      ResultadoImportacion(
        creados: json['creados'] as int? ?? 0,
        actualizados: json['actualizados'] as int? ?? 0,
        rechazados: ((json['rechazados'] as List?) ?? const [])
            .map((e) => RechazoSync.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
