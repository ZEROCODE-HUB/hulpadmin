import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '/backend/marcadores_solicitud.dart';
import '/components/hulp_date_range_picker_widget.dart';
import '/flutter_flow/flutter_flow_theme.dart';
import '/flutter_flow/custom_functions.dart' as functions;

String _normKey(String? value) {
  var text = value?.trim().toLowerCase() ?? '';
  for (final pair in const [
    ['á', 'a'],
    ['é', 'e'],
    ['í', 'i'],
    ['ó', 'o'],
    ['ú', 'u'],
    ['ü', 'u'],
    ['ñ', 'n'],
  ]) {
    text = text.replaceAll(pair[0], pair[1]);
  }
  return text;
}

String? _resolveMenuValue(String? selected, List<String> options) {
  if (selected == null || selected.trim().isEmpty) return '';
  if (options.contains(selected)) return selected;
  final key = _normKey(selected);
  for (final option in options) {
    if (_normKey(option) == key) return option;
  }
  return '';
}

class SolicitudesFilterBar extends StatelessWidget {
  const SolicitudesFilterBar({
    super.key,
    required this.estadoOptions,
    required this.servicioOptions,
    required this.ciudadOptions,
    required this.dropDownValue1,
    required this.dropDownValue2,
    required this.dropDownValue3,
    required this.dateStart,
    required this.dateEnd,
    required this.resultCount,
    required this.onEstadoChanged,
    required this.onServicioChanged,
    required this.onCiudadChanged,
    required this.onDateRangeSelected,
    required this.onDateReset,
    required this.onLimpiarTodos,
    this.mostrarMas = false,
    this.onMostrarMas,
    this.pago,
    this.facturacion,
    this.fe,
    this.origen,
    this.marcador,
    this.asignacion,
    this.onPagoChanged,
    this.onFacturacionChanged,
    this.onFeChanged,
    this.onOrigenChanged,
    this.onMarcadorChanged,
    this.onAsignacionChanged,
  });

  final List<String> estadoOptions;
  final List<String> servicioOptions;
  final List<String> ciudadOptions;
  final String? dropDownValue1;
  final String? dropDownValue2;
  final String? dropDownValue3;
  final DateTime? dateStart;
  final DateTime? dateEnd;
  final int resultCount;
  final ValueChanged<String?> onEstadoChanged;
  final ValueChanged<String?> onServicioChanged;
  final ValueChanged<String?> onCiudadChanged;
  final void Function(DateTime start, DateTime end) onDateRangeSelected;
  final VoidCallback onDateReset;
  final VoidCallback onLimpiarTodos;
  final bool mostrarMas;
  final VoidCallback? onMostrarMas;
  final String? pago;
  final String? facturacion;
  final String? fe;
  final String? origen;
  final String? marcador;
  final String? asignacion;
  final ValueChanged<String?>? onPagoChanged;
  final ValueChanged<String?>? onFacturacionChanged;
  final ValueChanged<String?>? onFeChanged;
  final ValueChanged<String?>? onOrigenChanged;
  final ValueChanged<String?>? onMarcadorChanged;
  final ValueChanged<String?>? onAsignacionChanged;

  static const _pagoLabels = {'pagado': 'Recibido', 'pendiente': 'Pendiente'};
  static const _facturacionLabels = {
    'facturada': 'Facturada',
    'sin_facturar': 'Sin facturar',
  };
  static const _feLabels = {'si': 'Sí', 'no': 'No'};
  static const _asignacionLabels = {
    'asignado': 'Asignado',
    'sin_asignar': 'Sin asignar',
  };
  static const _origenLabels = {
    'app': 'App',
    'externo': 'Externo',
    'por_confirmar': 'Por confirmar',
  };

