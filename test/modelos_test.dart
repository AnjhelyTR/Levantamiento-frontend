import 'package:flutter_application_01/models/cuestionario.dart';
import 'package:flutter_application_01/models/estudiante.dart';
import 'package:flutter_application_01/models/estudiante_libro.dart';
import 'package:flutter_application_01/models/libro.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Estudiante: fromJson / toJson con las columnas de la tabla', () {
    final json = {
      'id_estudiante': 7,
      'dni': '12345678',
      'nombres': 'Ana',
      'apellidos': 'Perez',
      'fecha_nacimiento': '2016-03-01',
      'cantidad_copas': 12,
      'estado': 'AC',
      'id_docente': 4,
      'id_grado': 3,
      'grado': '3.º grado',
    };

    final estudiante = Estudiante.fromJson(json);

    expect(estudiante.nombreCompleto, 'Ana Perez');
    expect(estudiante.activo, isTrue);
    expect(estudiante.cantidadCopas, 12);
    expect(estudiante.toJson(), json);
  });

  test('Perfil arma el indicador "7 de 10"', () {
    final perfil = Perfil.fromJson({
      'id_estudiante': 7,
      'dni': '12345678',
      'nombres': 'Ana',
      'apellidos': 'Perez',
      'estado': 'AC',
      'id_grado': 3,
      'edad': 10,
      'descargas_activas': 7,
      'limite_descargas': 10,
    });

    expect(perfil.textoCupo, '7 de 10');
    expect(perfil.cupoLleno, isFalse);
  });

  test('Libro lee autor, categoría y estado del estudiante', () {
    final libro = Libro.fromJson({
      'id_libro': 2,
      'titulo': 'El patito feo',
      'descripcion': 'Un patito diferente',
      'edad_recomendada': 6,
      'estado': 'AC',
      'id_categoria': 1,
      'categoria': 'Cuentos',
      'autor': 'Cuento tradicional',
      'total_paginas': 5,
      'descargado': true,
      'terminado': false,
      'paginas_leidas': 3,
      'pagina_actual': 4,
    });

    expect(libro.autor, 'Cuento tradicional');
    expect(libro.categoria, 'Cuentos');
    expect(libro.descargado, isTrue);
    expect(libro.paginasLeidas, 3);
  });

  test('LibroContenido se guarda y se recupera igual', () {
    const contenido = LibroContenido(
      idLibro: 2,
      titulo: 'El patito feo',
      categoria: 'Cuentos',
      totalPaginas: 2,
      paginas: [
        PaginaContenido(numeroPagina: 1, contenido: 'uno'),
        PaginaContenido(numeroPagina: 2, contenido: 'dos'),
      ],
    );

    final copia = LibroContenido.fromJson(contenido.toJson());

    expect(copia.paginas, hasLength(2));
    expect(copia.contenidoDe(2), 'dos');
    expect(copia.contenidoDe(3), isNull);
  });

  test('EstudianteLibro interpreta SI / NO', () {
    final fila = EstudianteLibro.fromJson({
      'id_estudiante': 7,
      'id_libro': 2,
      'titulo': 'T',
      'total_paginas': 5,
      'estado_descarga': 'NO',
      'fecha_eliminacion': '2026-11-16T10:00:00',
      'paginas_leidas': 5,
      'terminado': 'SI',
    });

    expect(fila.descargado, isFalse);
    expect(fila.estaTerminado, isTrue);
    expect(fila.paginasLeidas, 5);
  });

  test('Cuestionario no trae la respuesta correcta', () {
    final cuestionario = Cuestionario.fromJson({
      'id_cuestionario': 9,
      'id_libro': 2,
      'titulo': 'Q',
      'intentos': 0,
      'total': 1,
      'preguntas': [
        {
          'id_pregunta': 1,
          'orden': 1,
          'enunciado': 'P',
          'opciones': [
            {'id_opcion': 10, 'texto': 'a'},
            {'id_opcion': 11, 'texto': 'b'},
          ],
        },
      ],
    });

    expect(cuestionario.yaCompletado, isFalse);
    expect(cuestionario.preguntas.single.opciones, hasLength(2));
  });
}
