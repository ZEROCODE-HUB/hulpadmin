import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '/backend/facturacion_solicitudes.dart';
import '/flutter_flow/flutter_flow_theme.dart';

class PerfilFeForm extends StatefulWidget {
  const PerfilFeForm({
    super.key,
    this.inicial = const {},
    this.ciudades = const [],
    this.registro = false,
    this.nombreContacto,
    this.correoContacto,
    required this.onChanged,
  });

  final Map<String, dynamic> inicial;
  final List<String> ciudades;
  final bool registro;
  final String? nombreContacto, correoContacto;
  final ValueChanged<Map<String, dynamic>> onChanged;

  @override
  State<PerfilFeForm> createState() => PerfilFeFormState();
}

class PerfilFeFormState extends State<PerfilFeForm> {
  final _form = GlobalKey<FormState>();
  final _textos = <String, TextEditingController>{};
  late bool _requiereFe;
  String? _persona, _documento, _ciudad;

  @override
  void initState() {
    super.initState();
    _requiereFe = widget.inicial['requiere_fe'] == true;
    _persona = widget.inicial['tipo_persona'] as String?;
    _documento = widget.inicial['tipo_documento'] as String?;
    _ciudad = widget.inicial['ciudad_facturacion'] as String?;
    for (final campo in camposPerfilFe.keys.where(
      (k) => !const {'tipo_persona', 'tipo_documento', 'ciudad_facturacion'}
          .contains(k),
    )) {
      _textos[campo] =
          TextEditingController(text: widget.inicial[campo] as String?);
    }
  }

  bool validar() => _form.currentState?.validate() ?? false;

  void _cambio() {
    widget.onChanged({
      'requiere_fe': _requiereFe,
      'tipo_persona': _persona,
      'tipo_documento': _documento,
      'ciudad_facturacion': _ciudad,
      for (final campo in _textos.entries)
        campo.key:
            campo.value.text.trim().isEmpty ? null : campo.value.text.trim(),
    });
    setState(() {});
  }

  @override
  void dispose() {
    for (final controller in _textos.values) {
      controller.dispose();
    }
    super.dispose();
  }