  @override
  Widget build(BuildContext context) {
    final bodyStyle = FlutterFlowTheme.of(context).bodyMedium.override(
          font: GoogleFonts.inter(),
          fontSize: 15.0,
          letterSpacing: 0.0,
        );

    Widget estado() => _buildDropdown(
          context,
          title: 'Estado',
          options: estadoOptions,
          selected: dropDownValue1,
          onChanged: onEstadoChanged,
          bodyStyle: bodyStyle,
          optionLabels: _estadoLabels(estadoOptions),
          allLabel: 'Todos',
        );
    Widget servicio() => _buildDropdown(
          context,
          title: 'Servicio',
          options: servicioOptions,
          selected: dropDownValue2,
          onChanged: onServicioChanged,
          bodyStyle: bodyStyle,
          allLabel: 'Todos',
        );
    Widget ciudad() => _buildDropdown(
          context,
          title: 'Ciudad',
          options: ciudadOptions,
          selected: dropDownValue3,
          onChanged: onCiudadChanged,
          bodyStyle: bodyStyle,
          allLabel: 'Todas',
        );
    Widget fecha() => HulpDateRangePickerWidget(
          expandido: true,
          showDropdownIcon: true,
          dateStart: dateStart,
          dateEnd: dateEnd,
          onDateRangeSelected: onDateRangeSelected,
          onReset: onDateReset,
        );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x7C766C4D), width: 0.7),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: LayoutBuilder(builder: (context, size) {
        final columns =
            size.maxWidth >= 1000 ? 4 : (size.maxWidth >= 600 ? 2 : 1);
        final fieldWidth = (size.maxWidth - (columns - 1) * 16) / columns;
        Widget extra(String title, Map<String, String> options, String? value,
                ValueChanged<String?>? onChanged, String allLabel) =>
            _buildDropdown(context,
                title: title,
                options: options.keys.toList(),
                optionLabels: options,
                selected: value,
                onChanged: onChanged ?? (_) {},
                bodyStyle: bodyStyle,
                allLabel: allLabel);
        final toggle = OutlinedButton(
          onPressed: onMostrarMas,
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF0B6244),
            side: const BorderSide(color: Color(0xFF0B6244)),
            minimumSize: const Size(150, 48),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Text('Más filtros'),
            const SizedBox(width: 8),
            Icon(mostrarMas
                ? Icons.keyboard_arrow_up
                : Icons.keyboard_arrow_down),
          ]),
        );
        final mainFields = [estado(), servicio(), ciudad(), fecha()];
        final advancedFields = [
          extra('Pago', _pagoLabels, pago, onPagoChanged, 'Todos'),
          extra('Facturación', _facturacionLabels, facturacion,
              onFacturacionChanged, 'Todas'),
          extra('FE', _feLabels, fe, onFeChanged, 'Todas'),
          extra('Origen', _origenLabels, origen, onOrigenChanged, 'Todos'),
          if (onAsignacionChanged != null)
            extra('Asignación', _asignacionLabels, asignacion,
                onAsignacionChanged, 'Todos'),
          if (onMarcadorChanged != null)
            extra('Marcador', opcionesFiltroMarcador, marcador,
                onMarcadorChanged, 'Todos'),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (size.maxWidth >= 1000)
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (final control in mainFields) ...[
                  Expanded(child: control),
                  const SizedBox(width: 16),
                ],
                toggle,
              ])
            else ...[
              Wrap(spacing: 16, runSpacing: 16, children: [
                for (final control in mainFields)
                  SizedBox(width: fieldWidth, child: control),
              ]),
              const SizedBox(height: 12),
              Align(alignment: Alignment.centerRight, child: toggle),
            ],
            if (mostrarMas) ...[
              const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Divider(height: 1)),
              if (size.maxWidth >= 1000)
                Row(
                  spacing: 16,
                  children: [
                    for (final control in advancedFields)
                      Expanded(child: control),
                  ],
                )
              else
                Wrap(spacing: 16, runSpacing: 16, children: [
                  for (final control in advancedFields)
                    SizedBox(width: fieldWidth, child: control),
                ]),
            ],
            _buildFiltrosActivos(bodyStyle),
          ],
        );
      }),
    );
  }

  Widget _buildFiltrosActivos(TextStyle bodyStyle) {
    final formato = DateFormat('dd/MM/yyyy');
    final filtros = <(String, String?, VoidCallback?)>[
      (
        'Estado',
        _estadoLabels(estadoOptions)[
                _resolveMenuValue(dropDownValue1, estadoOptions)] ??
            dropDownValue1,
        () => onEstadoChanged(null),
      ),
      ('Servicio', dropDownValue2, () => onServicioChanged(null)),
      ('Ciudad', dropDownValue3, () => onCiudadChanged(null)),
      if (dateStart != null && dateEnd != null)
        (
          'Fecha',
          '${formato.format(dateStart!)} – ${formato.format(dateEnd!)}',
          onDateReset,
        ),
      (
        'Pago',
        _pagoLabels[pago],
        onPagoChanged == null ? null : () => onPagoChanged!(null),
      ),
      (
        'Facturación',
        _facturacionLabels[facturacion],
        onFacturacionChanged == null ? null : () => onFacturacionChanged!(null),
      ),
      (
        'FE',
        _feLabels[fe],
        onFeChanged == null ? null : () => onFeChanged!(null),
      ),
      (
        'Origen',
        _origenLabels[origen],
        onOrigenChanged == null ? null : () => onOrigenChanged!(null),
      ),
      (
        'Asignación',
        _asignacionLabels[asignacion],
        onAsignacionChanged == null ? null : () => onAsignacionChanged!(null),
      ),
      if (onMarcadorChanged != null)
        (
          'Marcador',
          opcionesFiltroMarcador[marcador],
          () => onMarcadorChanged!(null),
        ),
    ].where((filtro) => filtro.$2?.trim().isNotEmpty ?? false).toList();
    if (filtros.isEmpty) return const SizedBox.shrink();

    const verde = Color(0xFF0B6244);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(height: 1),
        ),
        LayoutBuilder(builder: (context, size) {
          return Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              SizedBox(
                width:
                    size.maxWidth >= 600 ? size.maxWidth - 160 : size.maxWidth,
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Text('Filtros activos:',
                        style: bodyStyle.copyWith(
                            fontSize: 13, fontWeight: FontWeight.w600)),
                    for (final filtro in filtros)
                      InputChip(
                        label: Text(
                          '${filtro.$1}: ${filtro.$2}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        labelStyle: bodyStyle.copyWith(fontSize: 13),
                        backgroundColor: const Color(0xFFDFF2DF),
                        side: BorderSide.none,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8)),
                        deleteIcon: const Icon(Icons.close, size: 16),
                        deleteIconColor: verde,
                        deleteButtonTooltipMessage:
                            'Quitar filtro ${filtro.$1}',
                        onDeleted: filtro.$3,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: onLimpiarTodos,
                icon: const Icon(Icons.highlight_off, size: 20),
                label: const Text('Limpiar todos'),
                style: TextButton.styleFrom(
                  foregroundColor: verde,
                  textStyle: bodyStyle.copyWith(
                      fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }

  Map<String, String> _estadoLabels(List<String> options) {
    if (options.isEmpty) return const {};
    final labels = functions.getStatus(options);
    return {
      for (var index = 0; index < options.length; index++)
        options[index]: labels[index],
    };
  }

  Widget _buildDropdown(
    BuildContext context, {
    required String title,
    required List<String> options,
    required String? selected,
    required ValueChanged<String?> onChanged,
    required TextStyle bodyStyle,
    required String allLabel,
    Map<String, String> optionLabels = const {},
  }) {
    final selectedValue = _resolveMenuValue(selected, options);
    final fullOptions = ['', ...options];

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFFBFAF9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
              color: selectedValue == ''
                  ? const Color(0xFFD8D8D8)
                  : const Color(0xFF0B6244)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(10, 0, 5, 0),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              isExpanded: true,
              itemHeight: null,
              value: selectedValue,
              icon: Icon(
                Icons.keyboard_arrow_down_rounded,
                color: FlutterFlowTheme.of(context).secondaryText,
                size: 23,
              ),
              style: bodyStyle,
              selectedItemBuilder: (context) => [
                _selectedLabel('$title: $allLabel', bodyStyle),
                for (final option in options)
                  _selectedLabel(
                    '$title: ${optionLabels[option] ?? option}',
                    bodyStyle,
                  ),
              ],
              items: fullOptions
                  .map((option) => DropdownMenuItem<String>(
                        value: option,
                        child: Text(
                          option.isEmpty
                              ? allLabel
                              : (optionLabels[option] ?? option),
                          style: bodyStyle,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ))
                  .toList(),
              onChanged: (value) => onChanged(value == '' ? null : value),
            ),
          ),
        ),
      ),
    );
  }

  Widget _selectedLabel(String text, TextStyle style) => Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      );
}
