import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app.dart';
import '../../viewmodels/libro_form_viewmodel.dart';
import '../widgets/comunes.dart';

/// El docente registra un libro nuevo con grado, tipo de texto y categoría,
/// subiendo un PDF o pegando el texto completo (se divide en páginas solo).
class LibroFormScreen extends StatefulWidget {
  const LibroFormScreen({super.key});

  @override
  State<LibroFormScreen> createState() => _LibroFormScreenState();
}

class _LibroFormScreenState extends State<LibroFormScreen> {
  final _formulario = GlobalKey<FormState>();
  final _titulo = TextEditingController();
  final _descripcion = TextEditingController();
  final _autorNombres = TextEditingController();
  final _autorApellidos = TextEditingController();
  final _texto = TextEditingController();
  DateTime? _fechaPublicacion;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LibroFormViewModel>().cargar();
    });
  }

  @override
  void dispose() {
    for (final c in [_titulo, _descripcion, _autorNombres, _autorApellidos, _texto]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _elegirPdf(LibroFormViewModel vm) async {
    final archivos = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (archivos.isEmpty || !mounted) return;
    final archivo = archivos.first;
    final bytes = await archivo.readAsBytes();
    if (!mounted) return;
    final error = vm.fijarPdf(bytes, archivo.name);
    if (error != null) mostrarAviso(context, error, tipo: TipoAviso.error);
  }

  Future<void> _elegirFecha() async {
    final hoy = DateTime.now();
    final fecha = await showDatePicker(
      context: context,
      firstDate: DateTime(1800),
      lastDate: hoy,
      initialDate: _fechaPublicacion ?? hoy,
    );
    if (fecha != null) setState(() => _fechaPublicacion = fecha);
  }

  String? get _fechaIso => _fechaPublicacion?.toIso8601String().substring(0, 10);

  Future<void> _guardar(LibroFormViewModel vm) async {
    if (!(_formulario.currentState?.validate() ?? false)) return;
    final exito = await vm.guardar(
      titulo: _titulo.text,
      descripcion: _descripcion.text,
      autorNombres: _autorNombres.text,
      autorApellidos: _autorApellidos.text,
      fechaPublicacion: _fechaIso,
      texto: _texto.text,
    );
    if (!mounted) return;
    if (!exito) {
      mostrarAviso(context, mensajeAmable(vm.errorMessage), tipo: TipoAviso.error);
      return;
    }
    final libro = vm.creado!;
    mostrarAviso(
      context,
      '"${libro.titulo}" quedó registrado con ${libro.totalPaginas} páginas',
      tipo: TipoAviso.exito,
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<LibroFormViewModel>();

    Widget cuerpo;
    if (!vm.catalogosListos && vm.uiState == UiState.error) {
      cuerpo = EstadoMensaje.error(
        mensaje: mensajeAmable(vm.errorMessage),
        alReintentar: vm.cargar,
      );
    } else if (!vm.catalogosListos) {
      cuerpo = const EstadoCarga(texto: 'Preparando el formulario…');
    } else {
      cuerpo = _formularioLibro(vm);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Agregar libro')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: cuerpo,
          ),
        ),
      ),
    );
  }

  Widget _formularioLibro(LibroFormViewModel vm) {
    const espacio = SizedBox(height: 16);
    return Form(
      key: _formulario,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextFormField(
            controller: _titulo,
            maxLength: 150,
            decoration: const InputDecoration(labelText: 'Título *'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe el título' : null,
          ),
          TextFormField(
            controller: _descripcion,
            maxLength: 2000,
            maxLines: 3,
            minLines: 1,
            decoration: const InputDecoration(labelText: 'Descripción'),
          ),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _autorNombres,
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: 'Nombres del autor *'),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Escribe el nombre' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _autorApellidos,
                  maxLength: 100,
                  decoration: const InputDecoration(labelText: 'Apellidos del autor'),
                ),
              ),
            ],
          ),
          DropdownButtonFormField<int>(
            initialValue: vm.idGrado,
            decoration: const InputDecoration(
              labelText: 'Grado *',
              helperText: 'Define la edad recomendada del libro',
            ),
            items: [
              for (final g in vm.grados)
                DropdownMenuItem(value: g.idGrado, child: Text('${g.nombres} · ${g.nivel}')),
            ],
            onChanged: vm.elegirGrado,
            validator: (v) => v == null ? 'Elige el grado' : null,
          ),
          espacio,
          DropdownButtonFormField<int>(
            initialValue: vm.idTipoTexto,
            decoration: const InputDecoration(labelText: 'Tipo de texto *'),
            items: [
              for (final t in vm.tiposTexto)
                DropdownMenuItem(value: t.idTipoTexto, child: Text(t.nombres)),
            ],
            onChanged: vm.elegirTipoTexto,
            validator: (v) => v == null ? 'Elige el tipo de texto' : null,
          ),
          espacio,
          DropdownButtonFormField<int>(
            key: ValueKey(vm.idTipoTexto),
            initialValue: vm.idCategoria,
            decoration: InputDecoration(
              labelText: 'Categoría *',
              helperText: vm.idTipoTexto == null
                  ? 'Primero elige el tipo de texto'
                  : (vm.cargandoCategorias ? 'Cargando categorías…' : null),
            ),
            items: [
              for (final c in vm.categorias)
                DropdownMenuItem(value: c.idCategoria, child: Text(c.nombre)),
            ],
            onChanged: vm.categorias.isEmpty ? null : vm.elegirCategoria,
            validator: (v) => v == null ? 'Elige la categoría' : null,
          ),
          espacio,
          OutlinedButton.icon(
            icon: const Icon(Icons.event),
            label: Text(_fechaIso == null
                ? 'Fecha de publicación (opcional)'
                : 'Publicado el $_fechaIso'),
            onPressed: _elegirFecha,
          ),
          const SizedBox(height: 24),
          const Text(
            'Contenido del libro',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          SegmentedButton<OrigenContenido>(
            segments: const [
              ButtonSegment(
                value: OrigenContenido.texto,
                icon: Icon(Icons.notes),
                label: Text('Pegar texto'),
              ),
              ButtonSegment(
                value: OrigenContenido.pdf,
                icon: Icon(Icons.picture_as_pdf),
                label: Text('Subir PDF'),
              ),
            ],
            selected: {vm.origen},
            onSelectionChanged: (s) => vm.elegirOrigen(s.first),
          ),
          espacio,
          if (vm.origen == OrigenContenido.texto)
            TextFormField(
              controller: _texto,
              minLines: 8,
              maxLines: 16,
              decoration: const InputDecoration(
                labelText: 'Texto completo del libro',
                helperText: 'Separa los párrafos con una línea en blanco. '
                    'Se divide en páginas automáticamente.',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            )
          else
            Card(
              child: ListTile(
                leading: const Icon(Icons.picture_as_pdf, color: ColoresBooki.alerta),
                title: Text(vm.nombrePdf ?? 'Ningún PDF elegido'),
                subtitle: Text(vm.pdf == null
                    ? 'Máximo 25 MB'
                    : '${(vm.pdf!.length / 1024 / 1024).toStringAsFixed(1)} MB'),
                trailing: Wrap(
                  children: [
                    if (vm.pdf != null)
                      IconButton(
                        tooltip: 'Quitar',
                        icon: const Icon(Icons.close),
                        onPressed: vm.quitarPdf,
                      ),
                    TextButton(
                      onPressed: () => _elegirPdf(vm),
                      child: Text(vm.pdf == null ? 'Elegir PDF' : 'Cambiar'),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 24),
          FilledButton.icon(
            icon: vm.guardando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save),
            label: Text(vm.guardando ? 'Guardando…' : 'Registrar libro'),
            onPressed: vm.guardando ? null : () => _guardar(vm),
          ),
        ],
      ),
    );
  }
}
