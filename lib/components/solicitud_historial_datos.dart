import 'package:intl/intl.dart';
import '/backend/agenda_solicitudes.dart';

enum TipoActividadSolicitud {
  creada,
  aceptada,
  enCamino,
  iniciada,
  finalizada,
  financiera,
  horaOperativa,
  asignacion,
  marcador,
  confirmacionWhatsApp,
}

typedef CambioSolicitud = ({String campo, String anterior, String nuevo});

class ActividadSolicitud {
  const ActividadSolicitud({
    required this.tipo,
    required this.titulo,
    required this.fecha,
    this.autor,
    this.motivo,
    this.cambios = const [],
  });

  final TipoActividadSolicitud tipo;
  final String titulo;
  final DateTime fecha;
  final String? autor;
  final String? motivo;
  final List<CambioSolicitud> cambios;

  bool get esCambio =>
      tipo == TipoActividadSolicitud.financiera ||
      tipo == TipoActividadSolicitud.horaOperativa;

  // Colombia usa UTC−5 durante todo el año para las fechas de Hulp.
  DateTime get fechaColombia => relojBogota(fecha);
}

const _operaciones = {
  'aceptar': (TipoActividadSolicitud.aceptada, 'Solicitud aceptada'),
  'en_camino': (TipoActividadSolicitud.enCamino, 'En camino'),
  'activar_admin': (
    TipoActividadSolicitud.enCamino,
    'Solicitud marcada como Activo',
  ),
  'empece': (TipoActividadSolicitud.iniciada, 'Servicio iniciado'),
  'iniciar_admin': (
    TipoActividadSolicitud.iniciada,
    'Solicitud marcada como En curso',
  ),
  'termine': (TipoActividadSolicitud.finalizada, 'Servicio finalizado'),
  'finalizar_admin': (TipoActividadSolicitud.finalizada, 'Servicio finalizado'),
  'corregir_hora_agenda': (
    TipoActividadSolicitud.horaOperativa,
    'Hora operativa corregida'
  ),
  'publicar_oferta': (
    TipoActividadSolicitud.asignacion,
    'Asignación actualizada'
  ),
  'programar_oferta': (
    TipoActividadSolicitud.asignacion,
    'Publicación programada'
  ),
  'rechazar_oferta': (TipoActividadSolicitud.asignacion, 'Oferta rechazada'),
  'vencer_oferta': (TipoActividadSolicitud.asignacion, 'Venció sin aceptación'),
  'reabrir_medianoche': (
    TipoActividadSolicitud.asignacion,
    'Oferta abierta a medianoche'
  ),
  'reabrir_corte_directa': (
    TipoActividadSolicitud.asignacion,
    'Oferta abierta por falta de respuesta al corte de las 6:00 p. m.'
  ),
  'cancelar_proveedor': (
    TipoActividadSolicitud.asignacion,
    'Cancelación del proveedor'
  ),
  'reemplazar_proveedor': (
    TipoActividadSolicitud.asignacion,
    'Proveedor reemplazado'
  ),
  'perfil_enviado': (TipoActividadSolicitud.asignacion, 'Perfil enviado'),
  'marcador_revision_activado': (
    TipoActividadSolicitud.marcador,
    'Revisión activada'
  ),
  'marcador_revision_retirado': (
    TipoActividadSolicitud.marcador,
    'Revisión retirada'
  ),
  'marcador_cambio_activado': (
    TipoActividadSolicitud.marcador,
    'Cambio activado'
  ),
  'marcador_cambio_retirado': (
    TipoActividadSolicitud.marcador,
    'Cambio retirado'
  ),
  'facturar': (TipoActividadSolicitud.financiera, 'Factura registrada'),
  'desmarcar_factura': (TipoActividadSolicitud.financiera, 'Factura desmarcada'),
  'confirmar_whatsapp': (
    TipoActividadSolicitud.confirmacionWhatsApp,
    'Confirmada por WhatsApp',
  ),
};

const _camposEditables = {
  'precio_base': ('Precio lista', 'Precio lista actualizado'),
  'precio': ('Precio pagado', 'Precio pagado actualizado'),
  'motivo_precio_pagado': (
    'Motivo del cambio',
    'Motivo del cambio actualizado'
  ),
  'adelanto_proveedor': (
    'Adelanto al proveedor',
    'Adelanto al proveedor actualizado'
  ),
  'adelanto_motivo': ('Motivo del adelanto', 'Motivo del adelanto actualizado'),
  'aplica_wompi': ('Paga por Wompi', 'Recargo de Wompi actualizado'),
  'aplica_ajuste_iva': ('Ajuste IVA', 'Ajuste IVA actualizado'),
  'requiere_fe': ('Requiere FE', 'Requiere FE actualizado'),
};