  InputDecoration _decoracion({IconData? icono}) {
    final borde = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: const BorderSide(color: Color(0xFFD5D0CA)),
    );
    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: const Color(0xFFFBFAF9),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      enabledBorder: borde,
      border: borde,
      prefixIcon: icono == null ? null : Icon(icono, size: 18),
      prefixIconConstraints: const BoxConstraints(minWidth: 36),
    );
  }

  Widget _campo(String clave, Widget control) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(camposPerfilFe[clave]!,
              style: FlutterFlowTheme.of(context).bodyMedium),
          const SizedBox(height: 5),
          control,
        ],
      );

  Widget _texto(
    String clave, {
    required int limite,
    bool numerico = false,
    bool correo = false,
    int lineas = 1,
  }) =>
      _campo(
        clave,
        TextFormField(
          controller: _textos[clave],
          decoration: _decoracion(icono: correo ? Icons.mail_outline : null),
          maxLines: lineas,
          keyboardType: numerico
              ? TextInputType.number
              : correo
                  ? TextInputType.emailAddress
                  : null,
          inputFormatters: [
            if (numerico) FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(limite),
          ],
          validator: correo
              ? (v) => v == null ||
                      v.trim().isEmpty ||
                      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v.trim())
                  ? null
                  : 'Ingresa un correo válido.'
              : null,
          onChanged: (_) => _cambio(),
        ),
      );

  Widget _selector(
    String clave,
    String? valor,
    Map<String, String> opciones,
    ValueChanged<String?> seleccionar,
  ) =>
      _campo(
        clave,
        DropdownButtonFormField<String>(
          initialValue: valor,
          isExpanded: true,
          decoration: _decoracion(),
          hint: const Text('Seleccionar…'),
          items: [
            for (final opcion in opciones.entries)
              DropdownMenuItem(
                value: opcion.key,
                child: Text(opcion.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) {
            seleccionar(v);
            _cambio();
          },
        ),
      );

  Widget _panel(String titulo, List<Widget> items) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFE0DDDA)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: const Color(0xFFE0F1E8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(titulo,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 16)),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: items,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final tema = FlutterFlowTheme.of(context);
    final ciudades = {...widget.ciudades, if (_ciudad != null) _ciudad!};
    final identificacion = _panel('Identificación fiscal', [
      _selector(
          'tipo_persona',
          _persona,
          const {'natural': 'Natural', 'juridica': 'Jurídica'},
          (v) => _persona = v),
      _texto('nombre_razon_social', limite: 200),
      LayoutBuilder(builder: (context, constraints) {
        final tipo = _selector(
            'tipo_documento', _documento, const {'CC': 'CC', 'NIT': 'NIT'},
            (v) {
          _documento = v;
          if (v != 'NIT') _textos['digito_verificacion']!.clear();
        });
        final numero = _texto('numero_documento', limite: 30, numerico: true);
        final dv = _documento == 'NIT'
            ? _texto('digito_verificacion', limite: 1, numerico: true)
            : null;
        if (constraints.maxWidth < 310) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [tipo, numero, if (dv != null) dv],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Expanded(flex: 4, child: tipo),
            Expanded(flex: 5, child: numero),
            if (dv != null) SizedBox(width: 54, child: dv),
          ],
        );
      }),
    ]);
    final contacto = _panel('Contacto de facturación', [
      _texto('correo_fe', limite: 254, correo: true),
      _selector('ciudad_facturacion', _ciudad, {for (final c in ciudades) c: c},
          (v) => _ciudad = v),
      _texto('direccion_facturacion', limite: 500, lineas: 2),
    ]);
    final faltanDatos = _requiereFe &&
        (_persona == null ||
            _documento == null ||
            _ciudad == null ||
            _textos.entries.any((e) =>
                (e.key != 'digito_verificacion' || _documento == 'NIT') &&
                e.value.text.trim().isEmpty));
    final sugerencias = <String, String?>{
      'nombre_razon_social':
          _persona == 'juridica' ? null : widget.nombreContacto,
      'correo_fe': widget.correoContacto,
    }.entries.where((e) =>
        _textos[e.key]!.text.trim().isEmpty &&
        e.value?.trim().isNotEmpty == true);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          if (widget.registro)
            const Text('Datos de facturación',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
          Container(
            decoration: BoxDecoration(
                color: const Color(0xFFFBFAF9),
                border: Border.all(color: const Color(0xFFE0DDDA)),
                borderRadius: BorderRadius.circular(9)),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Wrap(
              spacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text('Requiere FE por defecto',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                RadioGroup<bool>(
                  groupValue: _requiereFe,
                  onChanged: (v) {
                    _requiereFe = v ?? false;
                    _cambio();
                  },
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Radio<bool>(value: true),
                      Text('Sí'),
                      SizedBox(width: 8),
                      Radio<bool>(value: false),
                      Text('No')
                    ],
                  ),
                ),
                Text(
                    widget.registro
                        ? 'Podrás cambiarlo para cada solicitud.'
                        : 'La elección de cada solicitud se guarda por separado.',
                    style: tema.bodySmall.copyWith(color: tema.secondaryText)),
              ],
            ),
          ),
          LayoutBuilder(builder: (context, constraints) {
            if (constraints.maxWidth < 720) {
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [identificacion, contacto]);
            }
            return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 16,
                children: [
                  Expanded(child: identificacion),
                  Expanded(child: contacto)
                ]);
          }),
          Text(
            widget.registro
                ? 'Los datos de facturación pueden ser distintos de los datos de contacto.'
                : 'Actualizar el perfil no modifica las solicitudes existentes.',
            style: tema.bodySmall.copyWith(color: tema.secondaryText),
          ),
          if (sugerencias.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () {
                  for (final sugerencia in sugerencias) {
                    _textos[sugerencia.key]!.text = sugerencia.value!.trim();
                  }
                  _cambio();
                },
                child: const Text('Usar datos de contacto'),
              ),
            ),
          if (faltanDatos)
            Text(
                'Completa los datos pendientes antes de emitir la factura personalizada.',
                style: tema.bodySmall.copyWith(color: const Color(0xFF875D11))),
        ],
      ),
    );
  }
}