const _resultados = {
  'materiales_total': 'Total de materiales',
  'pago_proveedor': 'Pago proveedor',
  'saldo_transferir': 'Saldo a transferir',
  'comision_base': 'Comisión base',
  'comision_hulp_iva': 'Comisión Hulp + IVA',
  'comision_neta_hulp': 'Comisión neta Hulp',
  'iva_valor': 'IVA',
  'comision_efectiva': 'Comisión efectiva',
  'wompi_valor': 'Wompi',
  'ajuste_iva_valor': 'Valor del ajuste IVA',
  'total_cliente': 'Total cliente',
};

String? _texto(Object? value) {
  final texto = value?.toString().trim();
  return texto == null || texto.isEmpty ? null : texto;
}

String? _autor(Map? autor) {
  final origen = switch (autor?['rol']) {
    'proveedor' => 'App de proveedora',
    'administrador' => 'Web Admin',
    'usuario' => 'App del cliente',
    _ => null,
  };
  final nombre = _texto(autor?['nombre']);
  final partes = [origen, nombre].whereType<String>().join(' · ');
  return partes.isEmpty ? null : partes;
}

num? _numero(Object? valor) => num.tryParse(valor?.toString() ?? '');

final _decimales = NumberFormat.decimalPattern('es_CO')
  ..maximumFractionDigits = 6;

String _moneda(Object? valor) {
  final numero = _numero(valor);
  return numero == null ? '—' : '\$${_decimales.format(numero)}';
}

String _valorEditable(String campo, Object? valor) {
  return switch (campo) {
    'precio_base' || 'precio' || 'adelanto_proveedor' => _moneda(valor),
    'aplica_wompi' || 'aplica_ajuste_iva' || 'requiere_fe' => switch (valor) {
        true => 'Sí',
        false => 'No',
        _ => '—',
      },
    _ => _texto(valor) ?? '—',
  };
}

String _valorCalculado(String campo, Object? valor) {
  if (campo != 'comision_efectiva') return _moneda(valor);
  final numero = _numero(valor);
  return numero == null ? '—' : '${_decimales.format(numero)} %';
}

List<String> _items(Map entradas) => [
      for (final item in (entradas['items'] as List? ?? []).cast<Map>())
        '${item['tipo_item'] == 'material' ? 'Material' : 'Mano de obra'} · '
            '${_texto(item['descripcion']) ?? 'Ítem'} · '
            '${_decimales.format(_numero(item['cantidad']) ?? 0)} × '
            '${_moneda(item['precio_unitario'])}',
    ]..sort();

List<String> _itemsDistintos(List<String> origen, List<String> comparacion) {
  final pendientes = comparacion.toList();
  return [
    for (final item in origen)
      if (!pendientes.remove(item)) item
  ];
}

ActividadSolicitud? _actividadFinanciera(Map anterior, Map actual) {
  final entradasPrevias = anterior['entradas'] as Map;
  final entradasNuevas = actual['entradas'] as Map;
  final datosPrevios = entradasPrevias['datos'] as Map;
  final datosNuevos = entradasNuevas['datos'] as Map;
  final cambios = <CambioSolicitud>[];
  final titulos = <String>[];
  final cambioPrecio =
      _numero(datosPrevios['precio']) != _numero(datosNuevos['precio']);
  for (final MapEntry(:key, value: (campo, titulo))
      in _camposEditables.entries) {
    if (key == 'motivo_precio_pagado' && cambioPrecio) continue;
    final previo = _valorEditable(key, datosPrevios[key]);
    final nuevo = _valorEditable(key, datosNuevos[key]);
    if (previo == nuevo) continue;
    cambios.add((campo: campo, anterior: previo, nuevo: nuevo));
    titulos.add(titulo);
  }

  final itemsPrevios = _items(entradasPrevias);
  final itemsNuevos = _items(entradasNuevas);
  final retirados = _itemsDistintos(itemsPrevios, itemsNuevos);
  final agregados = _itemsDistintos(itemsNuevos, itemsPrevios);
  if (retirados.isNotEmpty || agregados.isNotEmpty) {
    cambios.add((
      campo: 'Materiales y adicionales',
      anterior: retirados.isEmpty ? '—' : retirados.join('\n'),
      nuevo: agregados.isEmpty ? '—' : agregados.join('\n'),
    ));
    titulos.add('Materiales y adicionales actualizados');
  }

  // Un recálculo puede cambiar valores guardados sin editar los campos.
  if (cambios.isEmpty) {
    final previo = anterior['resultados'] as Map;
    final nuevo = actual['resultados'] as Map;
    for (final MapEntry(:key, value: campo) in _resultados.entries) {
      final valorAnterior = _valorCalculado(key, previo[key]);
      final valorNuevo = _valorCalculado(key, nuevo[key]);
      if (valorAnterior == valorNuevo) continue;
      cambios.add((campo: campo, anterior: valorAnterior, nuevo: valorNuevo));
    }
  }
  if (cambios.isEmpty) return null;
  final motivoPrecio =
      cambioPrecio ? _texto(datosNuevos['motivo_precio_pagado']) : null;
  return ActividadSolicitud(
    tipo: TipoActividadSolicitud.financiera,
    titulo: titulos.length == 1
        ? titulos.single
        : 'Desglose financiero actualizado',
    fecha: DateTime.parse(actual['fecha'] as String),
    autor: _autor(actual['autor'] as Map?),
    motivo: motivoPrecio ?? _texto(actual['motivo']),
    cambios: cambios,
  );
}

List<ActividadSolicitud> leerActividadesSolicitud(Map historial) {
  final actividades = <ActividadSolicitud>[];
  final creacion = historial['creacion'] as Map?;
  if (creacion != null) {
    actividades.add(ActividadSolicitud(
      tipo: TipoActividadSolicitud.creada,
      titulo: 'Solicitud creada',
      fecha: DateTime.parse(creacion['fecha'] as String),
      autor: switch (creacion['tipo']) {
        'externo' => 'Web Admin',
        'app' => 'App del cliente',
        _ => null,
      },
    ));
  }
  for (final evento in (historial['eventos'] as List).cast<Map>()) {
    final operacion = _operaciones[evento['accion']];
    if (operacion == null) continue;
    final detalles = evento['detalles'] as Map?;
    final correccion = operacion.$1 == TipoActividadSolicitud.horaOperativa;
    final paso = correccion
        ? PasoAgenda.values
            .where((p) => p.accion == detalles?['paso'])
            .firstOrNull
        : null;
    String formatoHora(Object? hora) {
      final instante = DateTime.tryParse(hora?.toString() ?? '');
      return instante == null
          ? 'Sin hora registrada'
          : DateFormat('dd/MM/yyyy HH:mm:ss').format(relojBogota(instante));
    }

    actividades.add(ActividadSolicitud(
      tipo: operacion.$1,
      titulo: switch (evento['accion']) {
        'reemplazar_proveedor'
            when detalles?.containsKey('proveedor_nuevo') == true &&
                detalles?['proveedor_nuevo'] == null =>
          'Asignación retirada por el equipo',
        'activar_admin' when detalles?['desplazamiento'] == true =>
          'Solicitud marcada como En camino',
        _ => operacion.$2,
      },
      fecha: DateTime.parse(evento['fecha'] as String),
      autor:
          evento['accion'] == 'cancelar_proveedor' && evento['detalles'] is Map
              ? _texto((evento['detalles'] as Map)['nombre']) ??
                  _autor(evento['autor'] as Map?)
              : _autor(evento['autor'] as Map?),
      motivo: operacion.$1 == TipoActividadSolicitud.marcador ||
              correccion ||
              evento['accion'] == 'desmarcar_factura'
          ? _texto(detalles?['motivo'])
          : null,
      cambios: [
        if (correccion)
          (
            campo: paso?.etiqueta ?? 'Paso operativo',
            anterior: formatoHora(detalles?['hora_anterior']),
            nuevo: formatoHora(detalles?['hora_nueva'])
          ),
      ],
    ));
  }
  final revisiones = (historial['revisiones'] as List).cast<Map>().toList()
    ..sort((a, b) => (a['revision'] as int).compareTo(b['revision'] as int));
  for (var i = 1; i < revisiones.length; i++) {
    final actividad = _actividadFinanciera(revisiones[i - 1], revisiones[i]);
    if (actividad != null) actividades.add(actividad);
  }

  final ordenadas = actividades.indexed.toList()
    ..sort((a, b) {
      final fecha = b.$2.fecha.compareTo(a.$2.fecha);
      return fecha == 0 ? b.$1.compareTo(a.$1) : fecha;
    });
  return [for (final (_, actividad) in ordenadas) actividad];
}
